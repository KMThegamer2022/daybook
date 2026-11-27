import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: AppStore
    @State private var selectedDate = Date()
    @State private var selectedHomework: Homework?
    @State private var confirmSignOut = false
    @State private var pendingHomework: Homework?
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        TabView {
            NavigationStack { today }.tabItem { Label("Today",systemImage:"sun.max") }
            NavigationStack { week }.tabItem { Label("Week",systemImage:"calendar") }
            NavigationStack { homework }.tabItem { Label("Homework",systemImage:"checklist") }
            NavigationStack { settings }.tabItem { Label("Settings",systemImage:"slider.horizontal.3") }
        }
        .tint(Palette.teal)
        .sheet(isPresented:Binding(get:{store.showPortal && selectedHomework == nil},set:{store.showPortal=$0}),onDismiss:store.portalDismissed) { PortalSheet().environmentObject(store) }
        .sheet(item:$selectedHomework,onDismiss:{
            if let item=pendingHomework { pendingHomework=nil; store.viewHomework(item) }
        }) { item in
            HomeworkDetail(item:item) { pendingHomework=store.homework.first(where:{$0.id==item.id}) ?? item; selectedHomework=nil }.environmentObject(store)
        }
        .onChange(of:scenePhase) { _,phase in
            if phase == .background { store.scheduleBackground() }
            if phase == .active, store.snapshot != nil, !store.isDemo, !store.showPortal,
               Date().timeIntervalSince(store.snapshot?.homeworkRefreshed ?? .distantPast)>600 { store.refresh() }
        }
    }
    @ViewBuilder var banners: some View {
        if store.isDemo {
            HStack { Label("Design preview · fictional data",systemImage:"sparkles").font(.caption.bold()); Spacer(); Button("Exit") { store.leaveDemo() }.font(.caption.bold()) }
                .padding(12).background(Palette.teal.opacity(0.1),in:RoundedRectangle(cornerRadius:14))
        }
        if store.busy {
            HStack(spacing:10) { ProgressView(); Text(store.activity).font(.caption); Spacer() }.padding(12)
        }
        if let error=store.error {
            VStack(alignment:.leading,spacing:6) {
                Label("Refresh needs attention",systemImage:"wifi.exclamationmark").font(.caption.bold())
                Text(error).font(.caption)
                Text("Showing the last successfully saved data.").font(.caption2)
            }.foregroundStyle(.orange).frame(maxWidth:.infinity,alignment:.leading).padding(14).background(Color.orange.opacity(0.08),in:RoundedRectangle(cornerRadius:16))
        }
    }
    var today: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    Text("DAYBOOK").font(.system(size:11,weight:.heavy)).tracking(3).foregroundStyle(Palette.teal)
                    Spacer()
                    Text(SchoolDates.label(Date(),"EEE d MMM")).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                }.padding(.top,10)
                Text("Your day,\nin view.").font(.system(size:38,weight:.bold,design:.rounded)).tracking(-1.5).lineSpacing(-3)
                banners
                if store.snapshot == nil { welcome }
                else {
                    if let next=Agenda.nextLesson(store.lessons) { nextLesson(next) }
                    else { EmptyCard(icon:"moon.stars",title:"Nothing else on your saved timetable",detail:"Refresh to check for changes or sync the next week.") }
                    if !store.detentions.isEmpty {
                        SectionCaption(title:"Detention alerts",trailing:"CHECK IN ARBOR")
                        ForEach(store.detentions) { detention in
                            VStack(alignment:.leading,spacing:7) {
                                Label(detention.title,systemImage:"exclamationmark.triangle.fill").font(.subheadline.bold())
                                Text(SchoolDates.label(detention.startDate ?? Date(),"EEEE d MMM · HH:mm") + (detention.room.map { " · " + $0 } ?? "")).font(.caption)
                            }.foregroundStyle(.orange).frame(maxWidth:.infinity,alignment:.leading).padding(16).background(Color.orange.opacity(0.1),in:RoundedRectangle(cornerRadius:18))
                        }
                    }
                    let due=store.visibleHomework.filter { !$0.submitted && $0.dueDay <= SchoolDates.dayKey(SchoolDates.addingDays(1,to:Date())) }.sorted { a,b in a.isOverdue() == b.isOverdue() ? a.dueDay < b.dueDay : !a.isOverdue() }
                    SectionCaption(title:"Due soon",trailing:"\(due.count) TO CHECK")
                    if store.snapshot?.homeworkRefreshed == nil { EmptyCard(icon:"arrow.clockwise",title:"Homework not synced",detail:"Refresh to load your assignment lists.") }
                    else if due.isEmpty { EmptyCard(icon:"checkmark.seal",title:"A little breathing room",detail:"No saved homework due today, tomorrow or overdue.") }
                    ForEach(due.prefix(4)) { item in homeworkButton(item) }
                    SectionCaption(title:"Today's lessons")
                    lessonList(for:Date())
                    SyncFooter(date:store.week(Date())?.refreshed)
                }
            }.padding(.horizontal,20).padding(.bottom,20)
        }.background(Palette.background).toolbar { refreshButton }.refreshable { store.refresh(); await store.waitForRefresh() }
    }
    var welcome: some View {
        VStack(alignment:.leading,spacing:20) {
            Image(systemName:"square.stack.3d.up.fill").font(.system(size:40)).foregroundStyle(Palette.teal)
            Text("A calmer school day.").font(.title2.bold())
            Text("Lessons, deadlines and a clear view of what's next. Connect your Arbor account to get started.").font(.subheadline).foregroundStyle(.secondary)
            Button { store.connect() } label: { Label("Connect Arbor",systemImage:"arrow.right").frame(maxWidth:.infinity).padding(.vertical,6) }.buttonStyle(.borderedProminent).controlSize(.large)
            Button { store.useDemo() } label: { Text("Explore the design preview").frame(maxWidth:.infinity) }.font(.subheadline.bold())
            Text("Your login stays with Arbor. Saved school data stays on your device.").font(.caption).foregroundStyle(.secondary)
        }.padding(24).background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:26))
    }
    func nextLesson(_ lesson: Lesson) -> some View {
        let running=(lesson.startDate ?? .distantFuture)<=Date()
        let isToday=lesson.day==SchoolDates.dayKey(Date())
        return VStack(alignment:.leading,spacing:18) {
            HStack {
                Label(running ? "HAPPENING NOW" : "UP NEXT",systemImage:running ? "circle.fill" : "arrow.up.right").font(.system(size:10,weight:.bold)).tracking(1.7)
                Spacer()
                Text(isToday ? "TODAY" : SchoolDates.label(lesson.startDate ?? Date(),"EEE d MMM").uppercased()).font(.system(size:10,weight:.bold))
            }.foregroundStyle(.white.opacity(0.7))
            Text(lesson.title).font(.system(size:30,weight:.bold,design:.rounded)).foregroundStyle(.white)
            HStack(spacing:15) {
                Label(lesson.start+"–"+lesson.end,systemImage:"clock")
                if let room=lesson.room { Label(room,systemImage:"mappin") }
            }.font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.85))
            if let teacher=lesson.teacher, !teacher.isEmpty {
                Label(teacher,systemImage:"person").font(.subheadline).foregroundStyle(.white.opacity(0.85))
            }
            if !isToday { Text("Your next saved school day").font(.caption).foregroundStyle(.white.opacity(0.6)) }
        }.padding(24).frame(maxWidth:.infinity,alignment:.leading)
            .background(LinearGradient(colors:[Palette.navy,Color(red:0.08,green:0.31,blue:0.33)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:26))
    }
    @ViewBuilder func lessonList(for date:Date) -> some View {
        if let week=store.week(date), week.days.contains(SchoolDates.dayKey(date)) {
            let lessons=week.lessons.filter { $0.day==SchoolDates.dayKey(date) }
            if lessons.isEmpty { EmptyCard(icon:"leaf",title:"No saved events",detail:"Arbor showed no events for this date at the last refresh.") }
            ForEach(lessons) { LessonRow(lesson:$0) }
        } else if [1,7].contains(SchoolDates.calendar.component(.weekday,from:date)), store.week(date) != nil {
            EmptyCard(icon:"sun.max",title:"Weekend",detail:"The synced five-day view covers Monday to Friday. Check Arbor for weekend events.")
        } else {
            EmptyCard(icon:"calendar.badge.exclamationmark",title:"This day isn't synced yet",detail:"Tap refresh to fetch this week from Arbor.")
        }
    }
    var week: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                banners
                HStack {
                    Button { selectedDate=SchoolDates.addingDays(-7,to:selectedDate) } label: { Image(systemName:"chevron.left").frame(width:40,height:40) }.accessibilityLabel("Previous week")
                    Spacer()
                    VStack(spacing:3) {
                        Text(SchoolDates.label(selectedDate,"MMMM yyyy")).font(.headline)
                        Text("Week of "+SchoolDates.label(SchoolDates.parseDay(SchoolDates.weekKey(selectedDate))!,"d MMM")).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { selectedDate=SchoolDates.addingDays(7,to:selectedDate) } label: { Image(systemName:"chevron.right").frame(width:40,height:40) }.accessibilityLabel("Next week")
                }
                let monday=SchoolDates.parseDay(SchoolDates.weekKey(selectedDate))!
                HStack(spacing:5) {
                    ForEach(0..<7) { offset in
                        let day=SchoolDates.addingDays(offset,to:monday)
                        let selected=SchoolDates.dayKey(day)==SchoolDates.dayKey(selectedDate)
                        Button { selectedDate=day } label: {
                            VStack(spacing:9) { Text(SchoolDates.label(day,"EEEEE")).font(.caption2.bold()); Text(SchoolDates.label(day,"d")).font(.headline) }
                                .frame(maxWidth:.infinity).padding(.vertical,14).foregroundStyle(selected ? Color.white : Color.primary)
                                .background(selected ? Palette.teal : Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:15))
                        }.accessibilityLabel(SchoolDates.label(day,"EEEE d MMMM"))
                    }
                }
                Button("Jump to today") { selectedDate=Date() }.font(.caption.bold()).frame(maxWidth:.infinity)
                SectionCaption(title:SchoolDates.label(selectedDate,"EEEE d MMMM"))
                lessonList(for:selectedDate)
                SectionCaption(title:"Homework due")
                let due=store.visibleHomework.filter { $0.dueDay==SchoolDates.dayKey(selectedDate) }
                if due.isEmpty { Text(store.snapshot?.homeworkRefreshed == nil ? "Homework not synced yet." : "No saved deadlines for this date.").font(.subheadline).foregroundStyle(.secondary).padding(.vertical,8) }
                ForEach(due) { homeworkButton($0) }
                SyncFooter(date:store.week(selectedDate)?.refreshed)
            }.padding(20)
        }.background(Palette.background).navigationTitle("Your week").toolbar {
            ToolbarItem(placement:.topBarTrailing) { Button { store.refresh(week:selectedDate) } label: { Image(systemName:"arrow.clockwise") }.disabled(store.busy || store.isDemo).accessibilityLabel("Sync selected week") }
        }.refreshable { store.refresh(week:selectedDate); await store.waitForRefresh() }
    }
    @State private var subject = "All subjects"
    @State private var showSubmitted = false
    var homework: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                banners
                HStack {
                    Menu {
                        Button("All subjects") { subject="All subjects" }
                        ForEach(Array(Set(store.homework.map(\.course))).sorted(),id:\.self) { title in Button(title) { subject=title } }
                    } label: { Label(subject,systemImage:"line.3.horizontal.decrease").font(.subheadline.bold()) }
                    Spacer()
                    Toggle("Submitted",isOn:$showSubmitted).font(.caption).fixedSize()
                }.padding(.vertical,10)
                if !showSubmitted { Toggle("Show overdue",isOn:$store.showOverdue).font(.subheadline) }
                let items=store.visibleHomework.filter { (subject=="All subjects" || $0.course==subject) && $0.submitted==showSubmitted }
                if store.snapshot?.homeworkRefreshed == nil {
                    EmptyCard(icon:"tray",title:"Your homework lives here",detail:"Connect Arbor and refresh to load your assignments.")
                } else if items.isEmpty {
                    EmptyCard(icon:"checkmark.circle",title:"Nothing in this view",detail:"Try another subject or check submitted assignments.")
                }
                ForEach(showSubmitted ? ["Submitted"] : HomeworkPolicy.groups(showOverdue:store.showOverdue),id:\.self) { group in
                    let list=items.filter { item in
                        if showSubmitted { return true }
                        if group=="Overdue" { return item.isOverdue() }
                        let cutoff=SchoolDates.dayKey(SchoolDates.addingDays(7,to:Date()))
                        return !item.isOverdue() && (group=="Due soon" ? item.dueDay<=cutoff : item.dueDay>cutoff)
                    }
                    if !list.isEmpty { SectionCaption(title:group,trailing:"\(list.count)"); ForEach(list) { homeworkButton($0) } }
                }
                SyncFooter(date:store.snapshot?.homeworkRefreshed)
            }.padding(20)
        }.background(Palette.background).navigationTitle("Homework").toolbar { refreshButton }.refreshable { store.refresh(); await store.waitForRefresh() }
    }
    func homeworkButton(_ item:Homework) -> some View {
        HStack(spacing:0) {
            Button { selectedHomework=item } label: { HomeworkRow(item:item,showsChevron:false) }.buttonStyle(.plain)
            Button { store.markSubmitted(item) } label: {
                Group {
                    if store.assignmentWorkingID == item.id { ProgressView() }
                    else { Image(systemName:item.submitted ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(item.submitted ? Palette.teal : Color.secondary) }
                }.frame(width:48,height:48)
            }.buttonStyle(.plain).padding(.trailing,8)
                .disabled(store.busy || store.isDemo || item.submitted || item.requiresOriginalPortal || store.uncertainSubmissions.contains(item.id))
                .accessibilityLabel(item.submitted ? "Submitted in Arbor" : "Mark \(item.title) as submitted in Arbor")
        }.background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:20))
    }
    var refreshButton: some ToolbarContent {
        ToolbarItem(placement:.topBarTrailing) {
            Button { store.refresh() } label: { Image(systemName:"arrow.clockwise") }.disabled(store.busy || store.isDemo || store.snapshot == nil).accessibilityLabel("Refresh Arbor")
        }
    }
    var settings: some View {
        Form {
            if store.isDemo { Section { Text("Design preview · fictional data"); Button("Exit preview") { store.leaveDemo() } } }
            Section("Arbor account") {
                if let snapshot=store.snapshot { LabeledContent("Signed in as",value:snapshot.name) }
                Text("Nova Hreod Academy").foregroundStyle(.secondary)
                Button(store.snapshot == nil ? "Connect Arbor" : "Sign in again") { store.connect() }.disabled(store.busy)
                Button("Open original Arbor") { store.openArbor() }.disabled(store.busy || store.isDemo)
            }
            Section {
                Toggle("Homework reminders",isOn:Binding(get:{store.homeworkReminders},set:{ value in Task { await store.setReminders(homework:value) } }))
                Toggle("Detention alerts",isOn:Binding(get:{store.detentionAlerts},set:{ value in Task { await store.setReminders(detentions:value) } }))
            } header: { Text("Notifications") } footer: {
                Text("Homework reminders arrive at 6 pm the day before a deadline. Detentions are flagged when a sync detects them, with another reminder 30 minutes before. iOS chooses background refresh times; checks can be delayed or suspended, so alerts may not be immediate. Only events visible in the synced calendar can be detected.")
            }.disabled(store.isDemo)
            Section("Connection") {
                LabeledContent("Homework",value:store.snapshot?.homeworkRefreshed.map { SchoolDates.label($0,"d MMM, HH:mm") } ?? "Not synced")
                LabeledContent("Saved weeks",value:"\(store.snapshot?.weeks.count ?? 0)")
                Button("Refresh now") { store.refresh() }.disabled(store.busy || store.isDemo || store.snapshot == nil)
                if store.busy { Label(store.activity,systemImage:"arrow.triangle.2.circlepath").font(.caption) }
                if let error=store.error { Text(error).font(.caption).foregroundStyle(.orange) }
            }
            Section("Design") { Button("Explore fictional preview") { store.useDemo() }.disabled(store.busy) }
            Section {
                Text("Daybook is an unofficial personal companion. Your password is entered directly into Arbor's page. Sessions and saved school data stay on this device. Arbor can expire your session or change its pages; the app will show sync errors when that happens.").font(.caption).foregroundStyle(.secondary)
                Button("Sign out and clear saved data",role:.destructive) { confirmSignOut=true }
            }
        }.navigationTitle("Settings").confirmationDialog("Sign out and remove this app's saved school data?",isPresented:$confirmSignOut,titleVisibility:.visible) {
            Button("Sign out",role:.destructive) { Task { await store.signOut() } }
        }
    }
}

