package app.personal.daybook;

import org.json.*;
import java.util.*;
import java.util.concurrent.*;

final class Sync {
 static final java.util.concurrent.locks.ReentrantLock SESSION_LOCK=new java.util.concurrent.locks.ReentrantLock();
 long operationGeneration;
 final Data data;final Portal portal;
 final ExecutorService executor=Executors.newSingleThreadExecutor();
 volatile boolean busy;
 volatile String activity="",error="";
 final Set<String> uncertain=new HashSet<>();
 Runnable changed=()->{};
 Sync(Data data,Portal portal){this.data=data;this.portal=portal;}
 interface Work {void run(int token)throws Exception;}
 void save(int token)throws Exception{synchronized(Data.LOCK){portal.check(token);data.save(operationGeneration);}}
 void status(String s){activity=s;portal.main.post(changed);}
 void run(Work work){if(busy)return;busy=true;error="";int token=portal.epoch.get();portal.main.post(changed);executor.execute(()->{try{SESSION_LOCK.lockInterruptibly();try{portal.check(token);if(!data.demo)data.load();operationGeneration=data.generation;work.run(token);}finally{SESSION_LOCK.unlock();}}catch(CancellationException ignored){}catch(Exception e){error=e.getMessage()==null?"Arbor could not complete this request.":e.getMessage();}finally{busy=false;activity="";portal.main.post(changed);}});}
 void account(int token)throws Exception{JSONObject a=portal.page(Portal.DASH,"dashboard",token);String id=a.optString("identity");if(id.isEmpty()||!id.equals(data.snapshot.optString("identity")))throw new Exception("The Arbor account changed. Sign out in Daybook before connecting another account.");}
 void refresh(String selected){refresh(selected,false);}
 void refresh(String selected,boolean calendarOnly){if(data.demo)return;run(token->{
  status("Connecting to Arbor…");JSONObject account=portal.page(Portal.DASH,"dashboard",token);String id=account.optString("identity"),old=data.snapshot.optString("identity");
  if(id.isEmpty())throw new Exception("Arbor account is not ready.");if(!old.isEmpty()&&!old.equals(id))throw new Exception("The Arbor account changed. Sign out in Daybook before connecting another account.");
  boolean baseline=data.snapshot.optBoolean("detentionBaseline");Set<String> oldDetentions=new HashSet<>();for(JSONObject l:data.lessons())if(l.optString("title").toLowerCase(Locale.UK).contains("detention"))oldDetentions.add(l.optString("id"));
  Data.put(data.snapshot,"identity",id);Data.put(data.snapshot,"name",account.optString("name"));JSONObject courses=Data.object(account,"courses");Data.put(data.snapshot,"courses",courses);save(token);
  List<String> errors=new ArrayList<>();
  if(!calendarOnly)try{status("Reading homework…");JSONObject routes=Data.object(account,"routes");if(routes.optString("due").isEmpty()||routes.optString("overdue").isEmpty()||routes.optString("submitted").isEmpty())routes=Data.object(portal.page("/?/students/home-ui/assignments","routes",token),"routes");Map<String,JSONObject> tasks=new LinkedHashMap<>();for(String key:new String[]{"due","overdue","submitted"}){String path=routes.optString(key);if(path.isEmpty())throw new Exception("Homework links are not ready.");for(JSONObject h:Data.list(Data.array(portal.page(path,"homework",token),"homework"))){Data.put(h,"course",courses.optString(h.optString("course"),Core.subject(h.optString("course"))));JSONObject cached=Data.object(Data.object(data.snapshot,"details"),h.optString("id"));if(Portal.matches(h,cached))Data.put(h,"detailURL",cached.optString("url"));if(tasks.containsKey(h.optString("id")))Data.put(h,"ambiguous",true);tasks.put(h.optString("id"),h);}}portal.check(token);Data.put(data.snapshot,"homework",Data.json(tasks.values()));Data.put(data.snapshot,"homeworkRefreshed",System.currentTimeMillis());uncertain.clear();save(token);}catch(CancellationException e){throw e;}catch(Exception e){errors.add("Homework: "+e.getMessage());}
  LinkedHashSet<String> targets=new LinkedHashSet<>();String mon=Core.monday(Core.today());targets.add(mon);targets.add(Core.plus(mon,7));if(selected!=null)targets.add(Core.monday(selected));String path=Data.object(account,"routes").optString("calendar");
  boolean calendarsComplete=true;boolean continuing=false;for(String week:targets){try{status("Reading week of "+Core.label(week,"d MMM")+"…");JSONObject cal=portal.calendar(path,week,continuing,token);continuing=true;for(JSONObject l:Data.list(Data.array(cal,"lessons")))Data.put(l,"title",courses.optString(l.optString("title"),Core.subject(l.optString("title"))));portal.check(token);JSONObject weeks=Data.object(data.snapshot,"weeks");Data.put(cal,"refreshed",System.currentTimeMillis());Data.put(weeks,week,cal);Data.put(data.snapshot,"weeks",weeks);save(token);}catch(CancellationException e){throw e;}catch(Exception e){calendarsComplete=false;errors.add("Calendar: "+e.getMessage());}}
  portal.check(token);if(calendarsComplete)Data.put(data.snapshot,"detentionBaseline",true);save(token);Reminders.reconcile(data,baseline&&calendarsComplete?oldDetentions:null);error=String.join("\n",errors);
 });}
 void detail(JSONObject item,java.util.function.Consumer<JSONObject> complete){if(data.demo){complete.accept(Data.put(Data.copy(item),"instructions","This is a fictional design preview. Connect Arbor to read your real teacher's instructions."));return;}run(token->{status("Reading assignment…");account(token);JSONObject detail=portal.assignment(item,token);portal.check(token);cache(item,detail,token);uncertain.remove(item.optString("id"));portal.main.post(()->complete.accept(detail));});}
 void submit(JSONObject item,java.util.function.Consumer<JSONObject> complete){if(data.demo||item.optBoolean("ambiguous")||uncertain.contains(item.optString("id")))return;run(token->{status("Checking assignment…");account(token);JSONObject detail=portal.assignment(item,token);if(Core.submitted(detail.optString("status"))){cache(item,detail,token);portal.main.post(()->complete.accept(detail));return;}if(!detail.optBoolean("canSubmit"))throw new Exception("This assignment needs an action in original Arbor.");portal.check(token);uncertain.add(item.optString("id"));status("Waiting for Arbor to confirm…");JSONObject result=Data.obj(portal.eval("JSON.stringify(("+portal.reader+").markSubmitted("+detail+"))",token).toString());if(!result.optBoolean("ok"))throw new Exception(result.optString("error","Arbor did not accept this action. Refresh its status."));Data.put(item,"detailURL",detail.optString("url"));
   JSONObject confirmed;
   try{confirmed=portal.awaitAssignment(item,true,token,8000);}catch(CancellationException e){throw e;}catch(Exception e){confirmed=portal.page(detail.optString("url"),"assignment",token).optJSONObject("assignment");if(confirmed==null||!Portal.matches(item,confirmed)||!Core.submitted(confirmed.optString("status")))throw new Exception("Submission not confirmed. Refresh its status before trying again.");}
   portal.check(token);cache(item,confirmed,token);uncertain.remove(item.optString("id"));Reminders.reconcile(data,null);JSONObject finalDetail=confirmed;portal.main.post(()->complete.accept(finalDetail));
  });}
 void cache(JSONObject item,JSONObject detail,int token)throws Exception{Data.put(item,"status",detail.optString("status"));Data.put(item,"detailURL",detail.optString("url"));JSONObject details=Data.object(data.snapshot,"details");Data.put(details,item.optString("id"),detail);Data.put(data.snapshot,"details",details);for(JSONObject saved:data.homework())if(saved.optString("id").equals(item.optString("id"))){Data.put(saved,"status",detail.optString("status"));Data.put(saved,"detailURL",detail.optString("url"));}save(token);}
 void close(){portal.cancel();executor.shutdownNow();}
}
