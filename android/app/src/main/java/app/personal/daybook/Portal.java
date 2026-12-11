package app.personal.daybook;

import android.annotation.SuppressLint;
import android.content.*;
import android.net.Uri;
import android.os.*;
import android.webkit.*;
import org.json.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;

final class Portal {
 static final String HOST="nova-hreod-academy.uk.arbor.sc", ORIGIN="https://"+HOST, DASH="/?/students/home-ui/dashboard";
 final WebView web;
 final Handler main=new Handler(Looper.getMainLooper());
 final AtomicInteger epoch=new AtomicInteger();
 volatile boolean finished;
 volatile String navigationError;
 final String reader;
 interface Result {void done(JSONObject result);}
 @SuppressLint("SetJavaScriptEnabled") Portal(Context c) throws Exception {
  try(java.io.InputStream input=c.getAssets().open("PortalReader.js");java.io.ByteArrayOutputStream bytes=new java.io.ByteArrayOutputStream()){byte[] buffer=new byte[8192];int n;while((n=input.read(buffer))!=-1)bytes.write(buffer,0,n);reader=bytes.toString(StandardCharsets.UTF_8.name());}
  web=new WebView(c);WebSettings s=web.getSettings();s.setJavaScriptEnabled(true);s.setDomStorageEnabled(true);s.setAllowFileAccess(false);s.setAllowContentAccess(false);s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);s.setSupportMultipleWindows(false);
  CookieManager.getInstance().setAcceptCookie(true);CookieManager.getInstance().setAcceptThirdPartyCookies(web,false);
  WebView.setWebContentsDebuggingEnabled(BuildConfig.DEBUG);
  web.setWebViewClient(new WebViewClient(){
   @Override public void onPageStarted(WebView v,String url,android.graphics.Bitmap icon){finished=false;}
   @Override public void onPageFinished(WebView v,String url){finished=true;CookieManager.getInstance().flush();}
   @Override public void onReceivedError(WebView v,WebResourceRequest r,WebResourceError e){if(r.isForMainFrame())navigationError="Arbor could not be reached. Check your connection and try again.";}
   @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){if(!r.isForMainFrame())return false;String url=r.getUrl().toString();if(trusted(url))return false;if(r.hasGesture())external(c,url);else navigationError="Arbor tried to open an unsupported sign-in destination.";return true;}
  });
 }
 static String schoolURL(String path) throws Exception {Uri u=Uri.parse(path.startsWith("/")?ORIGIN+path:path);if(!"https".equals(u.getScheme())||!HOST.equals(u.getHost()))throw new Exception("Arbor supplied an invalid page link.");return u.toString();}
 static boolean trusted(String url){Uri u=Uri.parse(url);return "https".equals(u.getScheme())&&Arrays.asList(HOST,"login.arbor.sc","accounts.google.com","login.microsoftonline.com","login.live.com").contains(u.getHost());}
 static void external(Context c,String url){Uri u=Uri.parse(url);if(!Arrays.asList("https","http","mailto").contains(u.getScheme()))return;try{c.startActivity(new Intent(Intent.ACTION_VIEW,u).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));}catch(Exception ignored){}}
 void load(String url){finished=false;navigationError=null;web.loadUrl(url);}
 void readUI(String kind,Result cb){String url=web.getUrl();if(url==null||!HOST.equals(Uri.parse(url).getHost())){cb.done(Data.put(new JSONObject(),"kind","login"));return;}web.evaluateJavascript("JSON.stringify(("+reader+").read("+JSONObject.quote(kind)+"))",value->{try{cb.done(new JSONObject(new JSONTokener(value).nextValue().toString()));}catch(Exception e){cb.done(Data.put(new JSONObject(),"kind","error"));}});}
 void cancel(){epoch.incrementAndGet();main.post(()->{web.stopLoading();});}
 void check(int token) throws Exception {if(epoch.get()!=token||Thread.currentThread().isInterrupted())throw new CancellationException("Cancelled");}
 <T>T ui(Callable<T> callable) throws Exception {CompletableFuture<T> f=new CompletableFuture<>();main.post(()->{try{f.complete(callable.call());}catch(Exception e){f.completeExceptionally(e);}});return f.get(30,TimeUnit.SECONDS);}
 Object eval(String script,int token) throws Exception {check(token);CompletableFuture<Object> f=new CompletableFuture<>();main.post(()->{if(epoch.get()!=token){f.completeExceptionally(new CancellationException());return;}String url=web.getUrl();if(url==null||!HOST.equals(Uri.parse(url).getHost())){f.completeExceptionally(new Exception("Your Arbor session expired. Sign in again."));return;}web.evaluateJavascript(script,v->{try{f.complete(new JSONTokener(v).nextValue());}catch(Exception e){f.completeExceptionally(e);}});});Object r=f.get(30,TimeUnit.SECONDS);check(token);return r;}
 JSONObject read(String kind,int token) throws Exception {Object v=eval("JSON.stringify(("+reader+").read("+JSONObject.quote(kind)+"))",token);return Data.obj(v.toString());}
 JSONObject page(String path,String kind,int token) throws Exception {String url=schoolURL(path);check(token);ui(()->{load(url);return null;});long deadline=System.currentTimeMillis()+30000;String error="Arbor is taking too long. Your saved data is still available.";
  while(System.currentTimeMillis()<deadline){check(token);if(navigationError!=null)throw new Exception(navigationError);if(finished){JSONObject r=read(kind,token);if(r.optString("kind").equals("login"))throw new Exception("Your Arbor session expired. Sign in again.");if(kind.equals(r.optString("kind")))return r;error=r.optString("error",error);}Thread.sleep(100);}throw new Exception(error);
 }
 JSONObject teachers(int token) throws Exception {
  String key="__daybook_"+UUID.randomUUID().toString().replace("-","");
  eval("(()=>{("+reader+").calendarWithTeachers().then(r=>window['"+key+"']=JSON.stringify(r)).catch(()=>window['"+key+"']='{}');return true;})()",token);
  long end=System.currentTimeMillis()+45000;
  while(System.currentTimeMillis()<end){check(token);Object v=eval("window['"+key+"']||null",token);if(v instanceof String){eval("delete window['"+key+"']",token);return Data.obj((String)v);}Thread.sleep(200);}throw new Exception("Teacher details took too long. Refresh this week.");
 }
 JSONObject calendar(String path,String monday,int token) throws Exception {return calendar(path,monday,false,token);}
 JSONObject calendar(String path,String monday,boolean continuing,int token) throws Exception {
  // Within one sync, start from the calendar already shown instead of reloading and walking back from today.
  JSONObject r=null;if(continuing)try{r=read("calendar",token);}catch(CancellationException e){throw e;}catch(Exception ignored){}if(r==null||!"calendar".equals(r.optString("kind")))r=page(path,"calendar",token);Set<String> expected=new LinkedHashSet<>();for(int i=0;i<5;i++)expected.add(Core.plus(monday,i));Map<String,List<JSONObject>> collected=new LinkedHashMap<>();boolean aligned=false;
  for(int step=0;step<100;step++){
   check(token);JSONArray days=Data.array(r,"days");if(days.length()==0)throw new Exception("Calendar dates are missing.");String first=days.optString(0);if(first.equals(monday))aligned=true;
   if(aligned){JSONObject enriched=teachers(token);if(!Data.array(enriched,"days").toString().equals(days.toString())||!ids(r).equals(ids(enriched)))throw new Exception("Calendar moved while reading teacher names. Refresh this week.");
    for(int i=0;i<days.length();i++){String day=days.optString(i);if(!expected.contains(day))throw new Exception("Calendar moved outside the requested week.");List<JSONObject> events=new ArrayList<>();for(JSONObject l:Data.list(Data.array(enriched,"lessons"))){if(!expected.contains(l.optString("day")))throw new Exception("Lesson dates changed.");if(day.equals(l.optString("day")))events.add(l);}collected.put(day,events);}
    if(collected.keySet().containsAll(expected)){JSONArray lessons=new JSONArray(),allDays=new JSONArray();for(String day:expected){allDays.put(day);for(JSONObject l:collected.get(day))lessons.put(l);}return Data.put(Data.put(Data.put(new JSONObject(),"kind","calendar"),"days",allDays),"lessons",lessons);}
   }
   String label=aligned||first.compareTo(monday)<0?">":"<";
   Object clicked=eval("(()=>{const e=Array.from(document.querySelectorAll('a,button,[role=button],.x-btn')).find(e=>e.textContent.trim()==="+JSONObject.quote(label)+"&&e.getClientRects().length&&!e.classList.contains('x-item-disabled'));return !!("+reader+").activate(e);})()",token);
   if(!Boolean.TRUE.equals(clicked))throw new Exception("Calendar navigation changed. Check original Arbor.");
   long until=System.currentTimeMillis()+20000;JSONObject next=null;
   while(System.currentTimeMillis()<until){Thread.sleep(150);JSONObject candidate=read("calendar",token);if("login".equals(candidate.optString("kind")))throw new Exception("Sign in again to Arbor.");if("calendar".equals(candidate.optString("kind"))&&!first.equals(Data.array(candidate,"days").optString(0))&&Collections.disjoint(ids(candidate),ids(r))){Thread.sleep(300);JSONObject stable=read("calendar",token);if(Data.array(stable,"days").toString().equals(Data.array(candidate,"days").toString())&&Data.array(stable,"lessons").toString().equals(Data.array(candidate,"lessons").toString())){next=stable;break;}}}
   if(next==null)throw new Exception("The next calendar page did not load.");r=next;
  }throw new Exception("Choose a week within twelve weeks of today.");
 }
 static Set<String> ids(JSONObject r){Set<String> out=new HashSet<>();for(JSONObject l:Data.list(Data.array(r,"lessons")))out.add(l.optString("id"));return out;}
 JSONObject assignment(JSONObject item,int token) throws Exception {
  if(item.optBoolean("ambiguous"))throw new Exception("Several assignments share this title and deadline. Choose it in original Arbor.");
  String url=item.optString("detailURL");if(!Core.schoolworkID(url).isEmpty()){page(url,"assignment",token);}else{
   JSONObject live=page(item.optString("sourcePath"),"homework",token);
   if(uniqueHomework(live,item.optString("id"))==null)throw new Exception("This assignment moved or became ambiguous. Refresh or choose it in original Arbor.");
   Object ok=eval("(()=>{const r=("+reader+").read('homework');const matches=(r.homework||[]).filter(x=>x.id==="+JSONObject.quote(item.optString("id"))+");if(matches.length!==1||matches[0].ambiguous)return false;const i=r.homework.indexOf(matches[0]);const main=document.querySelector('[aria-label=\"Main content\"]')||document.body;const rows=Array.from(main.querySelectorAll('.mis-property-row')).filter(r=>/\\(Due\\s/i.test(r.querySelector('[data-ref=\"inputEl\"]')?.textContent||''));return i>=0&&!!("+reader+").activate(rows[i]);})()",token);
   if(!Boolean.TRUE.equals(ok))throw new Exception("Assignment moved. Select it in original Arbor.");
  }
  return awaitAssignment(item,false,token,20000);
 }
 JSONObject awaitAssignment(JSONObject item,boolean submitted,int token,int timeout) throws Exception {long end=System.currentTimeMillis()+timeout;while(System.currentTimeMillis()<end){JSONObject r=read("assignment",token);if("login".equals(r.optString("kind")))throw new Exception("Your Arbor session expired. Sign in again.");JSONObject d=r.optJSONObject("assignment");if(d!=null){if(!matches(item,d))throw new Exception("Arbor opened a different assignment. No further action was taken.");if(!submitted||Core.submitted(d.optString("status")))return d;}Thread.sleep(150);}throw new Exception(submitted?"Arbor has not confirmed submission. Refresh its status before trying again.":"Assignment details did not load.");}
 static JSONObject uniqueHomework(JSONObject live,String id){JSONObject found=null;for(JSONObject h:Data.list(Data.array(live,"homework"))){if(!id.equals(h.optString("id")))continue;if(found!=null||h.optBoolean("ambiguous"))return null;found=h;}return found;}
 static boolean matches(JSONObject item,JSONObject d){String cached=Core.schoolworkID(item.optString("detailURL"));return !item.optBoolean("ambiguous")&&item.optString("title").equals(d.optString("title"))&&item.optString("dueDay").equals(d.optString("dueDay"))&&Core.sameCourse(item.optString("course"),d.optString("course"))&&(cached.isEmpty()||cached.equals(Core.schoolworkID(d.optString("url"))));}
 void destroy(){cancel();main.post(web::destroy);}
}
