import React, {useEffect, useRef, useState} from 'react';
import {Button, Glass, Input, Modal, Select, SegmentedControl, SidebarMenuButton, Switch} from 'glisse';
import {act, countFor, getSnapshot, isScheduled} from './store.js';
import {Confirm, Field, panelProps, useOperation} from './Secondary.jsx';
import {Icon} from './Icon.jsx';

const modes=[{value:'quick',label:'先做 5 分钟'},{value:'pomodoro',label:'番茄钟'},{value:'custom',label:'自定义'}];
const uid=()=>crypto.randomUUID?.() || Array.from(crypto.getRandomValues(new Uint32Array(4))).join('-');
const remaining=t=>Math.min(t.duration,Math.max(0,Math.ceil((t.endsAt==null?(t.remainingMs??t.remaining*1000):t.endsAt-Date.now())/1000)));
const two=n=>String(n).padStart(2,'0');
const format=n=>two(Math.floor(n/60))+':'+two(n%60);
const suggested=h=>Math.min(1440,Number(h?.name.match(/(\d+)\s*分钟/)?.[1] || 0));
const minutes=n=>Number.isInteger(+n) && +n>0 && +n<=1440;
function goalFor(h,sessions) {
  if (!h) return 0;
  for (let i=sessions.length-1;i>=0;i--) {
    if (sessions[i].habitId===h.id) return sessions[i].goalMinutes;
  }
  return suggested(h);
}
export const quickSession=(h,sessions)=>({op:'start',id:uid(),seconds:300,mode:'quick',habitId:h?.id??null,goalMinutes:goalFor(h,sessions)});

// Wall time survives a suspended WebView. Only the clock face needs a per-second render.
function Clock({timer,seconds,compact}) {
  const [,refresh]=useState(0);
  useEffect(()=>{
    if (!timer?.endsAt) return;
    let id;
    function restart(){
      clearInterval(id);
      if(!document.hidden) {
        refresh(Date.now());
        id=setInterval(()=>refresh(Date.now()),1000);
      }
    }
    restart();
    document.addEventListener('visibilitychange',restart);
    return ()=>{clearInterval(id);document.removeEventListener('visibilitychange',restart);};
  },[timer?.endsAt]);
  const left=timer?remaining(timer):seconds;
  if(compact) return <span>{format(left)}</span>;
  const progress=left/(timer?.duration||seconds||1);
  return <div className="dial">
    <svg aria-hidden="true" viewBox="0 0 260 260">
      {Array.from({length:60},(_,i)=><path key={i} d={i%5?'M130 17v5':'M130 16v11'}
        transform={'rotate('+i*6+' 130 130)'} opacity={i<60*progress?i%5 ? .5 : 1:.14}/>)}
      <circle cx="130" cy="130" r="122" opacity=".13"/>
      <circle cx="130" cy="130" r="122" transform="rotate(-90 130 130)" pathLength="1" strokeDasharray={progress+' 1'}/>
      <circle cx="130" cy="8" r="4" fill="currentColor" transform={'rotate('+360*progress+' 130 130)'}/>
    </svg>
    <div className="dial-label">
      <Icon name={timer?.mode==='break'?'leaf':'route'} size={26}/>
      <span role="timer">{format(left)}</span>
      <span>{!timer?'准备开始':timer.endsAt==null?'已暂停':timer.mode==='break'?'休息中':'专注中'}</span>
    </div>
  </div>;
}

export function useTimerEnd(planner,notify) {
  const timer=planner?.timer;
  const latest=useRef(notify);
  latest.current=notify;
  useEffect(()=>{
    if(!timer?.endsAt) return;
    let timeout,settling=false,disposed=false;
    async function check(){
      if(disposed || settling) return;
      clearTimeout(timeout);
      const ms=timer.endsAt-Date.now();
      if(ms>0) {timeout=setTimeout(check,Math.min(ms,60000));return;}
      settling=true;
      try {
        await act('planner',{op:'settle',id:timer.id});
        const result=getSnapshot().planner.sessions.at(-1);
        if(result?.id===timer.id) latest.current(result.recorded?'专注完成，已自动打卡':result.mode==='break'?'休息结束':'专注完成');
      } catch(e) {
        latest.current(e.message);
        if(!disposed) timeout=setTimeout(check,5000);
      } finally {settling=false;}
    }
    check();
    document.addEventListener('visibilitychange',check);
    window.addEventListener('pageshow',check);
    return ()=>{disposed=true;clearTimeout(timeout);document.removeEventListener('visibilitychange',check);window.removeEventListener('pageshow',check);};
  },[timer?.id,timer?.endsAt]);
}

