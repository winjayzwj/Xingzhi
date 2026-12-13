import assert from 'node:assert/strict';
import test from 'node:test';
import '../public/xingzhi-domain.js';

let counter = 0;
async function load(window) {
  globalThis.window = window;
  return import('../src/store.js?store-test=' + ++counter);
}

function browserWindow() {
  const values = new Map();
  return {localStorage: {
    getItem: key => values.get(key) ?? null,
    setItem: (key,value) => values.set(key,value),
  }};
}

function daysAgo(count) {
  const now = new Date();
  return new Date(now.getFullYear(), now.getMonth(), now.getDate() - count);
}

test('first visit seeds once, normal edits persist, and clearing all habits stays empty after reload', async () => {
  const host = browserWindow();
  let store = await load(host);
  await store.start();
  let state = store.getSnapshot();
  assert.deepEqual(state.habits.map(h => h.name), ['阅读 20 分钟','步行 6,000 步','喝水 8 杯','写一页日记','外卖','刷短视频']);
  const reading = state.habits[0];
  const before = state.events.length;
  assert.deepEqual(await Promise.all([store.act('record',{id:reading.id}), store.act('record',{id:reading.id})]), [true,false]);
  assert.equal(await store.act('record',{id:reading.id}),false);
  await assert.rejects(store.act('saveHabit',{habit:reading}), /已完成/);
  state = store.getSnapshot();
  assert.equal(state.events.length,before+1);
  assert.equal(store.countFor(state,reading),1);
  assert.equal(await store.act('undo',{id:reading.id}),true);
  assert.equal(store.getSnapshot().events.length,before);
  await store.act('setTheme',{themeMode:'dark'});
  await store.act('selectTab',{tab:'stats'});
  store = await load(host);
  state = await store.start();
  assert.equal(state.preferences.themeMode,'dark');
  assert.equal(state.preferences.selectedTab,'stats');
  for (const habit of state.habits) await store.act('deleteHabit',{id:habit.id});
  store = await load(host);
  assert.equal((await store.start()).habits.length,0);
  assert.deepEqual(store.getSnapshot().events,[]);
});

test('Dart calendar, stats and backup validation also govern the browser app', async () => {
  const store = await load(browserWindow());
  let state = await store.start();
  const today = store.dateKey();
  assert.equal(store.cycleKey('weekly','2021-01-01'),'2020-W53');
  assert.throws(() => store.dateKey('2025-02-29'), /日期无效/);
  assert.equal(store.getTemplates().length,8);
  const stats = store.getStats(state,daysAgo(6),today);
  assert.equal(stats.trend.length,7);
  assert.equal(stats.trend.reduce((a,b)=>a+b,0), stats.totalRecords);
  assert.equal(stats.summaries.length,state.habits.length);
  assert.ok(stats.summaries[0].habit);
  assert.equal(store.getWeeklyReview(state).eligibleHabitCount,4);
  const newId = await store.act('saveHabit',{habit:{name:'整理桌面',type:'goal',period:'daily',target:2},reminders:[{minuteOfDay:500}]});
  await assert.rejects(store.act('record',{id:newId,date:store.dateKey(daysAgo(1))}),/创建日期|计划日/);
  await assert.rejects(store.act('record',{id:newId,date:store.dateKey(daysAgo(-1))}),/未来/);
  await store.act('record',{id:newId, note:'  首次  '});
  const event = store.getSnapshot().events.at(-1);
  assert.equal(event.note,'首次');
  await store.act('editNote',{id:event.id,note:'完成一半'});
  await store.act('archive',{id:newId,archived:true});
  await assert.rejects(store.act('record',{id:newId}), /恢复/);
  await store.act('archive',{id:newId,archived:false});
  state = store.getSnapshot();
  const backup = {format:'xingzhi', version:1, exportedAt:Date.now(), habits:state.habits,
    events:state.events, reminders:state.reminders, preferences:state.preferences};
  const before = state.habits.length;
  await assert.rejects(store.act('importBackup',{backup:{...backup, version:2}}),/备份/);
  assert.equal(store.getSnapshot().habits.length,before);
  await store.act('importBackup',{backup});
  state = store.getSnapshot();
  assert.equal(state.habits.length,before*2);
  assert.equal(new Set(state.habits.map(h=>h.id)).size,state.habits.length);
  const restored = state.habits.at(-1);
  assert.notEqual(restored.id,newId);
  assert.ok(state.events.find(e=>e.habitId===restored.id && e.note==='完成一半'));
  assert.ok(state.reminders.find(r=>r.habitId===restored.id && r.minuteOfDay===500));
  await store.act('deleteEvent',{id:event.id});
  assert.ok(!store.getSnapshot().events.some(e=>e.id===event.id));
});

