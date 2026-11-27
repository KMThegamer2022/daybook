import Foundation
import UserNotifications

@MainActor final class ReminderService {
    private let center = UNUserNotificationCenter.current()
    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
    }
    func clear() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
    func reconcile(homework: [Homework], lessons: [Lesson], oldDetentionIDs: Set<String>?, homeworkEnabled: Bool, detentionEnabled: Bool) async {
        center.removeAllPendingNotificationRequests()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        let now = Date()
        if detentionEnabled {
            let detentions = lessons.filter(\.isDetention)
            let newIDs = Set(DetentionPlan.newEvents(lessons, previousIDs: oldDetentionIDs, now: now).map(\.id))
            for detention in detentions where (detention.endDate ?? .distantPast) > now {
                if newIDs.contains(detention.id) {
                    let content = UNMutableNotificationContent()
                    content.title = "New detention on Arbor"
                    content.body = "\(detention.title) · \(SchoolDates.label(detention.startDate ?? now, "EEE d MMM, HH:mm"))"
                    content.sound = .default
                    let request = UNNotificationRequest(identifier: "detention-new-" + detention.id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
                    try? await center.add(request)
                }
                if let start = detention.startDate {
                    let reminder = start.addingTimeInterval(-1800)
                    if reminder > now {
                        let content = UNMutableNotificationContent(); content.title = "Detention in 30 minutes"
                        content.body = detention.title + (detention.room.map { " · " + $0 } ?? "")
                        content.sound = .default
                        try? await center.add(UNNotificationRequest(identifier: "detention-reminder-" + detention.id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: reminder.timeIntervalSince(now), repeats: false)))
                    }
                }
            }
        }
        if homeworkEnabled {
            let upcoming = homework.filter { !$0.submitted }.sorted { $0.dueDay < $1.dueDay }
            for item in upcoming.prefix(40) {
                guard let dueDate = item.dueDate else { continue }
                let previous = SchoolDates.addingDays(-1, to: dueDate)
                let date = SchoolDates.at("18:00", on: SchoolDates.dayKey(previous))!
                guard date > now else { continue }
                let content = UNMutableNotificationContent(); content.title = "Due tomorrow · " + item.course
                content.body = item.title; content.sound = .default
                try? await center.add(UNNotificationRequest(identifier: "homework-" + item.id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: date.timeIntervalSince(now), repeats: false)))
            }
        }
    }
}
