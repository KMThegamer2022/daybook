import SwiftUI
import WebKit

struct PortalEnvelope: Decodable {
    var kind: String
    var error: String?
    var identity: String?
    var name: String?
    var courses: [String: String]?
    var routes: [String: String]?
    var homework: [Homework]?
    var days: [String]?
    var lessons: [Lesson]?
    var assignment: AssignmentDetail?
}
enum PortalError: LocalizedError {
    case login, message(String), cancelled
    var errorDescription: String? {
        switch self {
        case .login: "Your Arbor session has expired. Open Arbor and sign in again."
        case .message(let text): text
        case .cancelled: "Sync cancelled."
        }
    }
}

@MainActor final class PortalConnection: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    nonisolated static let host = "nova-hreod-academy.uk.arbor.sc"
    nonisolated static let origin = "https://" + host
    nonisolated static let dashboardPath = "/?/students/home-ui/dashboard"
    @Published var pageTitle = "Arbor"
    @Published var navigationError: String?
    let webView: WKWebView
    private var finished = false
    private var reader: String = ""
    private var epoch = 0

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.defaultWebpagePreferences.preferredContentMode = .desktop
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self; webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        #if DEBUG
        webView.isInspectable = true
        #endif
        if let url = Bundle.main.url(forResource: "PortalReader", withExtension: "js") {
            reader = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        }
    }
    static func url(_ path: String) -> URL? {
        guard let url = URL(string: path, relativeTo: URL(string: origin))?.absoluteURL,
              url.scheme == "https", url.host == host else { return nil }
        return url
    }
    private func trusted(_ url: URL) -> Bool {
        guard url.scheme == "https", let h = url.host else { return false }
        return h == Self.host || h == "login.arbor.sc" || h == "accounts.google.com" || h == "login.microsoftonline.com" || h == "login.live.com"
    }
    func openLogin() {
        finished = false
        navigationError = nil
        webView.load(URLRequest(url: URL(string: "https://login.arbor.sc/")!))
    }
    func openPortal(path: String = PortalConnection.dashboardPath) {
        guard let url = Self.url(path) else { return }
        navigationError = nil; webView.load(URLRequest(url: url))
    }
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { finished = false }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finished = true; pageTitle = webView.title ?? "Arbor"
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { navigationError = error.localizedDescription }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        self.webView(webView, didFail: navigation, withError: error)
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
        if navigationAction.targetFrame?.isMainFrame == false { decisionHandler(.allow); return }
        if trusted(url) { decisionHandler(.allow); return }
        if navigationAction.navigationType == .linkActivated, ["https", "http", "mailto"].contains(url.scheme ?? "") {
            UIApplication.shared.open(url)
        } else { navigationError = "Arbor tried to open an unsupported sign-in destination. You can retry in Arbor." }
        decisionHandler(.cancel)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if trusted(url) { webView.load(navigationAction.request) }
        else if ["https", "http"].contains(url.scheme ?? "") { UIApplication.shared.open(url) }
        return nil
    }
    func evaluate(_ script: String) async throws -> Any {
        try await withCheckedThrowingContinuation { continuation in
            webView.evaluateJavaScript(script) { value, error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: value ?? NSNull()) }
            }
        }
    }
    func read(_ kind: String) async throws -> PortalEnvelope {
        guard !reader.isEmpty else { throw PortalError.message("The portal reader is missing from the app bundle.") }
        guard let url = webView.url, trusted(url) else { throw PortalError.message("Open the Arbor portal first.") }
        if url.host != Self.host { throw PortalError.login }
        let kindJSON = String(data: try JSONEncoder().encode(kind), encoding: .utf8)!
        let value = try await evaluate("JSON.stringify((\(reader)).read(\(kindJSON)))")
        guard let s = value as? String, let data = s.data(using: .utf8) else { throw PortalError.message("Arbor returned an unreadable page.") }
        let envelope = try JSONDecoder().decode(PortalEnvelope.self, from: data)
        if kind == "calendar", envelope.kind == "error" {
            await recordCalendarDiagnostics()
        }
        return envelope
    }
    func waitForAuthenticatedDashboard() async throws -> PortalEnvelope {
        let currentEpoch = epoch
        while true {
            try Task.checkCancellation()
            guard currentEpoch == epoch else { throw PortalError.cancelled }
            if finished, webView.url?.host == Self.host,
               let result = try? await read("dashboard"), result.kind == "dashboard",
               result.identity != nil, result.routes?["calendar"] != nil {
                try Task.checkCancellation()
                guard currentEpoch == epoch else { throw PortalError.cancelled }
                return result
            }
            try await Task.sleep(for: .milliseconds(200))
        }
    }
    func verifyAccount(_ identity: String) async throws {
        let account = try await page(Self.dashboardPath, kind: "dashboard")
        guard account.identity == identity else { throw PortalError.message("The Arbor account changed. Refresh before opening or submitting this assignment.") }
    }
    func assignment(_ item: Homework) async throws -> AssignmentDetail {
        try await openHomework(item)
        return try await waitForAssignment(item, submitted: false)
    }
    private func schoolworkID(_ url: String) -> String? {
        guard let range = url.range(of: "schoolwork-id/([0-9]+)", options: .regularExpression) else { return nil }
        return String(url[range])
    }
    private func waitForAssignment(_ item: Homework, submitted: Bool, expectedURL: String? = nil) async throws -> AssignmentDetail {
        let currentEpoch = epoch
        let deadline = Date().addingTimeInterval(submitted ? 8 : 20)
        while Date() < deadline {
            try Task.checkCancellation()
            let response = try await read("assignment")
            try Task.checkCancellation()
            guard currentEpoch == epoch else { throw PortalError.cancelled }
            if response.kind == "login" { throw PortalError.login }
            if let detail = response.assignment {
                guard detail.matches(item) else { throw PortalError.message("Arbor opened a different assignment. No further action was taken.") }
                if let expectedURL, schoolworkID(detail.url) != schoolworkID(expectedURL) {
                    throw PortalError.message("Arbor changed assignment pages. Refresh to confirm its status.")
                }
                if !submitted || detail.submitted { return detail }
            }
            try await Task.sleep(for: .milliseconds(150))
        }
        throw PortalError.message(submitted ? "Arbor has not confirmed the submission. Refresh its status before trying again." : "The assignment details did not load.")
    }
    func submitAssignment(_ item: Homework, identity: String) async throws -> AssignmentDetail {
        guard !item.requiresOriginalPortal else { throw PortalError.message("Choose this task in original Arbor because several assignments share its title and deadline.") }
        try await verifyAccount(identity)
        let detail = try await assignment(item)
        if detail.submitted { return detail }
        guard detail.canSubmit else { throw PortalError.message("This assignment needs an action in original Arbor before it can be submitted.") }
        try Task.checkCancellation()
        let expected = String(data: try JSONEncoder().encode(detail), encoding: .utf8)!
        let value = try await evaluate("JSON.stringify((\(reader)).markSubmitted(\(expected)))")
        guard let json = value as? String, let data = json.data(using: .utf8),
              let result = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PortalError.message("Arbor returned an unreadable submission response. Refresh its status.")
        }
        guard result["ok"] as? Bool == true else { throw PortalError.message(result["error"] as? String ?? "Arbor did not accept that action.") }
        do {
            return try await waitForAssignment(item, submitted: true, expectedURL: detail.url)
        } catch is CancellationError { throw CancellationError() }
        catch PortalError.login { throw PortalError.login }
        catch {
            // Some Arbor layouts return to a list after submission. Verify the
            // actual submitted list; never repeat the write to obtain readback.
            let index = try await page("/?/students/home-ui/assignments", kind: "routes")
            guard let path = index.routes?["submitted"] else { throw PortalError.message("Arbor has not confirmed the submission. Refresh its status.") }
            let list = try await page(path, kind: "homework")
            guard let confirmed = list.homework?.first(where: { $0.id == item.id }), confirmed.submitted else {
                throw PortalError.message("Arbor has not confirmed the submission. Refresh its status before trying again.")
            }
            var result = detail; result.status = confirmed.status; result.canSubmit = false
            return result
        }
    }
    private func recordCalendarDiagnostics() async {
        // Development-only structure report: no password fields, cookies,
        // account names, assignment content or event identifiers are captured.
        #if DEBUG
        let script = """
        JSON.stringify({dateNodes:Array.from(document.querySelectorAll('*')).filter(e=>e.children.length===0 && /(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday)\\s*[,]?\\s*\\d/.test(e.textContent) && e.textContent.length<120).map(e=>({tag:e.tagName,classes:e.className,text:e.textContent,attrs:Array.from(e.attributes).filter(a=>a.name!=='id').map(a=>[a.name,a.value])})),datedAttrs:Array.from(document.querySelectorAll('*')).flatMap(e=>Array.from(e.attributes).filter(a=>/date/i.test(a.name)&&/\\d{4}/.test(a.value)).map(a=>({tag:e.tagName,classes:e.className,name:a.name,value:a.value}))),tables:Array.from(document.querySelectorAll('table.mis-cal')).map(t=>({classes:t.className,headers:Array.from(t.querySelectorAll('thead td,thead th')).map(h=>({tag:h.tagName,classes:h.className,date:h.getAttribute('data-date'),text:h.textContent.trim()})),columns:t.querySelector('tbody tr')?.children.length,events:t.querySelectorAll('.mis-cal-event').length,timeShape:(t.querySelector('.mis-cal-event-time')?.textContent||'').replace(/Location:.*$/i,'Location: ROOM'),hasTitle:!!t.querySelector('.mis-cal-event .title')})),controls:Array.from(document.querySelectorAll('a,button,[role=button],[role=checkbox],.x-btn')).filter(e=>['Day','5 Days','Month','<','>'].includes(e.textContent.trim())).map(e=>({tag:e.tagName,classes:e.className,role:e.getAttribute('role'),text:e.textContent.trim(),disabled:e.getAttribute('aria-disabled')}))})
        """
        if let value = try? await evaluate(script), let json = value as? String,
           let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("CalendarDiagnostics.json") {
            try? json.write(to: url, atomically: true, encoding: .utf8)
        }
        #endif
    }
    func page(_ path: String, kind: String) async throws -> PortalEnvelope {
        guard let url = Self.url(path) else { throw PortalError.message("Arbor supplied an invalid page link.") }
        let currentEpoch = epoch
        navigationError = nil; finished = false
        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25))
        let deadline = Date().addingTimeInterval(30)
        var lastError = "Arbor is taking too long to respond. Your saved data is still available."
        while Date() < deadline {
            try Task.checkCancellation()
            guard epoch == currentEpoch else { throw PortalError.cancelled }
            if let navigationError { throw PortalError.message(navigationError) }
            if finished {
                let envelope = try await read(kind)
                try Task.checkCancellation()
                guard epoch == currentEpoch else { throw PortalError.cancelled }
                if envelope.kind == "login" { throw PortalError.login }
                if envelope.kind == kind { return envelope }
                lastError = envelope.error ?? lastError
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw PortalError.message(lastError)
    }
    private func calendarWithTeachers() async throws -> PortalEnvelope {
        let value = try await webView.callAsyncJavaScript(
            "return JSON.stringify(await (\(reader)).calendarWithTeachers());",
            arguments: [:], in: nil, contentWorld: .page)
        guard let json = value as? String, let data = json.data(using: .utf8) else {
            throw PortalError.message("Arbor returned unreadable lesson details.")
        }
        return try JSONDecoder().decode(PortalEnvelope.self, from: data)
    }
    func calendar(_ path: String, week: String, continuing: Bool = false) async throws -> PortalEnvelope {
        let currentEpoch = epoch
        // Within one sync, start from the calendar already on screen instead of
        // reloading it and walking back from today.
        var result: PortalEnvelope
        if continuing, let current = try? await read("calendar"), current.kind == "calendar" { result = current }
        else { result = try await page(path, kind: "calendar") }
        var accumulator = CalendarAccumulator(monday: week)
        var aligned = false
        // A phone can expose only Day mode. Read five explicitly dated pages;
        // never duplicate a day's lessons to fill the rest of a week.
        for _ in 0..<100 {
            guard let first = result.days?.first, let days = result.days, let events = result.lessons else {
                throw PortalError.message("Arbor did not provide calendar dates.")
            }
            if first == week { aligned = true }
            if aligned {
                let enriched = try await calendarWithTeachers()
                try Task.checkCancellation()
                guard epoch == currentEpoch else { throw PortalError.cancelled }
                guard enriched.kind == "calendar", enriched.days == days,
                      enriched.lessons?.map(\.id) == events.map(\.id) else {
                    throw PortalError.message("Arbor's calendar changed while reading teacher names. Refresh this week.")
                }
                guard accumulator.add(days: days, lessons: enriched.lessons ?? events) else {
                    throw PortalError.message("Arbor's calendar moved outside the requested school week.")
                }
                if accumulator.isComplete {
                    return PortalEnvelope(kind: "calendar", days: accumulator.expectedDays, lessons: accumulator.lessons)
                }
            }
            let label = aligned || first < week ? ">" : "<"
            let encoded = String(data: try JSONEncoder().encode(label), encoding: .utf8)!
            let clicked = try await evaluate("""
            (() => {
              const candidates=Array.from(document.querySelectorAll('a,button,[role=button],.x-btn'));
              const e=candidates.find(e => e.textContent.trim() === \(encoded) && e.getClientRects().length && !e.classList.contains('x-item-disabled'));
              if(!e) return false; return !!(\(reader)).activate(e);
            })()
            """)
            guard clicked as? Bool == true else { throw PortalError.message("Arbor's calendar navigation changed. Open the portal to view this week.") }
            let deadline = Date().addingTimeInterval(20)
            var changed: PortalEnvelope?
            while Date() < deadline {
                try Task.checkCancellation()
                try await Task.sleep(for: .milliseconds(150))
                let next = try await read("calendar")
                try Task.checkCancellation()
                guard epoch == currentEpoch else { throw PortalError.cancelled }
                if next.kind == "login" { throw PortalError.login }
                if next.kind == "calendar", next.days?.first != first,
                   Set(next.lessons?.map(\.id) ?? []).isDisjoint(with: Set(result.lessons?.map(\.id) ?? [])) {
                    try await Task.sleep(for: .milliseconds(300))
                    let stable = try await read("calendar")
                    try Task.checkCancellation()
                    guard epoch == currentEpoch else { throw PortalError.cancelled }
                    if stable.kind == "calendar", stable.days == next.days, stable.lessons == next.lessons { changed = stable; break }
                }
            }
            guard let changed else { throw PortalError.message("The next calendar page did not load.") }
            result = changed
        }
        throw PortalError.message("Choose a week within twelve weeks of today to sync.")
    }
    func openHomework(_ item: Homework) async throws {
        if let detailURL = item.detailURL, Self.url(detailURL) != nil, schoolworkID(detailURL) != nil {
            _ = try await page(detailURL, kind: "assignment")
            return
        }
        _ = try await page(item.sourcePath, kind: "homework")
        let id = String(data: try JSONEncoder().encode(item.id), encoding: .utf8)!
        let script = """
        (() => {
          const result = (\(reader)).read('homework');
          const index = (result.homework || []).findIndex(x => x.id === \(id));
          const main = document.querySelector('[aria-label="Main content"]') || document.body;
          const rows = Array.from(main.querySelectorAll('.mis-property-row')).filter(r => /\\(Due\\s/i.test(r.querySelector('[data-ref="inputEl"]')?.textContent || ''));
          if (index < 0 || !rows[index]) return false;
          return !!(\(reader)).activate(rows[index]);
        })()
        """
        guard try await evaluate(script) as? Bool == true else { throw PortalError.message("This assignment moved. Select it in Arbor's list.") }
    }
    func clearSession() async {
        epoch += 1; webView.stopLoading(); webView.loadHTMLString("", baseURL: nil)
        await withCheckedContinuation { continuation in
            WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) { continuation.resume() }
        }
        navigationError = nil
    }
}

struct PortalWebView: UIViewRepresentable {
    let connection: PortalConnection
    func makeUIView(context: Context) -> WKWebView { connection.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