struct HomeworkDetail: View {
    let item: Homework
    let openArbor: () -> Void
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    var current: Homework { store.homework.first(where:{$0.id==item.id}) ?? item }
    var detail: AssignmentDetail? { store.assignmentDetail(item.id) }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SubjectIcon(subject:current.course)
                    Text(current.course.uppercased()).font(.caption.bold()).tracking(2).foregroundStyle(Palette.subject(current.course))
                    Text(current.title).font(.largeTitle.bold())
                    Label(current.dueDate.map { SchoolDates.label($0,"EEEE d MMMM yyyy") } ?? "Deadline unavailable",systemImage:"calendar").font(.subheadline)
                    Label(current.status,systemImage:current.submitted ? "checkmark.circle.fill" : "clock").font(.subheadline).foregroundStyle(.secondary)
                    if store.assignmentWorkingID == item.id { HStack(spacing:10) { ProgressView(); Text(store.activity).font(.caption) } }
                    if let error=store.assignmentErrors[item.id] {
                        Text(error).font(.subheadline).foregroundStyle(.orange)
                        Button("Refresh assignment status") { Task { await store.loadAssignment(current) } }.disabled(store.busy)
                    }
                    Divider()
                    Text("Instructions").font(.headline)
                    if let instructions=detail?.instructions ?? current.instructions, !instructions.isEmpty {
                        Text(instructions).font(.body).textSelection(.enabled)
                    } else {
                        Text(detail == nil ? "Loading your teacher's instructions…" : "No written instructions provided.").foregroundStyle(.secondary)
                    }
                    if let links=detail?.links, !links.isEmpty {
                        ForEach(links) { link in
                            if let url=URL(string:link.url) {
                                Link(destination:url) {
                                    Label(link.title == link.url ? (url.host ?? "Open task") : link.title,systemImage:"arrow.up.right.square").font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                }
                            }
                        }
                    }
                    if current.submitted {
                        Label("Submitted in Arbor",systemImage:"checkmark.circle.fill").font(.headline).foregroundStyle(Palette.teal)
                    } else if detail?.canSubmit == true {
                        Button { store.markSubmitted(current) } label: {
                            Label("Mark as submitted",systemImage:"checkmark.circle").frame(maxWidth:.infinity).padding(.vertical,6)
                        }.buttonStyle(.borderedProminent).controlSize(.large)
                            .disabled(store.busy || store.isDemo || store.uncertainSubmissions.contains(item.id))
                        Text("This updates the assignment's status in Arbor.").font(.caption).foregroundStyle(.secondary)
                    } else if detail != nil {
                        Text("Use original Arbor for any required submission options or file uploads.").font(.caption).foregroundStyle(.secondary)
                    }
                    if !current.sourcePath.isEmpty {
                        Button(action:openArbor) { Label("More options in Arbor",systemImage:"arrow.up.right.square").frame(maxWidth:.infinity) }.buttonStyle(.bordered).disabled(store.busy)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(24)
            }.toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(Palette.teal)
            .task(id:item.id) { await store.loadAssignment(current) }
            .sheet(isPresented:$store.showPortal,onDismiss:store.portalDismissed) { PortalSheet().environmentObject(store) }
    }
}
struct PortalSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
                Text(store.loginMode ? "Sign in on Arbor. Daybook will close this page and sync automatically." : "Original Arbor · close when you're finished.").font(.caption).foregroundStyle(.secondary).padding(12).frame(maxWidth:.infinity).background(Color(uiColor:.secondarySystemBackground))
                PortalWebView(connection:store.connection)
                PortalNavigationStatus(connection:store.connection)
            }.navigationTitle(store.loginMode ? "Arbor sign-in" : "Arbor").navigationBarTitleDisplayMode(.inline).toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Close") { dismiss() } }
                if !store.loginMode {
                    ToolbarItem(placement:.confirmationAction) { Button("Sync") { store.closePortalAndSync() } }
                }
            }
        }.tint(Palette.teal)
    }
}
struct PortalNavigationStatus: View {
    @ObservedObject var connection: PortalConnection
    var body: some View {
        if let error=connection.navigationError { Text(error).font(.caption).foregroundStyle(.orange).padding(12) }
    }
}
