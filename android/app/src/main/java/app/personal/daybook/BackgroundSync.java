package app.personal.daybook;
import android.app.job.*;
import android.os.*;

public class BackgroundSync extends JobService {
 static BackgroundSync active;
 static void cancelActive(){if(active!=null)active.finish();}
 Portal portal;Sync sync;JobParameters params;final Handler handler=new Handler(Looper.getMainLooper());
 @Override public boolean onStartJob(JobParameters p){active=this;params=p;Data data=new Data(this);if(!data.connected()||!data.prefs.getBoolean("detentionAlerts",false))return false;try{portal=new Portal(this);sync=new Sync(data,portal);sync.changed=()->{if(sync!=null&&!sync.busy)finish();};sync.refresh(null,true);handler.postDelayed(this::finish,120000);return true;}catch(Exception e){finish();return false;}}
 void finish(){if(active==this)active=null;handler.removeCallbacksAndMessages(null);if(sync!=null){sync.changed=()->{};sync.close();sync=null;}if(portal!=null){portal.destroy();portal=null;}if(params!=null){JobParameters p=params;params=null;jobFinished(p,false);}}
 @Override public boolean onStopJob(JobParameters p){params=null;finish();return true;}
}