test('native storage never seeds or reads localStorage and device errors reach callers', async () => {
  const host = {};
  Object.defineProperty(host,'localStorage',{get:() => { throw new Error('browser data should not be touched'); }});
  const actions = [];
  const initial = {habits:[], events:[], reminders:[], preferences:{themeMode:'system',selectedTab:'home'}, capability:'available'};
  host.XingzhiNative = {postMessage(text) {
    const {id, action} = JSON.parse(text);
    actions.push(action);
    if (action === 'ready') host.xingzhiReply(id,{ok:true,value:initial});
    if (action === 'record') host.xingzhiReply(id,{ok:false,error:'设备未写入'});
  }};
  const store = await load(host);
  await store.start();
  assert.equal(store.getSnapshot().platform,'native');
  assert.deepEqual(store.getSnapshot().habits,[]);
  host.xingzhiUpdate({...initial,capability:'degraded'});
  assert.equal(store.getSnapshot().capability,'degraded');
  await assert.rejects(store.act('record',{id:1}),/设备未写入/);
  assert.deepEqual(actions,['ready','record']);
});

test('restoring an archived backup keeps missed days out of stats and disables backfilling those dates', async () => {
  const host = browserWindow();
  let store = await load(host);
  const state = await store.start();
  const createdAt = daysAgo(8).getTime();
  const archivedAt = daysAgo(3).getTime();
  const habit = {...state.habits[0], id:1, createdAt, updatedAt:archivedAt, archivedAt,
    pausedPeriods:[{start:store.dateKey(archivedAt),end:null}]};
  const backup = {format:'xingzhi',version:1,exportedAt:Date.now(),habits:[habit],events:[],reminders:[],preferences:state.preferences};
  await store.act('importBackup',{backup});
  const id = store.getSnapshot().habits.at(-1).id;
  await store.act('archive',{id,archived:false});
  store = await load(host);
  const saved = await store.start();
  const restored = saved.habits.find(h=>h.id===id);
  assert.deepEqual(restored.pausedPeriods,[{start:store.dateKey(archivedAt),end:store.dateKey()}]);
  assert.equal(store.isScheduled(restored,daysAgo(2)),false);
  assert.equal(store.isScheduled(restored,new Date()),true);
  await assert.rejects(store.act('record',{id,date:store.dateKey(daysAgo(2))}),/归档期间/);
  const summary = store.getStats(saved,daysAgo(7),daysAgo(0)).summaries.find(s=>s.habit.id===id);
  assert.equal(summary.endedCycleCount,4);
});

test('bound focus accumulates across reloads, duplicate completion never records twice', async t => {
  t.mock.timers.enable({apis:['Date'],now:new Date(2026,10,2,11).getTime()});
  const host=browserWindow();
  let store=await load(host);
  await store.start();
  await store.act('selectTab',{tab:'focus'});
  const habitId=await store.act('saveHabit',{habit:{name:'跟读',type:'goal',period:'daily',target:4},reminders:[]});
  const plan=payload=>store.act('planner',payload);
  for (let i=1;i<=8;i++) {
    const id='round-'+i;
    await plan({op:'start',mode:'quick',seconds:300,habitId,goalMinutes:20,id});
    t.mock.timers.tick(300000);
    store=await load(host);
    await store.start();
    for(let j=0;j<i;j++) await plan({op:'settle',id});
    const state=store.getSnapshot();
    assert.equal(state.planner.sessions.length,i);
    assert.equal(state.events.filter(e=>e.habitId===habitId).length,Math.floor(i/4));
  }
  await store.act('deleteHabit',{id:habitId});
  assert.ok(store.getSnapshot().planner.sessions.every(s=>s.habitId==null));
});