export function QuickStart({timer,focus}) {
  return <Button size="lg" variant="filled" icon={<Icon name="clock" size={17}/>} onClick={()=>focus()}>
    {timer?<><span>{timer.endsAt?'计时':'暂停'}</span><Clock timer={timer} compact/></>:'先做 5 分钟'}
  </Button>;
}

function focusTotal(sessions) {
  return sessions.reduce((n,s)=>n+s.seconds,0);
}
export function Focus({snapshot,today,linked,setLinked,notify}) {
  const {timer,sessions}=snapshot.planner;
  const {busy,run}=useOperation(act,notify);
  useEffect(()=>{if(timer?.habitId!=null)setLinked(timer.habitId);},[timer?.habitId,setLinked]);
  const [choice,setChoice]=useState(timer?.mode==='break'?'pomodoro':timer?.mode||'quick');
  const [custom,setCustom]=useState(String(timer?.mode==='custom'?Math.ceil(timer.duration/60):15)),[limit,setLimit]=useState(timer?.habitId?timer.goalMinutes:null),[cancel,setCancel]=useState(false);
  const mode=timer?.mode||choice;
  const seconds=mode==='custom'?(minutes(custom)?Number(custom)*60:0):mode==='pomodoro'?1500:300;
  const eligible=snapshot.habits.filter(h=>h.type==='goal' && !h.archivedAt && isScheduled(h,today) && countFor(snapshot,h,today)<h.target);
  const habit=timer?snapshot.habits.find(h=>h.id===timer.habitId):eligible.find(h=>h.id===linked);
  const goal=timer?timer.goalMinutes:habit?limit??goalFor(habit,sessions):0;
  const rounds=sessions.filter(s=>s.localDate===today && s.mode!=='break');
  const last=sessions.at(-1);
  const afterPomodoro=last?.mode==='pomodoro' && last.localDate===today;
  const accumulated=habit ? rounds.reduce((n,s)=>s.habitId!==habit.id?n:s.recorded?0:n+s.seconds,0) : 0;
  const command=op=>run('planner',{op,id:timer.id},()=>setCancel(false));
  const start=rest=>run('planner',{op:'start',id:uid(),mode:rest?'break':mode,seconds:rest?300:seconds,
    habitId:rest?null:habit?.id??null,goalMinutes:rest?0:Number(goal)});
  return <div className="focus-page">
    <div className="panel-heading"><h1>专注</h1><span className="xz-muted">今天 · {Math.floor(focusTotal(rounds)/60)} 分钟</span></div>
    <div className="focus-layout">
      <Glass variant="regular" className="focus-face">
        {!timer?<SegmentedControl aria-label="计时模式" value={choice} onValueChange={setChoice} items={modes}/>:
          <h2>{mode==='break'?'休息 5 分钟':habit?.name||modes.find(m=>m.value===mode)?.label}</h2>}
        <Clock timer={timer} seconds={seconds}/>
        {!timer && mode==='custom' && <Field label="时长（1–1440 分钟）"><Input type="number" min="1" max="1440" inputMode="numeric" aria-label="专注分钟" value={custom} onValueChange={setCustom}/></Field>}
        <div className="focus-buttons">
          {timer?<><Button disabled={!!busy} size="lg" onClick={()=>setCancel(timer.id)}>结束</Button>
            <Button size="lg" disabled={!!busy} variant="filled" onClick={()=>command(timer.endsAt?'pause':'resume')}>{timer.endsAt?'暂停':'继续'}</Button>
            <Button size="lg" disabled={!!busy||timer.duration>86100} onClick={()=>command('extend')}>+5 分钟</Button></>:
            <><Button className="start-focus" size="lg" variant="filled" disabled={!!busy||!seconds||(goal!==0&&!minutes(goal))} onClick={()=>start(false)}>开始专注</Button>
            {afterPomodoro && <Button size="lg" disabled={!!busy} onClick={()=>start(true)}>休息 5 分钟</Button>}</>}
        </div>
        {mode==='pomodoro' && !timer && <p className="xz-muted">专注 25 分钟后，可休息 5 分钟</p>}
      </Glass>
      <div className="focus-options">
        {mode!=='break' && <Glass className="plan-panel" variant="regular">
          <h2>关联习惯</h2>
          {timer?<strong>{habit?.name||'仅计时'}</strong>:<Select aria-label="关联习惯" value={String(habit?.id??'')}
            onValueChange={v=>{setLinked(v?Number(v):null);setLimit(null);}}
            items={[{label:'仅计时',value:''},...eligible.map(h=>({label:h.name,value:String(h.id)}))]}/>}
          {habit && !timer && <div className="xz-inline spread">累计时长打卡<Switch aria-label="累计时长打卡" checked={goal!==0}
            onCheckedChange={v=>setLimit(v?suggested(habit)||20:0)}/></div>}
          {habit && !timer && goal!==0 && <Field label="每天累计分钟数（1–1440）"><Input type="number" min="1" max="1440" aria-label="累计分钟数" value={String(goal)} onValueChange={setLimit}/></Field>}
          <p className="xz-muted">{!habit?'只记录专注时长。':goal!==0?'今日已积累 '+Math.floor(accumulated/60)+' 分钟，满 '+(goal||'—')+' 分钟自动打卡。':'完成一轮后自动打卡一次。'}</p>
        </Glass>}
        <Glass className="plan-panel" variant="regular">
          <div className="panel-heading"><h2>今日专注</h2><span className="xz-muted">{rounds.length} 轮</span></div>
          {rounds.length===0?<p className="xz-muted">完成的专注会记在这里。</p>:rounds.slice(-4).reverse().map(s=>
            <div className="session-row" key={s.id}><span>{new Date(s.endedAt).toLocaleTimeString('zh-CN',{hour:'2-digit',minute:'2-digit',hour12:false})}</span>
              <strong>{snapshot.habits.find(h=>h.id===s.habitId)?.name||'专注'}{s.recorded?' · 本轮达标':''}</strong><span>{Math.floor(s.seconds/60)} 分钟</span></div>)}
          {snapshot.capability==='unavailable' && <Button icon={<Icon name="bell" size={15}/>} disabled={!!busy} onClick={()=>run('permission',{},()=>notify(getSnapshot().capability==='unavailable'?'请在系统设置中允许通知':'已开启提醒'))}>开启结束提醒</Button>}
          {snapshot.platform==='web' && <p className="xz-muted">网页关闭时不提醒，下次打开会结算。</p>}
        </Glass>
      </div>
    </div>
    {timer && cancel===timer.id && <Confirm title="提前结束？" description="这轮不计入专注，也不会打卡。" confirmLabel="结束计时" onConfirm={()=>command('cancel')} onCancel={()=>setCancel(false)} busy={busy}/>}
  </div>;
}

