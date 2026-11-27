package app.personal.daybook;
import android.app.Instrumentation;
import android.os.Bundle;
import org.json.*;

public final class DeviceChecks extends Instrumentation {
 int checks;
 void check(boolean value,String name){if(!value)throw new AssertionError(name);checks++;}
 @Override public void onCreate(Bundle args){super.onCreate(args);start();}
 @Override public void onStart(){Bundle results=new Bundle();try{
  JSONObject h=Data.obj("{\"title\":\"Essay\",\"course\":\"English\",\"dueDay\":\"2026-11-27\"}");JSONObject d=Data.obj("{\"title\":\"Essay\",\"course\":\"English: Year 11: 11-X3/En\",\"dueDay\":\"2026-11-27\",\"url\":\"https://nova-hreod-academy.uk.arbor.sc/?/students/schoolwork-ui/overview/schoolwork-id/123\"}");
  check(Portal.matches(h,d),"same assignment and aliased course");
  Data.put(d,"course","Science");check(!Portal.matches(h,d),"cross-course submission blocked");Data.put(d,"course","English");
  Data.put(h,"ambiguous",true);check(!Portal.matches(h,d),"ambiguous submission blocked");Data.put(h,"ambiguous",false);
  Data.put(h,"detailURL","https://nova-hreod-academy.uk.arbor.sc/?/students/schoolwork-ui/overview/schoolwork-id/999");check(!Portal.matches(h,d),"cached schoolwork mismatch blocked");
  Data.put(h,"detailURL",d.optString("url"));check(Portal.matches(h,d),"exact schoolwork matches");
  Data.put(d,"dueDay","2026-11-28");check(!Portal.matches(h,d),"changed deadline blocked");
  check(Portal.trusted("https://login.arbor.sc/"),"official login permitted");
  check(!Portal.trusted("http://nova-hreod-academy.uk.arbor.sc/"),"cleartext login blocked");
  check(!Portal.trusted("https://nova-hreod-academy.uk.arbor.sc.evil.example/"),"lookalike host blocked");
  try{Portal.schoolURL("https://evil.example/");throw new AssertionError("external school URL permitted");}catch(Exception expected){checks++;}
  check(Portal.schoolURL("/?/students/home-ui/dashboard").equals(Portal.ORIGIN+Portal.DASH),"relative school paths resolve");
  Data data=new Data(getTargetContext());String original=data.snapshot.toString();data.preview();check(data.demo,"preview explicitly labelled");check(data.homework().size()==2,"preview assignments");check(data.lessons().size()==25,"preview five distinct weekdays");data.demo=false;data.load();check(data.snapshot.toString().equals(original),"preview leaves real cache untouched");
  JSONObject live=Data.obj("{\"homework\":[{\"id\":\"task\",\"ambiguous\":true},{\"id\":\"task|duplicate-2\",\"ambiguous\":true}]}");
  check(Portal.uniqueHomework(live,"task")==null,"fresh duplicate cannot authorize opening or submission");
  live=Data.obj("{\"homework\":[{\"id\":\"task\",\"ambiguous\":false}]}");
  check(Portal.uniqueHomework(live,"task")!=null,"fresh unique assignment can be opened");
  check(Portal.uniqueHomework(live,"missing")==null,"moved homework cannot be opened");
  android.content.Context isolated=new android.content.ContextWrapper(getTargetContext()) {
   @Override public java.io.File getFilesDir(){java.io.File f=new java.io.File(super.getFilesDir(),"regression-checks");f.mkdirs();return f;}
   @Override public android.content.SharedPreferences getSharedPreferences(String n,int mode){return super.getSharedPreferences("regression-"+n,mode);}
   @Override public android.content.Context getApplicationContext(){return this;}
  };
  Data foreground=new Data(isolated);foreground.clear();Data stale=new Data(isolated);long lease=stale.generation;
  Data.put(stale.snapshot,"identity","old-account");foreground.clear();
  boolean blocked=false;try{stale.save(lease);}catch(java.util.concurrent.CancellationException expected){blocked=true;}
  check(blocked,"signed-out account generation rejects stale writer");
  check(!new Data(isolated).connected(),"stale save cannot restore cleared account");
  results.putString("stream",checks+" Android device checks passed\n");finish(-1,results);
 }catch(Throwable e){results.putString("stream","FAILED: "+e.toString());finish(0,results);}}
}
