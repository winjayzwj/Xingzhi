import './webkit-compat.js';
import React, { useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore } from 'react';
import { createRoot } from 'react-dom/client';
import { Button, Glass, Input, Menu, Progress, SegmentedControl, SidebarMenuButton, Spinner, TabBar } from 'glisse';
import { act, countFor, dateKey, getSnapshot, isScheduled, start, subscribe } from './store.js';
import { Editor, Detail, Manage, Settings, Stats } from './Secondary.jsx';
import { Brand, habitIcon, Icon } from './Icon.jsx';
import { HabitObject } from './HabitObject.jsx';
import { Focus, DatePanel, DateShortcut, useTimerEnd, QuickStart, quickSession } from './Planner.jsx';
import './main.css';

const tabs = [
  {value:'home',label:'今日',glyph:'day'},
  {value:'focus',label:'专注',glyph:'stopwatch'},
  {value:'stats',label:'统计',glyph:'stats'},
  {value:'profile',label:'我的',glyph:'user'}
];
const dailyQuotes = ['知止而后有定。','行到水穷处，坐看云起时。','不积跬步，无以至千里。','慎终如始，则无败事。'];
const periods = {daily:'每日',weekly:'每周',monthly:'每月',once:'一次性'};
const fullDate = d => new Date(d + 'T12:00:00').toLocaleDateString('zh-CN',{year:'numeric',month:'long',day:'numeric',weekday:'long'});
const weekName = d => '日一二三四五六'[new Date(d + 'T12:00:00').getDay()];
const itemTarget = h => Math.max(1,h.target);
function offsetDate(key, n) {
  const day = new Date(key + 'T12:00:00'); day.setDate(day.getDate()+n); return dateKey(day);
}

function Header({tab, select, add, adding, theme, toggleTheme}) {
  const tabLabels=React.useMemo(()=>tabs.map(({value,label,glyph})=>({
    value,label,icon:<Icon name={glyph} className={value===tab?'selected-glyph':undefined}/>
  })),[tab]);
  return <header className="masthead"><div className="mastinner"><Brand/>
    <nav className="navigation" aria-label="主导航">
      <TabBar aria-label="主导航" items={tabLabels} value={tab} onValueChange={select}/>
      <Button className="create-habit" variant="glass" size="lg" aria-label="新建习惯" title="新建习惯"
        data-adding={adding||undefined} icon={<Icon name="plus"/>} onClick={add}/>
    </nav>
    <Button className="theme-toggle" size="lg" aria-label={theme==='dark'?'切换浅色':'切换深色'} icon={<Icon name={theme==='dark'?'sun':'moon'}/>} onClick={toggleTheme}/>
  </div></header>;
}

function Hero({today,day,firstDay,habits,count,setDay,planner,open,focus}) {
  const amount = habits.filter(h => count(h,day)>=itemTarget(h)).length;
  const dateWord = day === today ? '今日' : '当日';
  return <Glass variant="regular" className="day-cover" role="region" aria-labelledby="day-title">
    <div className="cover-copy">
      <div className="cover-controls">
        <Input type="date" size="md" className="cover-date" aria-label="选择手帐日期" min={firstDay} max={today} value={day}
          onValueChange={date=>{if(date && date>=firstDay && date<=today)setDay(date);}}/>
        {day!==today && <Button size="md" onClick={()=>setDay(today)}>回到今天</Button>}
      </div>
      <h1 id="day-title">{dateWord}计划</h1>
      <div className="cover-summary"><strong>{amount} <span>/ {habits.length}</span></strong>
        <span>项养成已完成</span></div>
      <Progress className="cover-meter" max={habits.length || 1} value={amount} aria-label="养成完成进度"/>
    </div>
    <div className="cover-tools">
      <DateShortcut dates={planner.dates} today={today} open={open}/>
      <QuickStart timer={planner.timer} focus={focus}/>
    </div>
  </Glass>;
}

