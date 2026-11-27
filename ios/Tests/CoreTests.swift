import Foundation

@main struct CoreTests {
 static func main() throws {
  func check(_ condition: @autoclosure () -> Bool, _ name: String) { if !condition() { fatalError("FAIL: \(name)") }; print("PASS: \(name)") }
  let d = SchoolDates.parseDay("2026-07-01")!
  let late = SchoolDates.at("23:59", on: "2026-07-01")!
  let nextDay = SchoolDates.at("00:01", on: "2026-07-02")!
  check(SchoolDates.dayKey(d) == "2026-07-01", "London summer date roundtrip")
  let hw = Homework(id: "a", title: "Example", course: "English", dueDay: "2026-07-01", status: "Waiting for student to submit", sourcePath: "/?/students/home-ui/assignments-due")
  check(!hw.isOverdue(now: late), "date-only homework is due all day")
  check(hw.isOverdue(now: nextDay), "homework becomes overdue next school day")
  check(SchoolDates.weekKey(SchoolDates.parseDay("2026-11-29")!) == "2026-11-23", "Sunday belongs to preceding Monday")
  check(SchoolDates.parseDay("2026-02-30") == nil, "invalid calendar date rejected")
  check(SchoolDates.at("26:00", on:"2026-11-24") == nil, "invalid lesson time rejected")
  let lesson = Lesson(id: "x", title: "English", day: "2026-07-01", start: "09:00", end: "10:00", room: nil, teacher: nil)
  check(lesson.endDate! > lesson.startDate!, "lesson chronology")
  check(Agenda.nextLesson([lesson], now: SchoolDates.at("09:30", on:"2026-07-01")!)?.id == "x", "current lesson remains visible")
  check(Agenda.nextLesson([lesson], now: SchoolDates.at("10:00", on:"2026-07-01")!) == nil, "finished lessons excluded")
  let submitted = Homework(id:"b", title:"Done", course:"English", dueDay:"2026-07-01", status:"Submitted", sourcePath:hw.sourcePath)
  check(!submitted.isOverdue(now:nextDay), "submitted assignment not overdue")
  let encoded = try JSONEncoder().encode(hw)
  let decoded = try JSONDecoder().decode(Homework.self, from: encoded)
  check(decoded.id == "a", "snapshot data roundtrip")
  let future = Lesson(id:"detention",title:"After-school detention",day:"2026-07-02",start:"15:15",end:"15:45",room:nil,teacher:nil)
  check(DetentionPlan.newEvents([future], previousIDs: [], now:late).count == 1, "new future detention flagged")
  check(DetentionPlan.newEvents([future], previousIDs: ["detention"], now:late).isEmpty, "known detention not notified twice")
  check(DetentionPlan.newEvents([future], previousIDs: nil, now:late).isEmpty, "first sync establishes alert baseline")
  check(DetentionPlan.newEvents([future], previousIDs: [], now:SchoolDates.at("16:00",on:"2026-07-02")!).isEmpty, "expired detention not notified")
  check(DetentionPlan.newEvents([lesson], previousIDs: [], now:d).isEmpty, "ordinary lesson not a detention alert")
  var accumulator = CalendarAccumulator(monday:"2026-06-29")
  check(accumulator.add(days:["2026-07-01"],lessons:[lesson]), "dated day page accepted")
  check(!accumulator.isComplete, "one day cannot masquerade as synced week")
  check(!accumulator.add(days:["2026-07-02"],lessons:[lesson]), "lesson date must match page date")
  for day in ["2026-06-29","2026-06-30","2026-07-02","2026-07-03"] { _ = accumulator.add(days:[day],lessons:[]) }
  check(accumulator.isComplete && accumulator.lessons.count == 1, "five explicit day pages complete one week")
  let awaitingMark = Homework(id:"marked-later",title:"Example",course:"English",dueDay:"2026-07-01",status:"Submitted - waiting for teacher to mark",sourcePath:hw.sourcePath)
  check(awaitingMark.submitted && !awaitingMark.isOverdue(now:nextDay), "awaiting teacher marking is submitted rather than overdue")
  let hidden = HomeworkPolicy.visible([hw,submitted], showOverdue:false, now:nextDay)
  check(hidden.count == 1 && hidden.first?.submitted == true, "overdue hidden without hiding submitted work")
  check(HomeworkPolicy.visible([hw],showOverdue:true,now:nextDay).count == 1, "explicit toggle reveals overdue")
  check(HomeworkPolicy.groups(showOverdue:true).first == "Due soon", "due soon precedes overdue")
  var handoff = LoginHandoff()
  handoff.begin(); check(!handoff.dismissed(), "closing login early does not sync")
  handoff.begin(); handoff.authenticated(); check(handoff.dismissed(), "verified login schedules sync after dismissal")
  check(!handoff.dismissed(), "login completion sync happens once")
  let detail = AssignmentDetail(title:hw.title,course:hw.course,dueDay:hw.dueDay,status:hw.status,instructions:"Example instructions",links:[],canSubmit:true,url:"https://example.invalid/assignment")
  check(detail.matches(hw), "submission detail matches selected title and date")
  var other = hw; other.dueDay="2026-07-02"
  check(!detail.matches(other), "different assignment deadline blocks write")
  var otherCourse = hw; otherCourse.course = "Science"
  check(!detail.matches(otherCourse), "same title and deadline in another course blocks write")
  var known = hw; known.detailURL = "https://example.invalid/?/students/schoolwork-ui/overview/schoolwork-id/123"
  var wrongID = detail; wrongID.url = "https://example.invalid/?/students/schoolwork-ui/overview/schoolwork-id/456"
  check(!wrongID.matches(known), "cached Arbor assignment identifier must match")
  var fullCourse = detail; fullCourse.course = "English: Year 11: 11-A/En"
  check(fullCourse.matches(hw), "full Arbor course matches native subject label")
  var ambiguous = hw; ambiguous.ambiguous = true
  check(!detail.matches(ambiguous), "ambiguous list identity cannot authorize submission")
  print("33 core checks passed")
 }
}
