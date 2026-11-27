package app.personal.daybook;

import android.content.*;
import android.util.AtomicFile;
import org.json.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

final class Data {
 static JSONObject obj(String json) { try{return new JSONObject(json);}catch(Exception e){return new JSONObject();} }
 static JSONObject copy(JSONObject o) {return obj(o.toString());}
 static JSONArray array(JSONObject o,String key) {JSONArray a=o.optJSONArray(key);return a==null?new JSONArray():a;}
 static JSONObject object(JSONObject o,String key) {JSONObject v=o.optJSONObject(key);return v==null?new JSONObject():v;}
 static JSONObject put(JSONObject o,String k,Object v) {try{o.put(k,v);}catch(Exception ignored){}return o;}
 static List<JSONObject> list(JSONArray a) {List<JSONObject> r=new ArrayList<>();for(int i=0;i<a.length();i++){JSONObject v=a.optJSONObject(i);if(v!=null)r.add(v);}return r;}
 static JSONArray json(Collection<JSONObject> a) {JSONArray r=new JSONArray();for(JSONObject o:a)r.put(o);return r;}
 static final Object LOCK=new Object();
 long generation;
 final Context context;
 final android.content.SharedPreferences prefs;
 JSONObject snapshot;
 boolean demo;
 Data(Context c) {context=c.getApplicationContext();prefs=context.getSharedPreferences("daybook",0);load();}
 private AtomicFile file(){return new AtomicFile(new File(context.getFilesDir(),"snapshot.json"));}
 void load() {synchronized(LOCK){generation=prefs.getLong("accountGeneration",0);try{snapshot=obj(new String(file().readFully(),StandardCharsets.UTF_8));}catch(Exception e){snapshot=new JSONObject();}}}
 void save() {save(generation);}
 void save(long lease) {synchronized(LOCK){if(lease!=generation||prefs.getLong("accountGeneration",0)!=lease)throw new java.util.concurrent.CancellationException("The account was signed out.");if(demo)return;FileOutputStream stream=null;AtomicFile f=file();try{stream=f.startWrite();stream.write(snapshot.toString().getBytes(StandardCharsets.UTF_8));f.finishWrite(stream);}catch(Exception e){if(stream!=null)f.failWrite(stream);throw new IllegalStateException("Could not save school data on this device.",e);}}}
 void clear(){synchronized(LOCK){generation=prefs.getLong("accountGeneration",0)+1;prefs.edit().clear().putLong("accountGeneration",generation).commit();snapshot=new JSONObject();demo=false;file().delete();}}
 List<JSONObject> homework(){return list(array(snapshot,"homework"));}
 List<JSONObject> lessons(){List<JSONObject> out=new ArrayList<>();JSONObject weeks=object(snapshot,"weeks");Iterator<String> keys=weeks.keys();while(keys.hasNext())out.addAll(list(array(object(weeks,keys.next()),"lessons")));out.sort(Comparator.comparing(o->o.optString("day")+o.optString("start")));return out;}
 boolean connected(){return !snapshot.optString("identity").isEmpty();}
 void preview(){demo=true;snapshot=new JSONObject();put(snapshot,"identity","demo");put(snapshot,"name","Design preview");JSONArray hw=new JSONArray();String today=Core.today();
  hw.put(obj("{\"id\":\"demo1\",\"title\":\"Practise quadratic equations\",\"course\":\"Mathematics\",\"status\":\"Waiting for student to submit\"}"));put(hw.optJSONObject(0),"dueDay",Core.plus(today,1));
  hw.put(obj("{\"id\":\"demo2\",\"title\":\"Coastal landscapes\",\"course\":\"Geography\",\"status\":\"Waiting for student to submit\"}"));put(hw.optJSONObject(1),"dueDay",Core.plus(today,-2));put(snapshot,"homework",hw);
  JSONObject weeks=new JSONObject();String mon=Core.monday(today);JSONArray lessons=new JSONArray(),days=new JSONArray();String[] names={"English","Mathematics","Science","Geography","Photography"};
  for(int d=0;d<5;d++){String day=Core.plus(mon,d);days.put(day);for(int i=0;i<5;i++){JSONObject l=new JSONObject();put(l,"id","demo"+d+i);put(l,"day",day);put(l,"title",names[i]);put(l,"start",String.format(Locale.UK,"%02d:00",9+i));put(l,"end",String.format(Locale.UK,"%02d:50",9+i));put(l,"room",new String[]{"E2","M4","Lab 1","G5","A3"}[i]);put(l,"teacher","Example teacher");lessons.put(l);}}
  put(weeks,mon,put(put(put(new JSONObject(),"days",days),"lessons",lessons),"refreshed",System.currentTimeMillis()));put(snapshot,"weeks",weeks);
 }
}
