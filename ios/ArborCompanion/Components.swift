import SwiftUI

enum Palette {
    static let teal = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red:0.36,green:0.80,blue:0.72,alpha:1) : UIColor(red:0.05,green:0.46,blue:0.43,alpha:1)
    })
    static let navy = Color(red:0.08,green:0.16,blue:0.22)
    static let background = Color(uiColor: .systemGroupedBackground)
    static func subject(_ title: String) -> Color {
        let s=title.lowercased()
        if s.contains("detention") { return .orange }
        if s.contains("math") { return .indigo }
        if s.contains("english") { return teal }
        if s.contains("science") { return .blue }
        if s.contains("geog") { return .green }
        if s.contains("art") || s.contains("design") || s.contains("photo") { return .purple }
        return .secondary
    }
    static func icon(_ title: String) -> String {
        let s=title.lowercased()
        if s.contains("detention") { return "exclamationmark.triangle.fill" }
        if s.contains("math") { return "function" }
        if s.contains("english") { return "book.closed.fill" }
        if s.contains("science") { return "atom" }
        if s.contains("geog") { return "globe.europe.africa.fill" }
        if s.contains("art") || s.contains("design") || s.contains("photo") { return "paintpalette.fill" }
        return "calendar"
    }
}
struct SubjectIcon: View {
    let subject: String
    var body: some View {
        Image(systemName: Palette.icon(subject)).font(.title3.weight(.semibold))
            .foregroundStyle(Palette.subject(subject))
            .frame(width:46,height:46).background(Palette.subject(subject).opacity(0.1),in:RoundedRectangle(cornerRadius:14))
            .accessibilityHidden(true)
    }
}
struct SectionCaption: View {
    let title: String
    var trailing: String = ""
    var body: some View {
        HStack { Text(title).font(.title3.bold()); Spacer(); Text(trailing).font(.caption).foregroundStyle(.secondary) }
            .padding(.top,12).padding(.bottom,2)
    }
}
struct LessonRow: View {
    let lesson: Lesson
    var body: some View {
        HStack(spacing:13) {
            VStack(alignment:.leading,spacing:4) {
                Text(lesson.start).font(.subheadline.bold()).monospacedDigit()
                Text(lesson.end).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }.frame(width:50,alignment:.leading)
            Capsule().fill(Palette.subject(lesson.title)).frame(width:3,height:42)
            VStack(alignment:.leading,spacing:5) {
                Text(lesson.title).font(.subheadline.weight(.semibold))
                if let room=lesson.room { Label(room,systemImage:"mappin").font(.caption).foregroundStyle(.secondary) }
                else { Text("Room details in Arbor").font(.caption).foregroundStyle(.secondary) }
                if let teacher=lesson.teacher, !teacher.isEmpty {
                    Label(teacher,systemImage:"person").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength:0)
            Image(systemName:Palette.icon(lesson.title)).foregroundStyle(Palette.subject(lesson.title)).accessibilityHidden(true)
        }.padding(16).background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:20))
    }
}
struct HomeworkRow: View {
    let item: Homework
    var showsChevron = true
    var body: some View {
        HStack(alignment:.top,spacing:13) {
            SubjectIcon(subject:item.course)
            VStack(alignment:.leading,spacing:6) {
                Text(item.course.uppercased()).font(.system(size:10,weight:.bold)).tracking(1.2).foregroundStyle(Palette.subject(item.course))
                Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                HStack(spacing:5) {
                    Image(systemName:item.submitted ? "checkmark.circle.fill" : "clock")
                    Text(item.submitted ? "Submitted" : (item.dueDate.map { "Due " + SchoolDates.label($0,"EEE d MMM") } ?? "Deadline unavailable"))
                }.font(.caption).foregroundStyle(item.isOverdue() ? .orange : .secondary)
            }
            Spacer(minLength:0)
            if showsChevron { Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.tertiary).padding(.top,15) }
        }.padding(16).background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:20))
    }
}
struct EmptyCard: View {
    let icon: String
    let title: String
    let detail: String
    var body: some View {
        VStack(spacing:12) {
            Image(systemName:icon).font(.largeTitle).foregroundStyle(Palette.teal)
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.frame(maxWidth:.infinity).padding(28).background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:24))
    }
}
struct SyncFooter: View {
    let date: Date?
    var body: some View {
        HStack(spacing:5) {
            Image(systemName:"arrow.triangle.2.circlepath")
            if let date { Text("Updated \(SchoolDates.label(date,"d MMM, HH:mm")) · saved on this device") }
            else { Text("Not synced yet") }
        }.font(.caption2).foregroundStyle(.secondary).frame(maxWidth:.infinity).padding(.vertical,14)
    }
}
