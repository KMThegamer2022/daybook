const assert = require('node:assert/strict');
const fs = require('node:fs');
const { JSDOM } = require(process.env.JSDOM_PATH || 'jsdom');
const script = fs.readFileSync(__dirname + '/../app/src/main/assets/PortalReader.js', 'utf8');
let count = 0, failures = 0;
function read(html, path, kind) {
 const dom = new JSDOM(html, {url: 'https://nova-hreod-academy.uk.arbor.sc/' + path, runScripts:'outside-only'});
 return dom.window.eval(script).read(kind);
}
function test(name, fn) { try { fn(); count++; console.log('PASS:', name); } catch(e) { failures++; console.error('FAIL:',name,e.message); } }
const auth = '<button aria-label="Sign Out">Sign Out</button>';
const row = (title='English: Practice essay',due='25 Nov 2026') => `<div class="mis-property-row"><div data-ref="inputEl" role="textbox"><b>${title}</b> (Due ${due})</div><div class="mis-property-row-description">Waiting for student to submit</div></div>`;
test('read assignment title deadline and state',()=>{
 const r=read(auth+'<main><h1>Assignments that are due</h1>'+row()+'</main>','?/students/home-ui/assignments-due','homework');
 assert.equal(r.kind,'homework'); assert.equal(r.homework[0].dueDay,'2026-11-25'); assert.equal(r.homework[0].title,'Practice essay'); assert.equal(r.homework[0].course,'English');
});
test('changed assignment markup fails closed',()=>assert.equal(read(auth+'<h1>Assignments that are due</h1><p>Unexpected markup</p>','?/students/home-ui/assignments-due','homework').kind,'error'));
test('invalid homework dates fail entire page',()=>assert.equal(read(auth+'<h1>Assignments that are due</h1>'+row('English: Essay','30 Feb 2026'),'?/students/home-ui/assignments-due','homework').kind,'error'));
test('signed-out page detected',()=>assert.equal(read('<input type="password">','?/auth/login','homework').kind,'login'));
test('explicit empty assignments allowed',()=>assert.equal(read(auth+'<h1>Overdue Assignments</h1><p>No assignments to display</p>','?/students/home-ui/assignments-overdue','homework').homework.length,0));
const cal = `<table class="mis-cal mis-cal-day"><thead><tr><td></td><td class="mis-calendar-date" data-date="2026-11-23">23 Monday</td><td class="mis-calendar-date" data-date="2026-11-24">24 Tuesday</td><td class="mis-calendar-date" data-date="2026-11-25">25 Wednesday</td><td class="mis-calendar-date" data-date="2026-11-26">26 Thursday</td><td class="mis-calendar-date" data-date="2026-11-27">27 Friday</td></tr></thead><tbody><tr><td></td><td><div class="mis-cal-event" data-eventid="example"><div class="mis-cal-event-time">09:00-10:00</div><b class="title">11-A/En</b></div></td><td></td><td></td><td></td><td></td></tr></tbody></table>`;
test('calendar maps event to explicit column date',()=>{const r=read(auth+cal,'?/students/my-mis-ui/calendar','calendar'); assert.equal(r.kind,'calendar');assert.equal(r.lessons[0].day,'2026-11-23');assert.equal(r.lessons[0].start,'09:00');assert.equal(r.days.length,5);});
test('missing calendar fails closed',()=>assert.equal(read(auth+'<p>Loading...</p>','?/students/my-mis-ui/calendar','calendar').kind,'error'));
test('partial calendar fails closed',()=>assert.equal(read(auth+cal.replace('10:00','28:00'),'?/students/my-mis-ui/calendar','calendar').kind,'error'));
test('dashboard identifies account and real routes',()=>{
 const r=read(auth+'<a href="/?/students/my-mis-ui/my-account">Example Student</a><a href="/?/students/my-mis-ui/calendar/student-id/123">My Calendar</a><a href="/?/students/home-ui/assignments-due">Due</a>','?/students/home-ui/dashboard','dashboard');assert.equal(r.kind,'dashboard');assert.equal(r.identity,'123');
});
test('wrong host rejected',()=>{const d=new JSDOM(auth+cal,{url:'https://example.org/',runScripts:'outside-only'});assert.equal(d.window.eval(script).read('calendar').kind,'error');});
test('mixed readable and changed homework rows fail closed',()=>assert.equal(read(auth+'<h1>Assignments that are due</h1>'+row()+'<div class="mis-property-row"><div data-ref="inputEl">Another assignment · Deadline tomorrow</div></div>','?/students/home-ui/assignments-due','homework').kind,'error'));
test('unknown calendar event class cannot become empty week',()=>assert.equal(read(auth+cal.replaceAll('mis-cal-event','changed-event'),'?/students/my-mis-ui/calendar','calendar').kind,'error'));
test('bare empty calendar shell is not a confirmed empty week',()=>assert.equal(read(auth+cal.replace(/<div class="mis-cal-event"[\s\S]*?<\/b><\/div>/,''),'?/students/my-mis-ui/calendar','calendar').kind,'error'));
test('week headers must not advance while old event IDs remain',()=>{const d=new JSDOM('',{url:'https://nova-hreod-academy.uk.arbor.sc/',runScripts:'outside-only'});const reader=d.window.eval(script);assert.equal(reader.canAdvance({days:['2026-11-23'],lessons:[{id:'old'}]},{kind:'calendar',days:['2026-11-30'],lessons:[{id:'old'}]}),false);});
test('mobile signed-in dashboard needs no desktop sign-out button',()=>{
 const r=read('<button>Menu</button><a href="/?/students/my-mis-ui/my-account">Example Student</a><a href="/?/students/my-mis-ui/calendar/student-id/123">My Calendar</a>','?/students/home-ui/dashboard','dashboard'); assert.equal(r.kind,'dashboard');assert.equal(r.identity,'123');
});
test('mobile assignment content validates without sign-out chrome',()=>assert.equal(read('<button>Menu</button><main><h1>Assignments that are due</h1>'+row()+'</main>','?/students/home-ui/assignments-due','homework').kind,'homework'));
test('mobile calendar validates explicit dates without sign-out chrome',()=>assert.equal(read('<button>Menu</button>'+cal,'?/students/my-mis-ui/calendar','calendar').kind,'calendar'));
test('unsigned generic shell cannot be a dashboard',()=>assert.equal(read('<button>Menu</button><p>Welcome to Arbor</p>','?/students/home-ui/dashboard','dashboard').kind,'error'));
test('phone day calendar retains its explicit date and location',()=>{
 const day='<table class="mis-cal mis-cal-day"><thead><tr><td></td><td class="mis-calendar-date" data-date="2026-11-24">24 Tuesday</td></tr></thead><tbody><tr><td></td><td><div class="mis-cal-event" data-eventid="example"><div class="mis-cal-event-time">08:20 - 09:00 | Location: ROOM</div><b class="title">Example lesson</b></div></td></tr></tbody></table>';
 const r=read(day,'?/students/my-mis-ui/calendar','calendar');assert.equal(r.kind,'calendar');assert.equal(r.days.length,1);assert.equal(r.lessons[0].room,'ROOM');assert.equal(r.lessons[0].day,'2026-11-24');
});
test('five-day location suffix does not hide lesson time',()=>{const r=read(cal.replace('09:00-10:00','09:00 - 10:00 | Location: ROOM'),'?/students/my-mis-ui/calendar','calendar');assert.equal(r.kind,'calendar');assert.equal(r.lessons[0].room,'ROOM');});
const legacyDay = `<table class="mis-cal mis-cal-day"><tbody><tr><td data-datetime="2026-11-24 08:00:00">08:00</td><td data-datetime="2026-11-24 08:00:00"><div class="mis-cal-event" data-eventid="sample"><div class="mis-cal-event-time">08:20 - 09:00 | Location: ROOM</div><b class="title">Example lesson</b></div></td></tr><tr><td data-datetime="2026-11-24 09:00:00">09:00</td><td data-datetime="2026-11-24 09:00:00"></td></tr><tr><td data-datetime="2026-11-24 10:00:00">10:00</td><td data-datetime="2026-11-24 10:00:00"></td></tr><tr><td data-datetime="2026-11-24 11:00:00">11:00</td><td data-datetime="2026-11-24 11:00:00"></td></tr></tbody></table>`;
test('actual phone grid takes date from hourly data-datetime cells',()=>{const r=read(legacyDay,'?/students/my-mis-ui/calendar','calendar');assert.equal(r.kind,'calendar');assert.equal(r.lessons[0].day,'2026-11-24');assert.equal(r.lessons[0].room,'ROOM');});
test('phone grid cannot combine conflicting hourly dates',()=>assert.equal(read(legacyDay.replace('2026-11-24 11:00:00','2026-11-25 11:00:00'),'?/students/my-mis-ui/calendar','calendar').kind,'error'));
test('unknown phone event class is not an empty day',()=>assert.equal(read(legacyDay.replaceAll('mis-cal-event','changed-event'),'?/students/my-mis-ui/calendar','calendar').kind,'error'));
test('complete explicit empty hourly grid can represent a free day',()=>{const empty=legacyDay.replace(/<div class="mis-cal-event"[\s\S]*?<\/b><\/div>/,'');const r=read(empty,'?/students/my-mis-ui/calendar','calendar');assert.equal(r.kind,'calendar');assert.equal(r.lessons.length,0);});
test('mobile activation sends one touch gesture instead of a desktop click',()=>{
 const d=new JSDOM('<a role="button">Next</a>',{url:'https://nova-hreod-academy.uk.arbor.sc/',runScripts:'outside-only'});
 d.window.Touch=class {constructor(data){Object.assign(this,data)}};
 d.window.TouchEvent=class extends d.window.Event {constructor(type,data){super(type,data);Object.assign(this,{touches:data.touches,changedTouches:data.changedTouches,targetTouches:data.targetTouches})}};
 d.window.ontouchstart=null;
 const e=d.window.document.querySelector('a'); let starts=0,ends=0,clicks=0;
 e.addEventListener('touchstart',()=>starts++);e.addEventListener('touchend',()=>ends++);e.addEventListener('click',()=>clicks++);
 assert.equal(d.window.eval(script).activate(e),'touch');assert.equal(starts,1);assert.equal(ends,1);assert.equal(clicks,0);
});
test('disabled portal controls are never activated',()=>{const d=new JSDOM('<button aria-disabled="true">Next</button>',{url:'https://nova-hreod-academy.uk.arbor.sc/',runScripts:'outside-only'});assert.equal(d.window.eval(script).activate(d.window.document.querySelector('button')),false);});
const field=(label,value)=>`<div class="mis-property-row"><label>${label}</label><div data-ref="inputEl">${value}</div></div>`;
const detailPage='<h1>Assignment: Practice essay</h1>'+field('Title','Practice essay')+field('Due','English, 25 Nov 2026')+field('Course','English')+field('Status','Waiting for student to submit')+field('Instructions','<p>Read the chapter.</p><a href="https://example.com/work">Open task</a><a href="javascript:alert(1)">Unsafe</a>')+'<button>Mark as submitted</button>';
test('native assignment details preserve instructions and safe links',()=>{const r=read(detailPage,'?/students/schoolwork-ui/overview/schoolwork-id/123','assignment');assert.equal(r.kind,'assignment');assert.equal(r.assignment.dueDay,'2026-11-25');assert.equal(r.assignment.canSubmit,true);assert.ok(r.assignment.instructions.includes('Read the chapter.'));assert.equal(r.assignment.links.length,1);});
test('disabled completion control cannot be offered natively',()=>{const r=read(detailPage.replace('<button>','<button disabled>'),'?/students/schoolwork-ui/overview/schoolwork-id/123','assignment');assert.equal(r.assignment.canSubmit,false);});
test('assignment detail without due or status fails closed',()=>assert.equal(read('<h1>Assignment: Example</h1>'+field('Title','Example'),'?/students/schoolwork-ui/overview/schoolwork-id/123','assignment').kind,'error'));
test('submission refuses a different assignment without clicking',()=>{const d=new JSDOM(detailPage,{url:'https://nova-hreod-academy.uk.arbor.sc/?/students/schoolwork-ui/overview/schoolwork-id/123',runScripts:'outside-only'});const reader=d.window.eval(script);const expected=reader.read('assignment').assignment;expected.title='Different assignment';let clicks=0;d.window.document.querySelector('button').addEventListener('click',()=>clicks++);assert.equal(reader.markSubmitted(expected).ok,false);assert.equal(clicks,0);});
test('submission activates one exact plain button and readback sees status',()=>{const d=new JSDOM(detailPage,{url:'https://nova-hreod-academy.uk.arbor.sc/?/students/schoolwork-ui/overview/schoolwork-id/123',runScripts:'outside-only'});const reader=d.window.eval(script);const expected=reader.read('assignment').assignment;let clicks=0;d.window.document.querySelector('button').addEventListener('click',()=>{clicks++;Array.from(d.window.document.querySelectorAll('.mis-property-row')).find(e=>e.querySelector('label').textContent==='Status').querySelector('[data-ref="inputEl"]').textContent='Submitted';});assert.equal(reader.markSubmitted(expected).ok,true);assert.equal(clicks,1);assert.equal(reader.read('assignment').assignment.status,'Submitted');});
test('ambiguous duplicates remain visible with unique IDs and submission blocked',()=>{const r=read('<h1>Assignments that are due</h1>'+row()+row(),'?/students/home-ui/assignments-due','homework');assert.equal(r.kind,'homework');assert.equal(r.homework.length,2);assert.notEqual(r.homework[0].id,r.homework[1].id);assert.ok(r.homework.every(x=>x.ambiguous===true));});
const tooltip = (staff='Ms Example', date='Wed, 25 Nov 2026, 09:00 - 10:00', title='English: Year 11: 11-A/En') => `<div class="mis-tooltip"><div class="header"><div class="title">${title}</div></div><div class="content"><ul class="aligned-list"><li><b>Date</b>:<span>${date}</span></li><li><b>Location</b>:<span>School: A1</span></li><li><b>Staff</b>:<span>${staff}</span></li></ul></div></div>`;
const teacherLesson={id:'123',day:'2026-11-25',start:'09:00',end:'10:00',title:'11-A/En'};
function staff(html, lesson=teacherLesson) { const dom=new JSDOM('',{url:'https://nova-hreod-academy.uk.arbor.sc/',runScripts:'outside-only'});return dom.window.eval(script).lessonStaff(html,lesson); }
test('lesson-specific Staff read from Arbor tooltip',()=>assert.equal(staff(tooltip()),'Ms Example'));
test('multiple teachers retained as supplied by Arbor',()=>assert.equal(staff(tooltip('Ms Example, Mr Sample')),'Ms Example, Mr Sample'));
test('wrong lesson date cannot supply a teacher',()=>assert.equal(staff(tooltip('Ms Example','Thu, 26 Nov 2026, 09:00 - 10:00')),null));
test('wrong lesson time cannot supply a teacher',()=>assert.equal(staff(tooltip('Ms Example','Wed, 25 Nov 2026, 10:00 - 11:00')),null));
test('wrong lesson title cannot supply a teacher',()=>assert.equal(staff(tooltip('Ms Example',undefined,'Science: Year 11: 11-A/Sc')),null));
test('missing Staff stays unknown',()=>assert.equal(staff(tooltip('').replace('<b>Staff</b>','<b>Teacher details unavailable</b>')),null));
test('login response cannot become a teacher',()=>assert.equal(staff('<input type="password">'),null));
async function asyncTest(name,fn) { try { await fn();count++;console.log('PASS:',name); } catch(e) { failures++;console.error('FAIL:',name,e.message); } }
(async()=>{
 function calendarDOM(path='/students/calendar-entry/tooltip/id/123') {
   const dom=new JSDOM(cal.replace('data-eventid="example"',`data-eventid="123" ajax-link="${path}"`),{url:'https://nova-hreod-academy.uk.arbor.sc/',runScripts:'outside-only'});
   return dom;
 }
 await asyncTest('calendar teacher enrichment follows the observed same-origin lesson link',async()=>{
   const dom=calendarDOM(); let calls=0;
   dom.window.fetch=async(url,options)=>{calls++;assert.equal(url,'https://nova-hreod-academy.uk.arbor.sc/students/calendar-entry/tooltip/id/123');assert.equal(options.credentials,'same-origin');return {ok:true,url,text:async()=>tooltip('Ms Example','Mon, 23 Nov 2026, 09:00 - 10:00')};};
   const result=await dom.window.eval(script).calendarWithTeachers();assert.equal(calls,1);assert.equal(result.lessons[0].teacher,'Ms Example');
 });
 await asyncTest('untrusted tooltip URLs are never requested',async()=>{
   for(const path of ['https://example.org/students/calendar-entry/tooltip/id/123','/students/calendar-entry/tooltip/id/999','/other-page']) {
     const dom=calendarDOM(path);dom.window.fetch=()=>{throw new Error('must not request');};let calls=0;dom.window.fetch=()=>{calls++;};
     const result=await dom.window.eval(script).calendarWithTeachers();assert.equal(calls,0);assert.equal(result.lessons[0].teacher,null);
   }
 });
 await asyncTest('teacher request failure preserves the lesson timetable',async()=>{
   const dom=calendarDOM();dom.window.fetch=async()=>{throw new Error('offline');};const result=await dom.window.eval(script).calendarWithTeachers();assert.equal(result.kind,'calendar');assert.equal(result.lessons.length,1);assert.equal(result.lessons[0].teacher,null);
 });
 console.log(`${count} portal reader checks passed; ${failures} failed`);if(failures) process.exitCode=1;
})();
