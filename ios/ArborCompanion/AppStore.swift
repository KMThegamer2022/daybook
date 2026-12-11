import SwiftUI
import BackgroundTasks

@MainActor final class AppStore: ObservableObject {
    static let shared = AppStore()
    @Published var snapshot: SavedSnapshot?
    @Published var busy = false
    @Published var activity = ""
    @Published var error: String?
    @Published var showPortal = false
    @Published var isDemo = false
    @Published var loginMode = false
    @Published var showOverdue = false {
        didSet { UserDefaults.standard.set(showOverdue, forKey: "showOverdue") }
    }
    @Published var assignmentWorkingID: String?
    @Published var assignmentErrors: [String: String] = [:]
    @Published var uncertainSubmissions: Set<String> = []
    @Published var homeworkReminders: Bool
    @Published var detentionAlerts: Bool
    let connection = PortalConnection()
    let reminders = ReminderService()
    private var syncTask: Task<Void, Never>?
    private var portalTask: Task<Void, Never>?
    private var authTask: Task<Void, Never>?
    private var loginHandoff = LoginHandoff()
    private var signingOut = false
    private var backgroundRegistered = false
    private let cacheURL: URL
    static let backgroundID = "app.arborcompanion.refresh"

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("ArborCompanion", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        cacheURL = dir.appendingPathComponent("snapshot.json")
        homeworkReminders = UserDefaults.standard.bool(forKey: "homeworkReminders")
        detentionAlerts = UserDefaults.standard.bool(forKey: "detentionAlerts")
        showOverdue = UserDefaults.standard.bool(forKey: "showOverdue")
        loadCache()
    }
    var homework: [Homework] { snapshot?.homework.sorted { $0.dueDay < $1.dueDay } ?? [] }
    var visibleHomework: [Homework] { HomeworkPolicy.visible(homework, showOverdue: showOverdue) }
    var lessons: [Lesson] { snapshot?.weeks.values.flatMap(\.lessons).sorted { ($0.startDate ?? .distantFuture) < ($1.startDate ?? .distantFuture) } ?? [] }
    var detentions: [Lesson] { lessons.filter { $0.isDetention && ($0.endDate ?? .distantPast) > Date() } }
    func week(_ date: Date) -> WeekSnapshot? { snapshot?.weeks[SchoolDates.weekKey(date)] }
    func loadCache() {
        guard let data = try? Data(contentsOf: cacheURL) else { snapshot = nil; return }
        do { snapshot = try JSONDecoder().decode(SavedSnapshot.self, from: data) }
        catch { self.error = "Saved data could not be read. Sign in to refresh it."; snapshot = nil }
    }
    private func persist() {
        guard !isDemo, let snapshot else { return }
        do {
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: cacheURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var url = cacheURL; var values = URLResourceValues(); values.isExcludedFromBackup = true
            try url.setResourceValues(values)
        } catch { self.error = "Synced, but offline saving failed: " + error.localizedDescription }
    }
    func connect() {
        guard !busy else { return }
        if isDemo { leaveDemo() }
        presentLogin()
    }
    private func presentLogin() {
        authTask?.cancel()
        loginMode = true; loginHandoff.begin()
        connection.openLogin(); showPortal = true
        authTask = Task {
            do {
                _ = try await connection.waitForAuthenticatedDashboard()
                try Task.checkCancellation()
                guard showPortal, loginMode, !signingOut else { return }
                loginHandoff.authenticated()
                showPortal = false
            } catch is CancellationError { }
            catch { if !signingOut { self.error = error.localizedDescription } }
        }
    }
    func portalDismissed() {
        authTask?.cancel(); loginMode = false
        if loginHandoff.dismissed(), !signingOut { refresh() }
    }
    func closePortalAndSync() {
        guard !loginMode else { return }
        loginHandoff.begin(); loginHandoff.authenticated(); showPortal = false
    }
    private func prepareBrowse() {
        authTask?.cancel(); loginHandoff.cancel(); loginMode = false
    }
    func openArbor(path: String = PortalConnection.dashboardPath) {
        guard !busy, !isDemo else { return }
        prepareBrowse(); connection.openPortal(path: path); showPortal = true
    }
    func viewHomework(_ item: Homework) {
        guard !busy, !isDemo else { return }
        prepareBrowse(); showPortal = true
        portalTask = Task {
            do {
                if item.requiresOriginalPortal { connection.openPortal(path:item.sourcePath) }
                else { try await connection.openHomework(item) }
            }
            catch { connection.navigationError = error.localizedDescription }
        }
    }
    func assignmentDetail(_ id: String) -> AssignmentDetail? {
        guard homework.first(where:{$0.id==id})?.requiresOriginalPortal != true else { return nil }
        return snapshot?.assignmentDetails?[id]
    }
    private func saveAssignment(_ detail: AssignmentDetail, for item: Homework) {
        var details = snapshot?.assignmentDetails ?? [:]
        details[item.id] = detail; snapshot?.assignmentDetails = details
        if let index = snapshot?.homework.firstIndex(where: { $0.id == item.id }) {
            snapshot?.homework[index].status = detail.status
            snapshot?.homework[index].instructions = detail.instructions
            snapshot?.homework[index].detailURL = detail.url
        }
        persist()
    }
    private func waitForOperations() async {
        await syncTask?.value
        await portalTask?.value
    }
    func loadAssignment(_ item: Homework) async {
        guard !isDemo else { return }
        if item.requiresOriginalPortal {
            assignmentErrors[item.id] = "Several Arbor tasks share this title and deadline. Use More options in Arbor to select the correct one."
            return
        }
        if busy, assignmentWorkingID == nil { syncTask?.cancel() }
        if busy { await waitForOperations() }
        guard !busy, !signingOut, !showPortal, let identity = snapshot?.identity else { return }
        busy = true; assignmentWorkingID = item.id; assignmentErrors[item.id] = nil
        activity = "Loading assignment…"
        let work = Task {
            defer { busy = false; assignmentWorkingID = nil; activity = "" }
            do {
                try await connection.verifyAccount(identity)
                let current = homework.first(where: { $0.id == item.id }) ?? item
                let detail = try await connection.assignment(current)
                try Task.checkCancellation()
                saveAssignment(detail, for: current)
                uncertainSubmissions.remove(item.id)
            } catch is CancellationError { }
            catch PortalError.login {
                assignmentErrors[item.id] = "Sign in to Arbor to load this assignment."
                presentLogin()
            } catch { assignmentErrors[item.id] = error.localizedDescription }
        }
        portalTask = work
        await work.value
    }
    func markSubmitted(_ item: Homework) {
        guard !busy, !isDemo, !signingOut, !showPortal, !item.submitted,
              !uncertainSubmissions.contains(item.id), !item.requiresOriginalPortal, let identity = snapshot?.identity else { return }
        busy = true; assignmentWorkingID = item.id; assignmentErrors[item.id] = nil; error = nil
        uncertainSubmissions.insert(item.id)
        activity = "Submitting to Arbor…"
        portalTask = Task {
            defer { busy = false; assignmentWorkingID = nil; activity = "" }
            do {
                let current = homework.first(where: { $0.id == item.id }) ?? item
                let result = try await connection.submitAssignment(current, identity: identity)
                try Task.checkCancellation()
                guard result.submitted else { throw PortalError.message("Arbor has not confirmed this submission.") }
                saveAssignment(result, for: current)
                uncertainSubmissions.remove(item.id)
                await reminders.reconcile(homework: homework, lessons: lessons, oldDetentionIDs: nil, homeworkEnabled: homeworkReminders, detentionEnabled: detentionAlerts)
            } catch is CancellationError { }
            catch PortalError.login {
                assignmentErrors[item.id] = "Sign in, then refresh the assignment status before trying again."
                presentLogin()
            } catch {
                assignmentErrors[item.id] = error.localizedDescription
                self.error = error.localizedDescription
            }
        }
    }
    func refresh(week date: Date = Date()) {
        guard !busy, !isDemo, !showPortal, !signingOut else { return }
        syncTask = Task { await self.sync(week: date, background: false) }
    }
    func waitForRefresh() async { await syncTask?.value }
    func sync(week date: Date, background: Bool) async {
        guard !busy, !isDemo, !showPortal, !signingOut else { return }
        busy = true; error = nil
        defer { busy = false; activity = ""; scheduleBackground() }
        let previousIdentity = snapshot?.identity
        let oldIDs = snapshot.map { Set($0.weeks.values.flatMap(\.lessons).filter(\.isDetention).map(\.id)) }
        do {
            activity = "Checking your Arbor session…"
            let account = try await connection.page(PortalConnection.dashboardPath, kind: "dashboard")
            try Task.checkCancellation()
            guard let identity = account.identity, let name = account.name,
                  let calendarPath = account.routes?["calendar"] else { throw PortalError.message("Arbor account details are missing.") }
            if snapshot?.identity != identity {
                reminders.clear(); try? FileManager.default.removeItem(at: cacheURL)
                snapshot = SavedSnapshot(identity: identity, name: name)
            }
            snapshot?.name = name; snapshot?.courses = account.courses ?? [:]
            let oldAccountIDs = previousIdentity == identity ? oldIDs : nil
            // Homework is one transaction: all three lists must read successfully.
            if !background {
            do {
                activity = "Reading homework…"
                // The dashboard usually already links all three lists; skip the index page then.
                var routes = account.routes
                if !["due", "overdue", "submitted"].allSatisfy({ routes?[$0] != nil }) {
                    routes = try await connection.page("/?/students/home-ui/assignments", kind: "routes").routes
                }
                guard let routes else { throw PortalError.message("Homework links are missing.") }
                var items: [String: Homework] = [:]
                for key in ["due", "overdue", "submitted"] {
                    guard let path = routes[key] else { throw PortalError.message("A homework list is unavailable.") }
                    let list = try await connection.page(path, kind: "homework")
                    for var item in list.homework ?? [] {
                        item.course = account.courses?[item.course] ?? Agenda.subject(item.course)
                        if let cached = snapshot?.assignmentDetails?[item.id], cached.matches(item) {
                            item.detailURL = cached.url; item.instructions = cached.instructions
                        }
                        if items[item.id]?.requiresOriginalPortal == true { item.ambiguous = true }
                        items[item.id] = item
                    }
                }
                try Task.checkCancellation()
                snapshot?.homework = Array(items.values); snapshot?.homeworkRefreshed = Date(); uncertainSubmissions.subtract(items.keys); persist()
            } catch is CancellationError { throw CancellationError() }
            catch PortalError.login { throw PortalError.login }
            catch { self.error = "Homework: " + error.localizedDescription }
            }
            let currentWeek = SchoolDates.weekKey(Date())
            var targets = [currentWeek]
            let nextWeek = SchoolDates.weekKey(SchoolDates.addingDays(7, to: Date()))
            targets.append(nextWeek)
            let selected = SchoolDates.weekKey(date)
            if !targets.contains(selected) { targets.append(selected) }
            for (n, target) in targets.enumerated() {
                activity = "Reading week of \(SchoolDates.label(SchoolDates.parseDay(target)!, "d MMM"))…"
                do {
                    let calendar = try await connection.calendar(calendarPath, week: target, continuing: n > 0)
                    guard let days = calendar.days, let events = calendar.lessons else { throw PortalError.message("Calendar data is incomplete.") }
                    let mapped = events.map { item -> Lesson in
                        var item = item
                        item.title = account.courses?[item.title] ?? Agenda.subject(item.title)
                        return item
                    }
                    try Task.checkCancellation()
                    snapshot?.weeks[target] = WeekSnapshot(days: days, lessons: mapped, refreshed: Date()); persist()
                } catch is CancellationError { throw CancellationError() }
                catch PortalError.login { throw PortalError.login }
                catch { self.error = [self.error, "Calendar: " + error.localizedDescription].compactMap { $0 }.joined(separator: "\n") }
            }
            await reminders.reconcile(homework: homework, lessons: lessons, oldDetentionIDs: oldAccountIDs, homeworkEnabled: homeworkReminders, detentionEnabled: detentionAlerts)
        } catch is CancellationError { /* expiration/sign-out keeps previous snapshot */ }
        catch PortalError.login {
            error = PortalError.login.localizedDescription
            if !background { presentLogin() }
        } catch { self.error = error.localizedDescription }
    }
    func setReminders(homework: Bool? = nil, detentions: Bool? = nil) async {
        guard !isDemo else { return }
        if homework == true || detentions == true {
            guard await reminders.requestPermission() else { error = "Notifications are disabled. Enable them in iPhone Settings to receive reminders."; return }
        }
        if let homework { homeworkReminders = homework; UserDefaults.standard.set(homework, forKey: "homeworkReminders") }
        if let detentions { detentionAlerts = detentions; UserDefaults.standard.set(detentions, forKey: "detentionAlerts") }
        await reminders.reconcile(homework: self.homework, lessons: lessons, oldDetentionIDs: nil, homeworkEnabled: homeworkReminders, detentionEnabled: detentionAlerts)
        scheduleBackground()
    }
    func signOut() async {
        signingOut = true
        defer { signingOut = false }
        authTask?.cancel(); loginHandoff.cancel()
        syncTask?.cancel(); portalTask?.cancel()
        await syncTask?.value; await portalTask?.value; await authTask?.value
        await connection.clearSession()
        reminders.clear(); BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.backgroundID)
        try? FileManager.default.removeItem(at: cacheURL)
        snapshot = nil; isDemo = false; error = nil; showPortal = false; loginMode = false
        assignmentErrors = [:]; uncertainSubmissions = []
        homeworkReminders = false; detentionAlerts = false
        UserDefaults.standard.set(false, forKey: "homeworkReminders"); UserDefaults.standard.set(false, forKey: "detentionAlerts")
    }
    func scheduleBackground() {
        guard snapshot != nil, !isDemo, detentionAlerts else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundID)
        request.earliestBeginDate = Date().addingTimeInterval(30 * 60)
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.backgroundID)
        try? BGTaskScheduler.shared.submit(request)
    }
    func registerBackground() {
        guard !backgroundRegistered else { return }
        backgroundRegistered = true
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.backgroundID, using: nil) { [weak self] task in
            Task { @MainActor in
                guard let self, let refresh = task as? BGAppRefreshTask else { task.setTaskCompleted(success: false); return }
                guard !self.busy, !self.showPortal, !self.isDemo, !self.signingOut, self.detentionAlerts else { refresh.setTaskCompleted(success: false); return }
                let work = Task { await self.sync(week: Date(), background: true) }
                self.syncTask = work
                refresh.expirationHandler = { work.cancel() }
                await work.value
                refresh.setTaskCompleted(success: !work.isCancelled && self.error == nil)
            }
        }
    }
    func useDemo() {
        guard !busy else { return }
        isDemo = true; error = nil
        let monday = SchoolDates.parseDay(SchoolDates.weekKey(Date()))!
        var weeks: [String: WeekSnapshot] = [:]
        for offset in [0,7] {
            let start = SchoolDates.addingDays(offset, to: monday)
            let days = (0..<5).map { SchoolDates.dayKey(SchoolDates.addingDays($0, to:start)) }
            var items: [Lesson] = []
            for (i,day) in days.enumerated() {
                for (j,course) in ["English", "Mathematics", "Science", "Art", "Geography"].enumerated() {
                    let hour = 9 + j
                    items.append(Lesson(id:"demo-\(offset)-\(i)-\(j)",title:course,day:day,start:String(format:"%02d:00",hour),end:String(format:"%02d:50",hour),room:["E2","M4","Lab 1","A3","G5"][j],teacher:"Example teacher"))
                }
            }
            // Fictional example for the alert design; never notified or persisted.
            let detentionDay = SchoolDates.dayKey(SchoolDates.addingDays(1, to: Date()))
            if days.contains(detentionDay) { items.append(Lesson(id:"demo-detention",title:"After-school detention · example",day:detentionDay,start:"15:15",end:"15:45",room:"Room B2",teacher:nil)) }
            weeks[SchoolDates.dayKey(start)] = WeekSnapshot(days:days,lessons:items,refreshed:Date())
        }
        let items = [("Read chapter four","English",1),("Equations practice","Mathematics",2),("Ecosystems worksheet","Science",4),("Sketchbook study","Art",-1)].enumerated().map { index,item in
            Homework(id:"demo-hw-\(index)",title:item.0,course:item.1,dueDay:SchoolDates.dayKey(SchoolDates.addingDays(item.2,to:Date())),status:"Waiting for student to submit",sourcePath:"",instructions:"This is fictional preview content. Your real assignment instructions open in Arbor.")
        }
        snapshot = SavedSnapshot(identity:"demo",name:"Alex",homework:items,homeworkRefreshed:Date(),weeks:weeks)
    }
    func leaveDemo() { isDemo = false; loadCache(); error = nil }
}