function HabitCard({habit,day,today,count,mutate,open,busy,focus}) {
  const n=count(habit,day), target=itemTarget(habit), quota=habit.type==='quota';
  const done=!quota && n>=target, remaining=target-n;
  const label = done?'查看记录':quota?'记录消耗':'记录';
  const status = quota ? (remaining<0?'超出 '+(-remaining)+' 次':'剩余 '+remaining+' 次') : n+' / '+target+' 次';
  return <li className="habit-card">
    <h3>
      <SidebarMenuButton className="habit-open" size="lg" aria-label={habit.name}
        aria-describedby={'habit-status-'+habit.id} onClick={()=>open('detail',habit)}>
        <span className="habit-symbol"><HabitObject name={habitIcon(habit)} colorToken={habit.colorToken}/></span>
        <span className="habit-info">
          <strong>{habit.name}</strong>
          <span className="habit-sub" id={'habit-status-'+habit.id}>
            <span>{periods[habit.period]}{quota && ` ${target} 次`} · {status}</span>
            {habit.reminderLabel && <span><Icon name="bell" size={14}/>{habit.reminderLabel}</span>}
          </span>
        </span>
      </SidebarMenuButton>
    </h3>
    <Progress className="habit-state" max={target} value={Math.min(n,target)}
      aria-label={habit.name+(quota?'已用额度':'完成进度')}/>
    <Button className="record-btn" size="lg" variant={done?'glass':'filled'} disabled={busy && !done}
      aria-label={label+' '+habit.name} icon={<Icon className={done?'check-mark':undefined} name={done?'check':quota?'minus':'plus'} size={16}/>}
      onClick={()=>done?open('detail',habit):mutate('record',day===today?{id:habit.id}:{id:habit.id,date:day},'已记录「'+habit.name+'」')}>
      {done?'已打卡':quota?'记一次':'打卡'}
    </Button>
    <Menu className="row-menu" aria-label={habit.name+'更多操作'} items={[
      ...(!quota && !done && day===today ? [{label:'专注 5 分钟',onSelect:()=>focus(habit)}] : []),
      {label:'查看记录',onSelect:()=>open('detail',habit)},
      {label:'编辑习惯',disabled:done && day===today,onSelect:()=>open('editor',habit)},
      {label:'撤销当期记录',disabled:!n || day!==today,onSelect:()=>mutate('undo',{id:habit.id},'已撤销最近一次记录')}
    ]}/>
  </li>;
}

function Rhythm({snapshot,today,day,firstDay,setDay,count}) {
  const elapsed=Math.round((Date.parse(today)-Date.parse(day))/86400000);
  const end=offsetDate(today,-7*Math.floor(elapsed/7));
  const dates=Array.from({length:7},(_,i)=>offsetDate(end,i-6));
  const rows=dates.map(date=>{
    const list=snapshot.habits.filter(h=>h.type==='goal' && h.period==='daily' && !h.archivedAt && isScheduled(h,date));
    return {date,total:list.length,done:list.filter(h=>count(h,date)>=itemTarget(h)).length};
  });
  const total=rows.reduce((v,r)=>v+r.total,0), done=rows.reduce((v,r)=>v+r.done,0);
  const display = d => d.slice(5).replace('-','.');
  return <Glass className="rhythm-card" variant="regular" role="region" aria-labelledby="rhythm-title">
    <div className="panel-heading">
      <div className="rhythm-period"><h2 id="rhythm-title">七日节律</h2>
        <p className="date-range">{display(dates[0])} 至 {display(end)}</p>
      </div>
      <div className="week-nav">
        <Button size="md" aria-label="查看前七天" disabled={dates[0]<=firstDay} icon={<Icon name="right" size={15} className="left-arrow-icon"/>} onClick={()=>{const prior=offsetDate(day,-7);setDay(prior<firstDay?firstDay:prior);}}/>
        <Button size="md" aria-label="查看后七天" disabled={end===today} icon={<Icon name="right" size={15}/>} onClick={()=>setDay(offsetDate(day,7))}/>
      </div>
    </div>
    <div className="rhythm-bars" role="group" aria-label="选择日期查看当天习惯">
      {rows.map(({date,total,done})=><div className="rhythm-day" key={date}>
        <span>{date===today?'今天':weekName(date)}</span>
        <Button size="md" variant={date===day?'filled':'glass'} aria-pressed={date===day} disabled={date<firstDay}
          icon={<span>{Number(date.slice(-2))}</span>} onClick={()=>setDay(date)}
          aria-label={fullDate(date)+'，完成 '+done+' / '+total+' 项'}/>
        <Progress className="day-progress" value={done} max={total || 1} aria-label={fullDate(date)+'养成完成进度'}/>
      </div>)}
    </div>
    <div className="rail-legend"><span>每日养成 {done} / {total} 项</span><b>{total?Math.round(100*done/total)+'%':'—'}</b></div>
  </Glass>;
}

