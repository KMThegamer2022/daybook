/* DOM reader and navigation gestures. No credentials, framework state or network interception. */
(() => {
  const host = 'nova-hreod-academy.uk.arbor.sc';
  const clean = s => String(s || '').replace(/\s+/g, ' ').trim();
  const text = e => clean(e?.textContent);
  const err = message => ({kind:'error', error:message});
  function validDay(day) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(day)) return false;
    const d = new Date(day+'T12:00:00Z');
    return !isNaN(d) && d.toISOString().slice(0,10) === day;
  }
  function dueDate(s) {
    const m = clean(s).match(/(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})/);
    if (!m) return null;
    const months=['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];
    const month=months.indexOf(m[2].slice(0,3).toLowerCase())+1;
    const day=`${m[3]}-${String(month).padStart(2,'0')}-${m[1].padStart(2,'0')}`;
    return month && validDay(day) ? day : null;
  }
  function read(kind) {
    if (location.hostname !== host) {
      return location.hostname === 'login.arbor.sc' ? {kind:'login'} : err('Unexpected portal host.');
    }
    if (document.querySelector('input[type="password"]')) return {kind:'login'};
    // Mobile Arbor keeps sign-out inside its collapsed menu. Validate each
    // requested page by its account links, assignment fields or dated calendar.
    if (kind==='dashboard') {
      const links=Array.from(document.querySelectorAll('a[href]'));
      const calendar=links.find(a=> /students\/my-mis-ui\/calendar\/student-id\/\d+/.test(a.getAttribute('href')));
      const account=links.find(a=> /students\/my-mis-ui\/my-account/.test(a.getAttribute('href')) && text(a));
      if (!calendar || !account) return err('Account and calendar links are not ready.');
      const identity=calendar.getAttribute('href').match(/student-id\/(\d+)/)[1];
      const courses={};
      for (const r of document.querySelectorAll('.mis-property-row [data-ref="inputEl"]')) {
        const s=text(r); if (s.includes('(Due ') || !s.includes(':')) continue;
        const code=s.split(':').pop().trim(); if (code) courses[code]=s.split(':')[0].trim();
      }
      const routes={calendar:calendar.getAttribute('href')};
      for(const a of links) {
        const href=a.getAttribute('href');
        if (/assignments-(due|overdue|submitted)/.test(href)) routes[href.includes('overdue')?'overdue':href.includes('submitted')?'submitted':'due']=href;
      }
      return {kind:'dashboard',identity,name:text(account),courses,routes};
    }
    if (kind==='assignment') {
      if(!/\/students\/schoolwork-ui\/overview\/schoolwork-id\/\d+/.test(location.search)) return err('This is not an assignment detail page.');
      if(!/^Assignment\s*:/i.test(text(document.querySelector('h1')))) return err('The assignment has not loaded.');
      const fields={}; const elements={};
      for(const row of document.querySelectorAll('.mis-property-row')) {
        const label=text(row.querySelector('label')).toLowerCase();
        if(label){elements[label]=row.querySelector('[data-ref="inputEl"]');fields[label]=text(elements[label]);}
      }
      const day=dueDate(fields.due);
      if(!fields.title || !fields.status || !fields.course || !day) return err('Assignment identity, status or deadline is incomplete.');
      const links=[]; const seen=new Set();
      for(const a of elements.instructions?.querySelectorAll('a[href]') || []) {
        try { const url=new URL(a.getAttribute('href'),location.href);
          if(!['http:','https:'].includes(url.protocol) || seen.has(url.href)) continue;
          seen.add(url.href);links.push({title:text(a)||url.hostname,url:url.href});
        } catch(_) {}
      }
      const button=Array.from(document.querySelectorAll('button,[role="button"],a.x-btn')).find(e=>text(e).toLowerCase()==='mark as submitted');
      const canSubmit=!!button && !button.disabled && button.getAttribute('aria-disabled')!=='true' && !button.classList.contains('x-item-disabled');
      return {kind:'assignment',assignment:{title:fields.title,course:fields.course,dueDay:day,status:fields.status,instructions:(elements.instructions?.innerText || elements.instructions?.textContent || '').trim(),links,canSubmit,url:location.href}};
    }
    if (kind==='routes') {
      const routes={};
      for (const a of document.querySelectorAll('a[href]')) {
        const href=a.getAttribute('href');
        if (/assignments-(due|overdue|submitted)/.test(href)) routes[href.includes('overdue')?'overdue':href.includes('submitted')?'submitted':'due']=href;
      }
      return routes.due && routes.overdue && routes.submitted ? {kind:'routes',routes} : err('Assignment links are not ready.');
    }
    if (kind==='homework') {
      const heading = text(document.querySelector('h1'));
      if (!/assignments/i.test(heading)) return err('The assignments page has not loaded.');
      const main = document.querySelector('[aria-label="Main content"]') || document.querySelector('main') || document.body;
      const rows=Array.from(main.querySelectorAll('.mis-property-row'));
      const homework=[];
      for (const row of rows) {
        const value=row.querySelector('[data-ref="inputEl"]'); const s=text(value);
        if (!s || !/\(Due\s/i.test(s)) return err('An assignment row has an unrecognised deadline format.');
        const match=s.match(/^(.*?)\s*\(Due\s+(.*?)\)\s*$/i);
        const day=match && dueDate(match[2]);
        if (!day) return err('An assignment deadline could not be read.');
        const full=clean(match[1]); const split=full.indexOf(':');
        const course=split>0?full.slice(0,split).trim():'Schoolwork';
        const title=split>0?full.slice(split+1).trim():full;
        const status=text(row.querySelector('.mis-property-row-description')) || 'Status unavailable';
        const baseID=full+'|'+day;
        const duplicates=homework.filter(item=>item.id===baseID || item.id.startsWith(baseID+'|duplicate-'));
        duplicates.forEach(item=>item.ambiguous=true);
        homework.push({id:duplicates.length ? baseID+'|duplicate-'+(duplicates.length+1) : baseID,title,course,dueDay:day,status,sourcePath:location.pathname+location.search,ambiguous:duplicates.length>0});
      }
      if (!homework.length && !/no (?:overdue |submitted |due )?assignments(?:\s|[.!])|no records|nothing to display/i.test(text(main))) return err('No readable assignments or confirmed empty state found.');
      return {kind:'homework',homework};
    }
    if (kind==='calendar') {
      const table=document.querySelector('table.mis-cal-day');
      if (!table) return err('The five-day calendar has not loaded.');
      const headers=Array.from(table.querySelectorAll('thead td.mis-calendar-date[data-date]'));
      let days=headers.map(e=>e.getAttribute('data-date'));
      let hourlyGrid=false;
      const stamps=Array.from(table.querySelectorAll('td[data-datetime]')).map(e=>e.getAttribute('data-datetime'));
      if(!headers.length && stamps.length) {
        if(stamps.some(s=>!/^\d{4}-\d{2}-\d{2} ([01]\d|2[0-3]):[0-5]\d:[0-5]\d$/.test(s))) return err('An hourly calendar date is invalid.');
        days=Array.from(new Set(stamps.map(s=>s.slice(0,10))));
        if(days.length!==1) return err('Hourly calendar cells disagree about their date.');
        hourlyGrid=true;
      }
      if(![1,5].includes(days.length) || days.some(d=>!validDay(d)) || new Set(days).size!==days.length) return err('Calendar dates are incomplete.');
      for(let i=1;i<days.length;i++) if(new Date(days[i]+'T12:00:00Z')-new Date(days[i-1]+'T12:00:00Z')!==86400000) return err('Calendar days are not consecutive.');
      const cells=Array.from(table.querySelector('tbody tr')?.children || []);
      if(cells.length!==days.length+1) return err('Calendar columns changed.');
      const groups=hourlyGrid ? [table.querySelector('tbody')] : cells.slice(1);
      const lessons=[];
      for(let i=0;i<days.length;i++) {
        const remaining=groups[i].cloneNode(true);
        remaining.querySelectorAll('.mis-cal-event').forEach(e=>e.remove());
        let leftover=text(remaining);
        if(hourlyGrid) leftover=leftover.replace(/(?:[01]\d|2[0-3]):[0-5]\d/g,'').trim();
        if(leftover) return err('Unrecognised calendar content; saved events have been kept.');
        for(const event of groups[i].querySelectorAll('.mis-cal-event')) {
          const time=text(event.querySelector('.mis-cal-event-time')).match(/^(\d{2}:\d{2})\s*[-–]\s*(\d{2}:\d{2})(?:\s*\|\s*Location:\s*(.+))?$/i);
          const title=text(event.querySelector('.title'));
          const validTime=t=>/^([01]\d|2[0-3]):[0-5]\d$/.test(t);
          if(!time || !title || !validTime(time[1]) || !validTime(time[2]) || time[2]<=time[1]) return err('A lesson time or title could not be read.');
          lessons.push({id:event.getAttribute('data-eventid') || days[i]+time[1]+title,title,day:days[i],start:time[1],end:time[2],room:time[3] ? clean(time[3]) : null,teacher:null});
        }
      }
      const completeEmptyHourlyGrid=hourlyGrid && stamps.length>=8 && table.querySelectorAll('tbody tr').length>=4;
      if(!lessons.length && !completeEmptyHourlyGrid && !/no (?:events|lessons|calendar entries)/i.test(text(table.parentElement))) return err('Arbor has not confirmed an empty calendar.');
      return {kind:'calendar',days,lessons};
    }
    return err('Unknown reader request.');
  }
  function lessonStaff(html, lesson) {
    const doc=new DOMParser().parseFromString(html,'text/html');
    const tooltip=doc.querySelector('.mis-tooltip');
    if(!tooltip || doc.querySelector('input[type="password"]')) return null;
    const field=label=>{
      const rows=Array.from(tooltip.querySelectorAll('li')).filter(e=>text(e.querySelector('b'))===label);
      return rows.length===1 ? text(rows[0].querySelector('span')) : '';
    };
    const date=field('Date'), times=date.match(/(\d{2}:\d{2})\s*[-–]\s*(\d{2}:\d{2})$/);
    const title=text(tooltip.querySelector('.header .title'));
    if(dueDate(date)!==lesson.day || !times || times[1]!==lesson.start || times[2]!==lesson.end ||
       !(title===lesson.title || title.endsWith(': '+lesson.title))) return null;
    return field('Staff') || null;
  }
  async function calendarWithTeachers() {
    const result=read('calendar');
    if(result.kind!=='calendar') return result;
    // Only follow the lesson's own observed tooltip link. Never infer teachers
    // from a subject: cover staff and shared teaching can vary by session.
    const jobs=result.lessons.map(lesson=>{
      const event=Array.from(document.querySelectorAll('.mis-cal-event')).find(e=>e.getAttribute('data-eventid')===lesson.id);
      const path=event?.getAttribute('ajax-link');
      if(!path || !/^\d+$/.test(lesson.id)) return null;
      let url;
      try { url=new URL(path,location.href); } catch (_) { return null; }
      if(url.origin!==location.origin || url.pathname!=='/students/calendar-entry/tooltip/id/'+lesson.id || url.search || url.hash) return null;
      return {lesson,url};
    }).filter(Boolean);
    let cursor=0;
    await Promise.all(Array.from({length:Math.min(4,jobs.length)},async()=>{
      while(cursor<jobs.length) {
        const {lesson,url}=jobs[cursor++];
        const controller=new AbortController(), timer=setTimeout(()=>controller.abort(),3500);
        try {
          const response=await fetch(url.href,{credentials:'same-origin',signal:controller.signal,redirect:'error'});
          if(response.ok && response.url===url.href) lesson.teacher=lessonStaff(await response.text(),lesson);
        } catch (_) { /* Missing teacher details must not discard the timetable. */ }
        finally { clearTimeout(timer); }
      }
    }));
    return result;
  }
  function canAdvance(previous, next) {
    if(next.kind!=='calendar' || !next.days?.length || next.days[0]===previous.days?.[0]) return false;
    const oldIDs=new Set((previous.lessons||[]).map(e=>e.id));
    return !(next.lessons||[]).some(e=>oldIDs.has(e.id));
  }
  function activate(element) {
    if(!element || element.disabled || element.getAttribute('aria-disabled')==='true' || element.classList.contains('x-item-disabled')) return false;
    const rect=element.getBoundingClientRect();
    const x=rect.left+rect.width/2, y=rect.top+rect.height/2;
    if('ontouchstart' in window && typeof window.Touch==='function' && typeof window.TouchEvent==='function') {
      const touch=new Touch({identifier:1,target:element,clientX:x,clientY:y,pageX:x+window.scrollX,pageY:y+window.scrollY,screenX:x,screenY:y});
      element.dispatchEvent(new TouchEvent('touchstart',{bubbles:true,cancelable:true,touches:[touch],targetTouches:[touch],changedTouches:[touch]}));
      element.dispatchEvent(new TouchEvent('touchend',{bubbles:true,cancelable:true,touches:[],targetTouches:[],changedTouches:[touch]}));
      return 'touch';
    }
    if(typeof window.PointerEvent==='function') {
      element.dispatchEvent(new PointerEvent('pointerdown',{bubbles:true,cancelable:true,pointerId:1,pointerType:'mouse',isPrimary:true,button:0,buttons:1,clientX:x,clientY:y}));
      element.dispatchEvent(new PointerEvent('pointerup',{bubbles:true,cancelable:true,pointerId:1,pointerType:'mouse',isPrimary:true,button:0,buttons:0,clientX:x,clientY:y}));
      return 'pointer';
    }
    element.click(); return 'click';
  }
  function markSubmitted(expected) {
    const response=read('assignment');
    if(response.kind!=='assignment') return {ok:false,error:response.error||'Assignment not available.'};
    const current=response.assignment;
    if(current.url!==expected.url || current.title!==expected.title || current.dueDay!==expected.dueDay || current.status!==expected.status) return {ok:false,error:'The assignment changed. Refresh before submitting.'};
    if(!current.canSubmit) return {ok:false,error:'Arbor does not offer this submission action.'};
    const button=Array.from(document.querySelectorAll('button,[role="button"],a.x-btn')).find(e=>text(e).toLowerCase()==='mark as submitted');
    if(!button) return {ok:false,error:'Submission control unavailable.'};
    if(button.tagName==='BUTTON' && !button.classList.contains('x-btn')) button.click();
    else if(!activate(button)) return {ok:false,error:'Submission control is disabled.'};
    return {ok:true};
  }
  return {read,canAdvance,activate,markSubmitted,lessonStaff,calendarWithTeachers};
})()
