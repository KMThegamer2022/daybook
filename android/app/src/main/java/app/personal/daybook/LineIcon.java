package app.personal.daybook;
import android.content.Context;
import android.graphics.*;
import android.view.View;

final class LineIcon extends View {
 final int kind,color;
 LineIcon(Context c,int kind,int color){super(c);this.kind=kind;this.color=color;setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);}
 @Override protected void onDraw(Canvas canvas){super.onDraw(canvas);canvas.save();canvas.translate((getWidth()-24*getResources().getDisplayMetrics().density)/2f,0);canvas.scale(getResources().getDisplayMetrics().density,getResources().getDisplayMetrics().density);Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);p.setColor(color);p.setStrokeWidth(1.7f);p.setStyle(Paint.Style.STROKE);p.setStrokeCap(Paint.Cap.ROUND);p.setStrokeJoin(Paint.Join.ROUND);
  if(kind==0){canvas.drawCircle(12,12,4,p);for(int i=0;i<8;i++){double a=i*Math.PI/4;canvas.drawLine(12+(float)Math.cos(a)*8,12+(float)Math.sin(a)*8,12+(float)Math.cos(a)*10,12+(float)Math.sin(a)*10,p);}}
  else if(kind==1){canvas.drawRoundRect(3,4,21,21,3,3,p);canvas.drawLine(3,9,21,9,p);canvas.drawLine(8,2,8,6,p);canvas.drawLine(16,2,16,6,p);for(int x=7;x<=17;x+=5)for(int y=13;y<=17;y+=4)canvas.drawCircle(x,y,.5f,p);}
  else if(kind==2){canvas.drawCircle(6,6,3,p);canvas.drawLine(4.5f,6,5.5f,7,p);canvas.drawLine(5.5f,7,8,4,p);canvas.drawLine(12,5,21,5,p);canvas.drawLine(12,8,18,8,p);canvas.drawCircle(6,17,3,p);canvas.drawLine(12,16,21,16,p);canvas.drawLine(12,19,18,19,p);}
  else {for(int i=0;i<3;i++){int y=5+i*7,x=i==1?15:8;canvas.drawLine(2,y,x-3,y,p);canvas.drawLine(x+3,y,22,y,p);canvas.drawCircle(x,y,3,p);}}
  canvas.restore();
 }
}
