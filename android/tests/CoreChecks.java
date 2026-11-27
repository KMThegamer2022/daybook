package app.personal.daybook;
import java.time.*;
public class CoreChecks {
 static int checks;
 static void check(boolean b,String message) { if(!b)throw new AssertionError(message);checks++;System.out.println("PASS: "+message); }
 public static void main(String[] args) {
  check(Core.today(Instant.parse("2026-07-01T23:30:00Z")).equals("2026-07-02"),"London summer midnight");
  check(Core.monday("2026-11-27").equals("2026-11-23"),"school week starts Monday");
  check(Core.submitted("Submitted - waiting for teacher to mark"),"awaiting marking is submitted");
  check(!Core.submitted("Waiting for student to submit"),"outstanding status is not submitted");
  check(!Core.submitted("Not submitted"),"not submitted remains outstanding");
  check(Core.group("2026-11-27",false,"2026-11-27",false).equals("Due soon"),"due today is due soon");
  check(Core.group("2026-11-26",false,"2026-11-27",false)==null,"overdue hidden by default");
  check(Core.group("2026-11-26",false,"2026-11-27",true).equals("Overdue"),"overdue opt in");
  check(Core.group("2026-12-20",false,"2026-11-27",false).equals("Upcoming"),"future group");
  check(Core.sameCourse("English: Year 11: 11-X3/En","English"),"full course aliases match");
  check(!Core.sameCourse("Science","English"),"different courses cannot authorize submission");
  check(Core.schoolworkID("https://school/?/students/schoolwork-ui/overview/schoolwork-id/123").equals("123"),"assignment id extracted");
  check(!Core.validDay("2026-02-30"),"impossible dates rejected");
  check(Core.visible("2026-11-20","Submitted",false,false,"2026-11-27")==false,"submitted excluded from outstanding");
  check(Core.visible("2026-11-20","Submitted",true,false,"2026-11-27"),"submitted tab retains past work");
  check(Core.currentSelection("B",2,"B",2),"matching assignment callback accepted");
  check(!Core.currentSelection("B",2,"A",1),"stale instructions cannot appear under another assignment");
  check(!Core.currentSelection("A",3,"A",1),"closed and reopened detail rejects old callback");
  check(!Core.needsRefresh(1000000,1005000,true),"fresh saved data opens without a blocking sync");
  check(Core.needsRefresh(1000000,2000000,true),"stale homework refreshes automatically");
  check(Core.needsRefresh(1000000,1005000,false),"missing current week refreshes even with fresh homework");
  System.out.println(checks+" Android core checks passed");
 }
}
