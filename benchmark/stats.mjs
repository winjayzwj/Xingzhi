// node benchmark/stats.mjs before.js web-ui/public/xingzhi-domain.js
// Compile both JS bundles with npm --prefix web-ui run build:domain.
import assert from 'node:assert/strict';
import {pathToFileURL} from 'node:url';
import {getStats, getWeeklyReview} from '../web-ui/src/store.js';

function fixture(count, days, every, target) {
  const date = offset => new Date(2026, 9, 14 - offset, 12);
  const key = d => [d.getFullYear(), d.getMonth()+1, d.getDate()]
    .map(part => String(part).padStart(2,'0')).join('-');
  const createdAt = date(days-1).getTime();
  const habits = [], events = [];
  for (let id = 1; id <= count; id++) {
    habits.push({id, name:'阅读 '+id, type:'goal', period:'daily', target,
      createdAt, updatedAt:createdAt, weekdays:[1,2,3,4,5,6,7]});
    for (let i = id % every; i < days; i += every) {
      const day = date(i), localDate = key(day);
      for (let n = 0; n < target; n++) {
        events.push({id:events.length+1, habitId:id, localDate, cycleKey:localDate,
          occurredAtEpochMillis:day.getTime()+n, note:''});
      }
    }
  }
  const today = key(date(0));
  return {habits, events, today, month:key(date(29)), week:key(date(6)), tomorrow:key(date(-1))};
}

function measure(bridge, {habits, events, today, month, week}) {
  globalThis.xingzhiDomain = bridge;
  const data = {habits:habits.slice(), events:events.slice()}; // Fresh snapshot, including new array identities.
  const start = performance.now();
  const stats = getStats(data,month,today,today);
  const loaded = performance.now();
  const review = getWeeklyReview(data,today);
  const end = performance.now();
  const switched = getStats(data,week,today,today);
  const last = performance.now();
  assert.equal(switched.trend.length,7);
  assert.equal(stats.summaries.length, habits.length);
  assert.equal(stats.goalEndedCycles, habits.length * 29);
  assert.equal(stats.trend.length,30);
  assert.equal(stats.totalRecords,stats.trend.reduce((a,b)=>a+b));
  assert.equal(review.eligibleHabitCount, habits.length);
  return {stats,review,switched,ms:{initialStats:loaded-start,weeklyReview:end-loaded,
    total:end-start,switch7:last-end}};
}

const versions = [];
for (const path of process.argv.slice(2)) {
  await import(pathToFileURL(path));
  const bridge = globalThis.xingzhiDomain;
  assert(bridge && !versions.includes(bridge), 'Use distinct compiled bundles');
  versions.push(bridge);
}
assert(versions.length);
for (const bridge of versions) {
  globalThis.xingzhiDomain = bridge;
  const data = fixture(2,35,1,1);
  const {today,week,tomorrow} = data;
  assert.equal(getStats(data,week,today,today).goalEndedCycles,12);
  assert.equal(getStats(data,week,today,tomorrow).goalEndedCycles,14);
  assert.equal(getStats({...data,events:[]},week,today,tomorrow).totalRecords,0);
}
for (const data of [fixture(6,35,2,1), fixture(50,365,1,2), fixture(16,1826,9,1)]) {
  const samples = versions.map(() => []);
  for (let i = -2; i < 9; i++) {
    let reference;
    const order = [...versions.entries()];
    for (const [index, bridge] of i%2 ? order.reverse() : order) {
      const {ms,...result} = measure(bridge,data);
      if (reference) assert.deepEqual(result,reference);
      reference = result;
      if (i >= 0) samples[index].push(ms);
    }
  }
  console.log(data.habits.length, 'habits', data.events.length, 'events');
  for (const key in samples[0][0]) {
    const medians = samples.map(side => {
      const sorted = side.map(s=>s[key]).sort((a,b)=>a-b);
      console.log(key, 'ms (min/median/max)', [sorted[0], sorted[4], sorted[8]].map(n=>+n.toFixed(3)));
      return sorted[4];
    });
    if (medians.length===2) console.log(key, (medians[0]/medians[1]).toFixed(2), 'x');
  }
}
