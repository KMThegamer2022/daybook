package app.personal.daybook;

import android.Manifest;
import android.app.*;
import android.app.job.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.os.Build;
import org.json.*;
import java.util.*;

final class Reminders {
 static final String CHANNEL="daybook_school";
 static void channels(Context c){c.getSystemService(NotificationManager.class).createNotificationChannel(new NotificationChannel(CHANNEL,"School reminders",NotificationManager.IMPORTANCE_DEFAULT));}
 static boolean allowed(Context c){return (Build.VERSION.SDK_INT<33||c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)==PackageManager.PERMISSION_GRANTED)&&c.getSystemService(NotificationManager.class).areNotificationsEnabled();}
 static void notify(Context c,String key,String title,String body){if(!allowed(c))return;channels(c);PendingIntent open=PendingIntent.getActivity(c,0,new Intent(c,MainActivity.class),PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);c.getSystemService(NotificationManager.class).notify(key,1,new Notification.Builder(c,CHANNEL).setSmallIcon(app.personal.daybook.R.drawable.ic_daybook).setContentTitle(title).setContentText(body).setStyle(new Notification.BigTextStyle().bigText(body)).setContentIntent(open).setAutoCancel(true).build());}
 static void job(Context c,boolean enabled){JobScheduler scheduler=c.getSystemService(JobScheduler.class);if(!enabled){scheduler.cancel(707);return;}scheduler.schedule(new JobInfo.Builder(707,new ComponentName(c,BackgroundSync.class)).setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPeriodic(30*60*1000L).setPersisted(true).build());}
 static PendingIntent alarm(Context c,String key,String title,String body){Intent i=new Intent(c,Receiver.class).setAction("app.personal.daybook.REMINDER").setData(android.net.Uri.parse("daybook://reminder/"+android.net.Uri.encode(key))).putExtra("title",title).putExtra("body",body);return PendingIntent.getBroadcast(c,0,i,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);}
 static void cancel(Data d){AlarmManager a=d.context.getSystemService(AlarmManager.class);for(String key:d.prefs.getStringSet("alarms",new HashSet<>()))a.cancel(alarm(d.context,key,"",""));d.prefs.edit().remove("alarms").apply();}
 static void reconcile(Data d,Set<String> previous){if(d.demo)return;cancel(d);Context c=d.context;boolean detention=d.prefs.getBoolean("detentionAlerts",false),homework=d.prefs.getBoolean("homeworkReminders",false);job(c,detention);if(!allowed(c))return;Set<String> alarms=new HashSet<>(),announced=new HashSet<>(d.prefs.getStringSet("announced",new HashSet<>()));long now=System.currentTimeMillis();AlarmManager manager=c.getSystemService(AlarmManager.class);
  if(homework)for(JSONObject h:d.homework()){if(Core.submitted(h.optString("status")))continue;String day=h.optString("dueDay");if(!Core.validDay(day))continue;long at=Core.time(Core.plus(day,-1),"18:00");if(at>now){String key="homework-"+h.optString("id");alarms.add(key);manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at,alarm(c,key,"Homework due tomorrow",h.optString("course")+" · "+h.optString("title")));}}
  if(detention)for(JSONObject l:d.lessons()){if(!l.optString("title").toLowerCase(Locale.UK).contains("detention"))continue;String id=l.optString("id");long start=Core.time(l.optString("day"),l.optString("start"));if(Core.time(l.optString("day"),l.optString("end"))<=now)continue;if(previous!=null&&!previous.contains(id)&&!announced.contains(id)){notify(c,"new-"+id,"New detention in Arbor",l.optString("title")+" · "+Core.label(l.optString("day"),"EEE d MMM")+" "+l.optString("start"));announced.add(id);}if(start-30*60000>now){String key="detention-"+id;alarms.add(key);manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,start-30*60000,alarm(c,key,"Detention in 30 minutes",l.optString("title")+" · "+l.optString("room","Check Arbor")));}}
  d.prefs.edit().putStringSet("alarms",alarms).putStringSet("announced",announced).apply();
 }
 public static class Receiver extends BroadcastReceiver {public void onReceive(Context c,Intent i){Data d=new Data(c);String key=i.getDataString();boolean isHomework=key!=null&&key.contains("homework-");if(d.connected()&&d.prefs.getBoolean(isHomework?"homeworkReminders":"detentionAlerts",false))Reminders.notify(c,key,i.getStringExtra("title"),i.getStringExtra("body"));}}
 public static class Boot extends BroadcastReceiver {public void onReceive(Context c,Intent i){Data d=new Data(c);if(d.connected())reconcile(d,null);}}
}