function HabitDashboard({snapshot,day,today,setDay,open,focus,mutate,busy}) {
  const count=(habit,date)=>countFor(snapshot,habit,date);
  const active=snapshot.habits.filter(h=>h.archivedAt==null).sort((a,b)=>a.sortOrder-b.sortOrder);
  const firstDay=active.reduce((first,h)=>{const created=dateKey(h.createdAt);return created<first?created:first;},today);
  const planned=[],resting=[];
  for(const h of active) {
    if(isScheduled(h,day)) planned.push(h);
    else if(dateKey(h.createdAt)<=day) resting.push(h);
  }
  const goals=planned.filter(h=>h.type==='goal'), quotas=planned.filter(h=>h.type==='quota');
  const reminderTimes = new Map();
  for (const r of snapshot.reminders) if(r.enabled && (reminderTimes.get(r.habitId)??Infinity)>r.minuteOfDay)
    reminderTimes.set(r.habitId,r.minuteOfDay);
  const shared={day,today,count,mutate,open,busy,focus,reminderTimes};
  return <div className="dashboard-columns">
    <Hero {...shared} firstDay={firstDay} habits={goals} setDay={setDay} planner={snapshot.planner}/>
    <section className="main-pane" key={day} aria-label="习惯清单"
      onFocus={event=>event.target.closest('[role="menu"]')?.scrollIntoView({block:'nearest'})}
      onTouchEnd={event=>{
        // Glisse selects on pointerup. A second click can reach a row under the closing menu.
        if (event.target.closest('[role="menu"]')) event.preventDefault();
      }}>
      <HabitGroup {...shared} habits={goals}/>
      {quotas.length>0 && <HabitGroup {...shared} habits={quotas} quota/>}
      {resting.length>0 && <Glass className="rest-card" variant="regular"><div className="panel-heading"><h2><Icon name="moon"/>当日休息</h2></div>{resting.map(h=><Button key={h.id} onClick={()=>open('detail',h)}>{h.name}</Button>)}</Glass>}
    </section>
    <Rhythm snapshot={snapshot} firstDay={firstDay} today={today} day={day} setDay={setDay} count={count}/>
    <DatePanel dates={snapshot.planner.dates} today={today} open={open}/>
  </div>;
}

function HabitGroup({quota=false,habits,reminderTimes,...shared}) {
  const {day,count,open}=shared;
  const [filter,setFilter]=useState('all');
  const visible=habits.filter(h=>filter==='all'||(filter==='active')===(count(h,day)<itemTarget(h)));
  return <div className="habit-group">
    <div className="list-title"><h2>{quota?'克制':'养成'}</h2>
      {!!habits.length && <SegmentedControl className="list-filter" size="md" aria-label={quota?'筛选克制':'筛选养成'} value={filter} onValueChange={setFilter} items={[{value:'all',label:'全部'},{value:'active',label:quota?'有余额':'待完成'},{value:'done',label:quota?'已用尽':'已完成'}]}/>}
      <Menu aria-label={quota?'管理克制':'管理习惯'} icon={<Icon name="manage" size={17}/>} items={[{label:'管理与排序',onSelect:()=>open('manage')},{label:'新建养成',onSelect:()=>open('newGoal')},{label:'新建克制',onSelect:()=>open('newQuota')}]}/>
    </div>
    {visible.length>0?<Glass className="habit-sheet" variant="regular"><ul className="habit-grid">{visible.map(h=>{
      const minute=reminderTimes.get(h.id);
      const habit=minute==null?h:{...h,reminderLabel:String(Math.floor(minute/60)).padStart(2,'0')+':'+String(minute%60).padStart(2,'0')};
      return <HabitCard key={h.id} habit={habit} {...shared}/>;
    })}</ul></Glass>:<Glass className="empty-card" variant="regular"><Icon name={quota?'quota':'goal'} size={29}/><h3>{filter==='all'?'当天没有养成计划':'这个分组暂时为空'}</h3><Button onClick={()=>filter==='all'?open('newGoal'):setFilter('all')}>{filter==='all'?'添加养成计划':'查看全部'}</Button></Glass>}
  </div>;
}