test('date pin is unique, independent of insertion order and calendar day', async () => {
  const store=await load(browserWindow());
  await store.start();
  for (const date of ['2032-02-29','2027-01-01','2030-04-15','2020-03-08']) {
    await store.act('planner',{op:'saveDate',item:{id:date,date,title:date,pinned:true,remind:false}});
    assert.deepEqual(store.getSnapshot().planner.dates.filter(d=>d.pinned).map(d=>d.id),[date]);
  }
});

test('cycle index equals linear scan on every immutable snapshot and after undo', async () => {
  const store=await load(browserWindow());
  await store.start();
  for(let i=0;i<18;i++) {
    const state=store.getSnapshot();
    for(const habit of state.habits) for(let d=0;d<10;d++) {
      const date=daysAgo(d), key=store.cycleKey(habit.period,date);
      assert.equal(store.countFor(state,habit,date),state.events.filter(e=>e.habitId===habit.id && e.cycleKey===key).length);
    }
    await store.act(i%3===2?'undo':'record',{id:state.habits.at(-1).id});
  }
});

test('native preference changes preserve the current history and planner', async () => {
  const host={XingzhiNative:{postMessage(text) {
    const {id}=JSON.parse(text);
    host.xingzhiReply(id,{ok:true,value:{habits:[],events:[],reminders:[],preferences:{selectedTab:'home'}}});
  }}};
  const store=await load(host);
  const before=await store.start();
  for(const selectedTab of ['focus','stats','profile','home']) {
    host.xingzhiUpdate({preferences:{selectedTab}});
    const after=store.getSnapshot();
    assert.equal(after.events,before.events);
    assert.equal(after.planner,before.planner);
    assert.equal(after.preferences.selectedTab,selectedTab);
  }
});

test('every way of recording a quota with a note warns at most once per current cycle', async () => {
  for (const period of ['daily','weekly','monthly','once']) for (const withDate of [true,false]) {
    const alerts=[];
    const host=browserWindow();
    host.Notification=class {static permission='granted'; constructor(title){alerts.push(title);}};
    const store=await load(host);
    await store.start();
    const id=await store.act('saveHabit',{habit:{name:'咖啡',type:'quota',period,target:3}});
    const payload={id,note:'午后',...(withDate?{date:store.dateKey()}:{})};
    for(let i=0;i<5;i++) await store.act('record',payload);
    assert.deepEqual(alerts,['额度提醒']);
    await assert.rejects(store.act('planner',{op:'start',id:'invalid',habitId:id,mode:'quick',seconds:300}),/养成/);
  }
});

test('restores focus links to new habit IDs only and preserves a local timer', async t=>{
  t.mock.timers.enable({apis:['Date'],now:new Date(2026,11,10,23,57).getTime()});
  const host=browserWindow(), store=await load(host);
  const habitId=(await store.start()).habits[0].id;
  const plan=p=>store.act('planner',p);
  await plan({op:'start',id:'q',habitId,mode:'quick',seconds:300});
  t.mock.timers.tick(86400000);
  await plan({op:'settle',id:'q'});
  const state=store.getSnapshot();
  assert.equal(state.events.at(-1).localDate,'2026-12-11');
  assert.equal(state.events.at(-1).occurredAtEpochMillis,new Date(2026,11,11,0,2).getTime());
  await plan({op:'start',id:'other',mode:'pomodoro',seconds:1500});
  const backup=JSON.parse(host.localStorage.getItem('xingzhi.web.v1'));
  for(let i=1;i<=3;i++) {
    await store.act('importBackup',{backup});
    const {planner,habits}=store.getSnapshot();
    assert.equal(planner.timer.id,'other');
    assert.equal(planner.sessions.length,i+1);
    assert.equal(new Set(planner.sessions.map(s=>s.id)).size,i+1);
    assert.equal(planner.sessions.at(-1).habitId,habits[i*state.habits.length].id);
  }
});
