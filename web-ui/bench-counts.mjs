import assert from 'node:assert/strict';
import {pathToFileURL} from 'node:url';
import {countFor} from './src/store.js';
const baseline=(await import(pathToFileURL(process.argv[2]))).countFor;
const habits=Array.from({length:50},(_,id)=>({id,period:'daily'}));
const days=Array.from({length:730},(_,d)=>new Date(Date.UTC(2025,0,1+d)).toISOString().slice(0,10));
const events=days.flatMap(cycleKey=>habits.map(h=>({habitId:h.id,cycleKey})));
function measure(query,passes) {
  const state={events:events.slice()};
  const start=performance.now();
  let hits=0;
  for(let i=0;i<passes;i++) for(const habit of habits) hits+=query(state,habit,days.at(-i-1));
  const ms=performance.now()-start;
  assert.equal(hits,passes*habits.length);
  return ms;
}
for(const passes of [1,7,90,365]) {
  const pairs=[];
  for(let i=0;i<11;i++) {
    const pair=(i%2?[baseline,countFor]:[countFor,baseline]).map(fn=>measure(fn,passes));
    if(i>1) pairs.push(i%2?pair:pair.reverse());
  }
  const [before,after]=[0,1].map(i=>pairs.map(p=>p[i]).sort((a,b)=>a-b)[4]);
  console.log({passes,queries:passes*habits.length,before,after,speedup:before/after});
}