function App() {
  const snapshot=useSyncExternalStore(subscribe,getSnapshot);
  const [failure,setFailure]=useState(''),[message,setMessage]=useState(''),[stack,setStack]=useState([]);
  const [today,setToday]=useState(()=>dateKey()),[chosen,setDay]=useState(null),[busy,setBusy]=useState(false);
  const timer=useRef(null),busyRef=useRef(false);
  const boot=()=>{setFailure('');Promise.resolve().then(start).catch(e=>setFailure(e.message || String(e)));};
  useEffect(()=>{boot();const refresh=()=>setToday(dateKey()); const t=setInterval(refresh,30000); document.addEventListener('visibilitychange',refresh);window.addEventListener('focus',refresh);return ()=>{clearInterval(t);document.removeEventListener('visibilitychange',refresh);window.removeEventListener('focus',refresh);clearTimeout(timer.current);};},[]);
  const day = chosen && chosen<=today ? chosen : today;
  const notify=msg=>{setMessage(msg);clearTimeout(timer.current);timer.current=setTimeout(()=>setMessage(''),2700);};
  const doAct=async(name,payload,text)=>{
    if(busyRef.current) return;
    busyRef.current=true;setBusy(true);
    try{const result=await act(name,payload);if(text&&result!==false)notify(text);}catch(e){notify(e.message || String(e));}finally{busyRef.current=false;setBusy(false);}
  };
  const open=(kind,habit=null,selectedDate)=>setStack(s=>[...s,{kind,id:typeof habit==='object'?habit?.id:habit,selectedDate}]);
  const close=()=>setStack(s=>s.slice(0,-1));
  const selected=snapshot?.preferences?.selectedTab;
  const [pendingTab,setPendingTab]=useState(null);
  const navigationId=useRef(0), workspace=useRef(null), previous=useRef(null);
  const tab=pendingTab || (selected && selected!=='selfDiscipline'?selected:'home');
  useTimerEnd(snapshot?.planner,notify);
  const [linked,setLinked]=useState(null);
  const [statsWindow,setStatsWindow]=useState({range:'7'});
  async function focus(habit) {
    if (snapshot.planner.timer || busyRef.current) return select('focus');
    setLinked(habit?.id ?? null);
    try {
      await act('planner',quickSession(habit,snapshot.planner.sessions));
      select('focus');
    } catch(e) {notify(e.message);}
  }
  async function select(next) {
    if (next===tab) {window.scrollTo(0,0);return;}
    const id=++navigationId.current;
    setStack([]);setDay(null);setPendingTab(next);
    try {await act('selectTab',{tab:next});}
    catch(e) {if(id===navigationId.current) notify(e.message);}
    finally {if(id===navigationId.current) setPendingTab(null);}
  }
  useLayoutEffect(()=>{
    const page=workspace.current;
    if(!page) return;
    const from=previous.current, to=tabs.findIndex(item=>item.value===tab);
    previous.current=to;
    window.scrollTo(0,0);
    if(from==null || from===to || !window.matchMedia('(prefers-reduced-motion: no-preference)').matches) return;
    const transition=page.animate?.([
      {opacity:.58,transform:'translate3d('+(to>from?11:-11)+'px,3px,0)'},
      {opacity:1,transform:'translate3d(0,0,0)'}
    ],{duration:220,easing:'cubic-bezier(.22,1,.36,1)'});
    return ()=>transition?.cancel();
  },[tab,!!snapshot]);
  const theme=snapshot?.preferences?.themeMode || 'system';
  const scheme=window.matchMedia('(prefers-color-scheme: dark)');
  const [systemDark,setSystemDark]=useState(scheme.matches);
  useEffect(()=>{const update=e=>setSystemDark(e.matches);scheme.addEventListener('change',update);return ()=>scheme.removeEventListener('change',update);},[]);
  const appearance=theme==='system'?(systemDark?'dark':'light'):theme;
  useEffect(()=>{
    document.documentElement.dataset.theme=appearance;
    const pageColor=getComputedStyle(document.documentElement).getPropertyValue('--page').trim();
    document.querySelector('meta[name="theme-color"]')?.setAttribute('content',pageColor);
  },[appearance]);
  useEffect(()=>{window.xingzhiBack=()=>{if(stack.length){close();return true;}if(tab!=='home'){select('home');return true;}return false;};return ()=>{delete window.xingzhiBack;};},[stack,tab]);
  const [quoteHidden,setQuoteHidden]=useState(null);
  const showQuote=snapshot && !failure && snapshot.preferences.lastQuoteShownDate!==today && quoteHidden!==today;
  const dismissQuote=()=>{setQuoteHidden(today);act('markQuoteShown',{}).catch(e=>notify(e.message));};
  useEffect(()=>{if(!showQuote)return;const t=setTimeout(dismissQuote,2000);return ()=>clearTimeout(t);},[!!showQuote,today]);
  if(failure || !snapshot) return <main className="boot"><Brand/>{failure?<><p role="alert">{failure}</p><Button onClick={boot}>重新加载</Button></>:<Spinner aria-label="读取习惯"/>}</main>;
  const top=stack.at(-1), habit=top && snapshot.habits.find(h=>h.id===top.id);
  const props={snapshot,act,open,close,notify,selectedDate:top?.selectedDate || day};
  return <><Header tab={tab} select={select} adding={top?.kind==='newGoal'} add={()=>open('newGoal')} theme={appearance} toggleTheme={()=>doAct('setTheme',{themeMode:appearance==='light'?'dark':'light'})}/>
    <main ref={workspace} className="workspace" aria-label={tabs.find(item=>item.value===tab)?.label}>{tab==='home'
      ? <HabitDashboard {...props} day={day} today={today} setDay={setDay} focus={focus} mutate={doAct} busy={busy}/>
      : <section className="secondary-page">{tab==='focus'?<Focus {...props} today={today} linked={linked} setLinked={setLinked}/>:tab==='stats'?<Stats {...props} windowState={statsWindow} setWindow={setStatsWindow}/>:<Settings {...props}/>}</section>}
    </main>
    {top?.kind==='dates' && <DatePanel {...props} dates={snapshot.planner.dates} today={today} modal editId={top.id}/>}
    {top?.kind==='manage' && <Manage {...props}/>}
    {top?.kind==='detail' && habit && <Detail key={'detail-'+habit.id} {...props} habit={habit}/>}
    {top && ['editor','newGoal','newQuota'].includes(top.kind) && <Editor key={top.kind+'-'+(top.id || 'new')} {...props} habit={habit} initialType={top.kind==='newQuota'?'quota':(habit?.type || 'goal')}/>}
    <div className="toast-layer" role="status" aria-live="polite">
      {message ? <Glass className="toast" variant="regular">{message}</Glass> : showQuote && <Glass className="toast" variant="regular">{dailyQuotes[Math.floor(Date.parse(today+'T00:00Z')/86400000)%dailyQuotes.length]}</Glass>}
    </div>
  </>;
}

createRoot(document.getElementById('root')).render(<App/>);
