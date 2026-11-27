package app.personal.daybook;

import java.time.*;
import java.time.format.DateTimeFormatter;
import java.time.temporal.TemporalAdjusters;
import java.util.*;
import java.util.regex.*;

final class Core {
 static final ZoneId ZONE=ZoneId.of("Europe/London");
 static String today() { return today(Instant.now()); }
 static String today(Instant now) { return now.atZone(ZONE).toLocalDate().toString(); }
 static boolean validDay(String day) { try{return LocalDate.parse(day).toString().equals(day);}catch(Exception e){return false;} }
 static String monday(String day) { return LocalDate.parse(day).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).toString(); }
 static String plus(String day,int n) { return LocalDate.parse(day).plusDays(n).toString(); }
 static String label(String day,String format) { try{return LocalDate.parse(day).format(DateTimeFormatter.ofPattern(format,Locale.UK));}catch(Exception e){return day;} }
 static long time(String day,String time) { try{return LocalDateTime.parse(day+"T"+time).atZone(ZONE).toInstant().toEpochMilli();}catch(Exception e){return 0;} }
 static boolean submitted(String s) { s=s.toLowerCase(Locale.UK);return !s.contains("waiting for student")&&!s.contains("not submitted")&&(s.contains("submitted")||s.contains("marked")); }
 static String group(String due,boolean submitted,String today,boolean overdue) {
  if(submitted||!validDay(due))return null;
  if(due.compareTo(today)<0)return overdue?"Overdue":null;
  return due.compareTo(plus(today,7))<=0?"Due soon":"Upcoming";
 }
 static boolean visible(String due,String status,boolean showSubmitted,boolean overdue,String today) { return showSubmitted?submitted(status):group(due,submitted(status),today,overdue)!=null; }
 static String subject(String code) {
  String[] keys={"/en","/ma","/sc","/gg","/ph","/3d","/ci","/pe"};String[] names={"English","Mathematics","Science","Geography","Photography","3D Design","Citizenship","PE"};
  for(int i=0;i<keys.length;i++)if(code.toLowerCase(Locale.UK).contains(keys[i]))return names[i];return code;
 }
 static boolean sameCourse(String a,String b) { return normalizeCourse(a).equals(normalizeCourse(b)); }
 static String normalizeCourse(String c) { return subject(c).split(":")[0].replaceAll("[^A-Za-z0-9]","").toLowerCase(Locale.UK); }
 static boolean needsRefresh(long refreshed,long now,boolean hasWeek) { return refreshed<=0||now-refreshed>15*60*1000L||now<refreshed||!hasWeek; }
 static boolean currentSelection(String selected,long generation,String requested,long requestGeneration) { return selected!=null&&selected.equals(requested)&&generation==requestGeneration; }
 static String schoolworkID(String url) { Matcher m=Pattern.compile("schoolwork-id/(\\d+)").matcher(url);return m.find()?m.group(1):""; }
}
