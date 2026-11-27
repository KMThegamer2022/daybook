import Foundation

enum SchoolDates {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/London")!
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }
    static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB")
        f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = format
        f.isLenient = false; return f
    }
    static func parseDay(_ value: String) -> Date? {
        let f = formatter("yyyy-MM-dd")
        guard let date = f.date(from: value), f.string(from: date) == value else { return nil }
        return date
    }
    static func dayKey(_ date: Date) -> String { formatter("yyyy-MM-dd").string(from: date) }
    static func weekKey(_ date: Date) -> String {
        dayKey(calendar.dateInterval(of: .weekOfYear, for: date)!.start)
    }
    static func at(_ time: String, on day: String) -> Date? {
        let value = day + " " + time; let f = formatter("yyyy-MM-dd HH:mm")
        guard let date = f.date(from: value), f.string(from: date) == value else { return nil }
        return date
    }
    static func addingDays(_ count: Int, to date: Date) -> Date { calendar.date(byAdding: .day, value: count, to: date)! }
    static func label(_ date: Date, _ format: String) -> String { formatter(format).string(from: date) }
}

struct Homework: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var course: String
    var dueDay: String
    var status: String
    var sourcePath: String
    var instructions: String? = nil
    var detailURL: String? = nil
    var ambiguous: Bool? = nil
    var requiresOriginalPortal: Bool { ambiguous == true }
    var dueDate: Date? { SchoolDates.parseDay(dueDay) }
    var submitted: Bool {
        let s = status.lowercased()
        return !s.contains("waiting for student") && !s.contains("not submitted") && (s.contains("submitted") || s.contains("marked"))
    }
    func isOverdue(now: Date = Date()) -> Bool { !submitted && dueDay < SchoolDates.dayKey(now) }
}
struct Lesson: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var day: String
    var start: String
    var end: String
    var room: String?
    var teacher: String?
    var startDate: Date? { SchoolDates.at(start, on: day) }
    var endDate: Date? { SchoolDates.at(end, on: day) }
}
struct WeekSnapshot: Codable {
    var days: [String]
    var lessons: [Lesson]
    var refreshed: Date
}
struct SavedSnapshot: Codable {
    var identity: String
    var name: String
    var homework: [Homework] = []
    var homeworkRefreshed: Date? = nil
    var weeks: [String: WeekSnapshot] = [:]
    var courses: [String: String] = [:]
    var assignmentDetails: [String: AssignmentDetail]? = nil
}
enum Agenda {
    static func nextLesson(_ lessons: [Lesson], now: Date = Date()) -> Lesson? {
        lessons.filter { ($0.endDate ?? .distantPast) > now }.sorted { ($0.startDate ?? .distantFuture) < ($1.startDate ?? .distantFuture) }.first
    }
    static func subject(_ course: String) -> String {
        let rules = [("/En", "English"), ("/Ma", "Mathematics"), ("/Sc", "Science"), ("/Gg", "Geography"), ("/Ph", "Photography"), ("/3d", "3D Design"), ("/Ci", "Citizenship"), ("/Pe", "PE")]
        for (code, title) in rules where course.localizedCaseInsensitiveContains(code) { return title }
        return course
    }
}

extension Lesson {
    var isDetention: Bool { title.localizedCaseInsensitiveContains("detention") }
}

enum DetentionPlan {
    static func newEvents(_ lessons: [Lesson], previousIDs: Set<String>?, now: Date = Date()) -> [Lesson] {
        guard let previousIDs else { return [] }
        return lessons.filter { $0.isDetention && !previousIDs.contains($0.id) && ($0.endDate ?? .distantPast) > now }
    }
}

struct CalendarAccumulator {
    let expectedDays: [String]
    private var pages: [String: [Lesson]] = [:]
    init(monday: String) {
        let start = SchoolDates.parseDay(monday)!
        expectedDays = (0..<5).map { SchoolDates.dayKey(SchoolDates.addingDays($0, to: start)) }
    }
    mutating func add(days: [String], lessons: [Lesson]) -> Bool {
        guard !days.isEmpty, Set(days).count == days.count,
              days.allSatisfy({ expectedDays.contains($0) }),
              lessons.allSatisfy({ days.contains($0.day) }) else { return false }
        for day in days { pages[day] = lessons.filter { $0.day == day } }
        return true
    }
    var isComplete: Bool { expectedDays.allSatisfy { pages[$0] != nil } }
    var lessons: [Lesson] { expectedDays.flatMap { pages[$0] ?? [] } }
}

struct AssignmentLink: Codable, Hashable, Identifiable {
    var title: String
    var url: String
    var id: String { url }
}
struct AssignmentDetail: Codable, Hashable {
    var title: String
    var course: String
    var dueDay: String
    var status: String
    var instructions: String
    var links: [AssignmentLink]
    var canSubmit: Bool
    var url: String
    var submitted: Bool {
        let s = status.lowercased()
        return !s.contains("waiting for student") && !s.contains("not submitted") && (s.contains("submitted") || s.contains("marked"))
    }
    func matches(_ item: Homework) -> Bool {
        guard !item.requiresOriginalPortal else { return false }
        func normalize(_ value: String) -> String { value.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        func subject(_ value: String) -> String {
            let mapped = Agenda.subject(value)
            let first = mapped.components(separatedBy: ":").first ?? mapped
            let key = normalize(first).lowercased()
            if ["physical educn", "physical education", "pe"].contains(key) { return "pe" }
            return key == "maths" ? "mathematics" : key
        }
        func schoolworkID(_ url: String) -> String? {
            guard let range = url.range(of: "schoolwork-id/([0-9]+)", options: .regularExpression) else { return nil }
            return String(url[range])
        }
        if let expectedURL = item.detailURL {
            guard let expectedID = schoolworkID(expectedURL), schoolworkID(url) == expectedID else { return false }
        }
        return normalize(title) == normalize(item.title) && dueDay == item.dueDay && subject(course) == subject(item.course)
    }
}
enum HomeworkPolicy {
    static func visible(_ items: [Homework], showOverdue: Bool, now: Date = Date()) -> [Homework] {
        items.filter { showOverdue || !$0.isOverdue(now: now) }
    }
    static func groups(showOverdue: Bool) -> [String] {
        ["Due soon", "Upcoming"] + (showOverdue ? ["Overdue"] : [])
    }
}
struct LoginHandoff {
    private enum State { case idle, waiting, ready }
    private var state: State = .idle
    mutating func begin() { state = .waiting }
    mutating func authenticated() { if state == .waiting { state = .ready } }
    mutating func dismissed() -> Bool {
        let shouldSync = state == .ready
        state = .idle
        return shouldSync
    }
    mutating func cancel() { state = .idle }
}