function distance(item,today) {
  const n=globalThis.Temporal?.PlainDate?Temporal.PlainDate.from(today).until(item.date).days:
    (Date.parse(item.date)-Date.parse(today))/86400000;
  return n===0?'就在今天':n>0?'还有 '+n+' 天':'已过 '+(-n)+' 天';
}
function sorted(dates,today){
  return [...dates].sort((a,b)=>Number(b.pinned)-Number(a.pinned) || Number(a.date<today)-Number(b.date<today)
    || (a.date<today?-1:1)*a.date.localeCompare(b.date));
}
export function DateShortcut({dates,today,open}) {
  const item=sorted(dates,today)[0];
  return <Button className="date-shortcut" size="lg" aria-label="倒数日" onClick={()=>open('dates',item?null:'new')}>
    {item?<span className="date-summary"><span>{item.title}</span><b>{distance(item,today)}</b></span>:<><Icon name="calendar" size={16}/>倒数日</>}
  </Button>;
}

export function DatePanel({dates,today,open,modal,editId,close,notify,snapshot}) {
  const [draft,edit]=useState(()=>dates.find(d=>d.id===editId) || (editId==='new'?fresh():null));
  const [remove,setRemove]=useState(false);
  const {busy,run}=useOperation(act,notify);
  function fresh(){return {id:uid(),title:'',date:today,pinned:!dates.length,remind:false};}
  const exists=dates.some(d=>d.id===draft?.id);
  const list=sorted(dates,today);
  const show=item=>modal?edit(item):open('dates',item.id);
  const content=<div className="date-list">
    {list.slice(0,modal?undefined:3).map(item=><SidebarMenuButton size="lg" key={item.id} onClick={()=>show(item)} aria-label={'编辑倒数日 '+item.title}>
      <span className="date-info"><strong>{item.title}</strong><small>{item.pinned?'置顶 · ':''}{item.date}{item.remind?' · 提醒':''}</small></span><b>{distance(item,today)}</b>
    </SidebarMenuButton>)}
  </div>;
  if(!modal) return <aside className="dates-aside"><div className="panel-heading"><h2>倒数日</h2>
    <Button aria-label="添加倒数日" icon={<Icon name="plus" size={16}/>} onClick={()=>open('dates','new')}/></div>
    <Glass className="plan-panel" variant="regular">{dates.length?content:<SidebarMenuButton size="lg" onClick={()=>open('dates','new')}>
      <Icon name="calendar"/><span>添加一个重要日子</span><Icon name="right" size={16}/></SidebarMenuButton>}
      {dates.length>3 && <Button onClick={()=>open('dates')}>查看全部 {dates.length} 个</Button>}
    </Glass></aside>;
  const exit=()=>editId || !draft?close():edit(null);
  const save=()=>run('planner',{op:'saveDate',item:{...draft,title:draft.title.trim()}},()=>{notify('倒数日已保存');exit();});
  return <Modal {...panelProps(!draft?'倒数日':exists?'编辑倒数日':'添加倒数日',exit,busy)}
    footer={draft?<>{exists && <Button destructive onClick={()=>setRemove(true)}>删除</Button>}
      <Button onClick={exit}>取消</Button><Button variant="filled" disabled={!draft.title.trim()||!draft.date||!!busy} onClick={save}>保存</Button></>:
      <Button variant="filled" onClick={()=>edit(fresh())}>添加倒数日</Button>}>
    <div className="xz-panel-body">{!draft?content:<>
      <Field label="名称"><Input aria-label="倒数日名称" maxLength={40} placeholder="例如，考试" value={draft.title} onValueChange={title=>edit({...draft,title})}/></Field>
      <Field label="日期"><Input aria-label="重要日期" type="date" min="1900-01-01" max="2100-12-31" value={draft.date} onValueChange={date=>edit({...draft,date})}/></Field>
      <div className="xz-inline spread">置顶到今日<Switch aria-label="置顶到今日" checked={draft.pinned} onCheckedChange={pinned=>edit({...draft,pinned})}/></div>
      <div className="xz-inline spread">当天 09:00 提醒<Switch aria-label="当天提醒" checked={draft.remind} onCheckedChange={remind=>{
        edit({...draft,remind});
        if(remind && snapshot.capability==='unavailable') run('permission');
      }}/></div>
      {draft.remind && <p className="xz-muted">{snapshot.capability==='unavailable'?'请在系统设置中允许通知。':snapshot.platform==='web'?'仅在网页打开时提醒。':'使用设备当地时间。'}</p>}
      {remove && <Confirm title="删除倒数日？" description={draft.title} onCancel={()=>setRemove(false)} busy={busy}
        onConfirm={()=>run('planner',{op:'deleteDate',id:draft.id},()=>{setRemove(false);exit();})}/>}
    </>}</div>
  </Modal>;
}
