import React, { useRef, useState } from 'react';
import { Button, Dialog, Glass, Input, Modal, Progress, SearchField, SegmentedControl, Select, SidebarMenuButton, Stepper, Switch } from 'glisse';
import { countFor, dateKey, getStats, getTemplates, getWeeklyReview, isScheduled } from './store.js';
import { HabitObject } from './HabitObject.jsx';
import { habitIcon } from './Icon.jsx';
import { habitColors, habitColorHex, legacyHabitColors } from './habit-colors.js';
import './secondary.css';

const allDays = [1, 2, 3, 4, 5, 6, 7];
const dayNames = ['一', '二', '三', '四', '五', '六', '日'];
const periodLabels = { daily: '每天', weekly: '每周', monthly: '每月', once: '一次性' };
const typeLabels = {goal: '养成', quota: '克制'};
const rangeItems=['7','30','90','365','custom'].map(value=>({value,label:value==='custom'?'自定义':value+' 天'}));
const activityTints=['var(--activity-low)','var(--activity-medium)','var(--activity-high)','var(--activity-peak)'];
function items(object) { return Object.entries(object).map(([value, label]) => ({value, label})); }
function localDate(day) {
  if (typeof day !== 'string') return new Date(day);
  const [year, month, date] = day.split('-').map(Number);
  return new Date(year, month - 1, date);
}
function shiftDay(day, days) {
  const value = localDate(day);
  return dateKey(new Date(value.getFullYear(), value.getMonth(), value.getDate() + days));
}
const pad = n => String(n).padStart(2, '0');
const minuteText = value => pad(Math.floor(value / 60)) + ':' + pad(value % 60);
function dateLabel(day) {
  return localDate(day).toLocaleDateString('zh-CN', {month: 'long', day: 'numeric', weekday: 'short'});
}
const shortDate = day => localDate(day).toLocaleDateString('zh-CN',{month:'numeric',day:'numeric'});
const dayIndex = (start, day) => Math.round((Date.parse(day+'T12:00:00Z')-Date.parse(start+'T12:00:00Z'))/86400000);
export function useOperation(act, notify) {
  const active = useRef(false);
  const [busy, setBusy] = useState('');
  async function run(action, payload = {}, onSuccess) {
    if (active.current) return;
    active.current = true;
    setBusy(action);
    try {
      const result = await act(action, payload);
      onSuccess?.(result);
      return result;
    } catch (error) {
      notify(error?.message || '操作未完成，请重试');
    } finally {
      active.current = false;
      setBusy('');
    }
  }
  return { busy, run };
}
export function Field({label, children, wide = false}) {
  return <div className={'xz-field' + (wide ? ' xz-wide' : '')}><span className="xz-field-label">{label}</span>{children}</div>;
}
function Section({title, children, detail, aside, className = ''}) {
  return <section className={'xz-section ' + className}><header><div><h2>{title}</h2>{detail && <p>{detail}</p>}</div>{aside}</header>{children}</section>;
}
export function Confirm({title, description, confirmLabel = '删除', onCancel, onConfirm, busy, destructive = true}) {
  return <Dialog open onOpenChange={v => { if (!v && !busy) onCancel(); }} dismissible={!busy}
    title={title} description={description} actions={<><Button disabled={!!busy} onClick={onCancel}>取消</Button>
    <Button variant="filled" loading={!!busy} destructive={destructive} onClick={onConfirm}>{confirmLabel}</Button></>} />;
}
export function panelProps(title, close, busy) {
  return {open: true, title, closeButton: !busy, dismissible: !busy,
    onOpenChange: v => { if (!v && !busy) close(); }};
}

export function Editor({snapshot, habit, initialType = 'goal', act, close, notify}) {
  const [draft, setDraft] = useState(() => ({
    name: '', type: initialType, period: 'daily', target: 1, weekdays: allDays,
    thresholdMode: 'auto', fixedThreshold: 1,
    ...habit, colorToken: legacyHabitColors[habit?.colorToken] || habit?.colorToken || (initialType === 'quota' ? 'wheat' : 'sky'),
  }));
  const [reminders, setReminders] = useState(() => snapshot.reminders.filter(r => r.habitId === habit?.id)
    .map(r => ({minuteOfDay: r.minuteOfDay, enabled: r.enabled})).sort((a,b) => a.minuteOfDay-b.minuteOfDay));
  const [time, setTime] = useState('09:00');
  const [templateId, setTemplateId] = useState('');
  const templates = getTemplates();
  const [error, setError] = useState('');
  const {busy, run} = useOperation(act, notify);
  const change = values => { setDraft(old => ({...old, ...values})); setError(''); };
  function applyTemplate(id) {
    setTemplateId(id);
    const item = templates.find(t => t.id === id);
    if (item) change({name: item.name, type: item.type, period: item.period, target: item.target, weekdays: item.weekdays || allDays,
      thresholdMode: 'auto', fixedThreshold: 1});
  }
  function addReminder() {
    const [h,m] = time.split(':').map(Number);
    const minuteOfDay = h * 60 + m;
    if (!Number.isInteger(minuteOfDay) || minuteOfDay < 0 || minuteOfDay > 1439) return setError('请选择有效的提醒时间');
    if (reminders.some(r => r.minuteOfDay === minuteOfDay)) return setError('这个提醒时间已添加');
    setReminders(old => [...old, {minuteOfDay, enabled: true}].sort((a,b) => a.minuteOfDay-b.minuteOfDay));
    setError('');
  }
  const title = habit ? '编辑习惯' : '新建' + typeLabels[draft.type];
  async function save() {
    const name = draft.name.trim();
    if (!name || name.length > 40) return setError('名称需要 1 到 40 个字。');
    if (draft.period === 'daily' && !draft.weekdays.length) return setError('至少选择一个计划日。');
    const now = Date.now();
    const edited = {...draft, name, createdAt: habit?.createdAt || now, updatedAt: now,
      sortOrder: habit?.sortOrder ?? 0, archivedAt: habit?.archivedAt ?? null, lastWarnedCycleKey: habit?.lastWarnedCycleKey ?? null,
      weekdays: draft.period === 'daily' ? [...draft.weekdays].sort((a,b)=>a-b) : allDays,
      thresholdMode: draft.type === 'quota' ? draft.thresholdMode : 'auto',
      fixedThreshold: draft.type === 'quota' && draft.thresholdMode === 'fixed' ? Math.min(draft.fixedThreshold || 1, draft.target) : null};
    await run('saveHabit', {habit: edited, reminders}, () => {notify(habit ? '习惯已保存' : '习惯已创建'); close();});
  }
  return <Modal {...panelProps(title, close, busy)} footer={<>{error && <p role="alert" className="xz-error">{error}</p>}<Button disabled={!!busy} onClick={close}>取消</Button>
    <Button variant="filled" loading={!!busy} onClick={save}>{habit ? '保存更改' : '创建习惯'}</Button></>}>
    <div className="xz-panel-body xz-editor">
      <div className="xz-fields">
        <Field wide label="名称"><div className="xz-editor-name"><HabitObject name={habitIcon(draft)} size={46} colorToken={draft.colorToken}/>
          <Input aria-label="习惯名称" value={draft.name} onValueChange={name => change({name})} maxLength={40}
            placeholder={draft.type === 'goal' ? '例如：阅读 10 分钟' : '例如：少喝奶茶'} /></div></Field>
      {!habit && <Field label="从模板开始" wide><Select aria-label="习惯模板" value={templateId} onValueChange={applyTemplate}
        items={[{value:'', label:'自定义习惯'}, ...templates.map(t => ({value:t.id, label:typeLabels[t.type] + ' · ' + t.name}))]} /></Field>}
        <Field label="类型"><SegmentedControl aria-label="习惯类型" items={items(typeLabels)} value={draft.type}
          onValueChange={type => change({type})}/></Field>
        <Field label="周期"><Select aria-label="周期" items={items(periodLabels)} value={draft.period}
          onValueChange={period => change({period})}/></Field>
        <Field label={draft.type === 'goal' ? '目标次数' : '周期额度'}><div className="xz-step">
          <strong>{draft.target} 次</strong><Stepper aria-label="周期次数" min={1} max={999} value={draft.target}
          onValueChange={target => change({target, fixedThreshold: Math.min(draft.fixedThreshold || 1,target)})}/></div></Field>
        <Field label="标识色"><div className="xz-inline">
          <Glass className="xz-colour-sample" tint={habitColorHex(draft.colorToken)} aria-hidden="true"/>
          <Select aria-label="标识色" value={draft.colorToken} items={habitColors.map(([value,label])=>({value,label}))}
            onValueChange={colorToken=>change({colorToken})}/></div></Field>
        {draft.period === 'daily' && <Field wide label="计划日"><div className="xz-days" role="group" aria-label="计划日">
          {allDays.map(day => <Button key={day} size="sm" aria-label={'星期' + dayNames[day-1]} aria-pressed={draft.weekdays.includes(day)}
            variant={draft.weekdays.includes(day) ? 'filled' : 'glass'}
            icon={<span>{dayNames[day-1]}</span>} onClick={() => change({weekdays: draft.weekdays.includes(day) ? draft.weekdays.filter(d=>d!==day) : [...draft.weekdays,day]})}/>)}</div></Field>}
        {draft.type === 'quota' && <Field wide label="临界预警"><div className="xz-inline wrap"><Select aria-label="预警阈值"
          items={items({auto:'自动（额度的 20%）',fixed:'固定剩余额度'})} value={draft.thresholdMode} onValueChange={thresholdMode=>change({thresholdMode})}/>
          {draft.thresholdMode === 'fixed' && <><span>剩余 {draft.fixedThreshold || 1} 次</span><Stepper aria-label="固定阈值"
            value={draft.fixedThreshold || 1} min={1} max={draft.target} onValueChange={fixedThreshold=>change({fixedThreshold})}/></>}</div></Field>}
      </div>
      <Field wide label="提醒时间">
        <div className="xz-inline wrap"><Input className="xz-time-input" type="time" aria-label="新提醒时间" value={time} onValueChange={setTime}/>
          <Button onClick={addReminder}>添加时间</Button></div>
        {reminders.map(r => <div className="xz-time-row" key={r.minuteOfDay}><span>{minuteText(r.minuteOfDay)}</span>
          <Switch aria-label={'启用 ' + minuteText(r.minuteOfDay) + ' 提醒'} checked={r.enabled} onCheckedChange={enabled=>setReminders(old=>old.map(v=>v.minuteOfDay === r.minuteOfDay ? {...v,enabled} : v))}/>
          <Button size="sm" aria-label={'移除 ' + minuteText(r.minuteOfDay) + ' 提醒'} onClick={()=>setReminders(old=>old.filter(v=>v.minuteOfDay!==r.minuteOfDay))}>移除</Button></div>)}
        {reminders.some(r=>r.enabled) && snapshot.capability==='unavailable' && <div className="xz-inline wrap">
          <span className="xz-muted">需要通知权限才能发送提醒。</span><Button size="sm" disabled={!!busy}
            loading={busy==='permission'} onClick={()=>run('permission')}>申请权限</Button></div>}
      </Field>
    </div>
  </Modal>;
}

function Calendar({day, setDay, month, setMonth, first, last, created, today, events}) {
  const base = localDate(month);
  const year = base.getFullYear(), index = base.getMonth();
  const start = (new Date(year,index,1).getDay() + 6) % 7;
  const length = new Date(year,index+1,0).getDate();
  const counts = new Map();
  for (const event of events) counts.set(event.localDate, (counts.get(event.localDate) || 0) + 1);
  const move = offset => setMonth(dateKey(new Date(year,index+offset,1)));
  return <div className="xz-calendar"><div className="xz-inline spread"><strong>{year} 年 {index+1} 月</strong><div className="xz-inline">
    <Button size="sm" aria-label="上一月" disabled={month.slice(0,7)<=first.slice(0,7)} onClick={()=>move(-1)}>‹</Button>
    <Button size="sm" aria-label="下一月" disabled={month.slice(0,7)>=last.slice(0,7)} onClick={()=>move(1)}>›</Button></div></div>
    <div className="xz-calendar-grid">{dayNames.map(name=><span className="xz-weekday" key={name}>{name}</span>)}
      {Array.from({length:start},(_,i)=><span key={'gap'+i}/>)}
      {Array.from({length},(_,i)=>{
        const key=dateKey(new Date(year,index,i+1));
        return <Button size="sm" key={key} variant={key===day || counts.has(key) ? "filled" : "glass"} tint={key!==day && counts.has(key) ? activityTints[1] : undefined}
          icon={<span className={key===day ? 'xz-selected-date' : undefined}>{i+1}</span>}
          disabled={key<first || key>last || (!counts.has(key) && (key<created || key>today))} aria-pressed={key===day} aria-label={dateLabel(key)+'，'+(counts.get(key)||0)+' 条记录'}
          onClick={()=>setDay(key)}/>;
      })}
    </div>
  </div>;
}

function EventList({events, onEdit, onDelete, busy, emptyText = '这一天还没有记录。'}) {
  if (!events.length) return <div className="xz-empty">{emptyText}</div>;
  return <ul className="xz-list">{events.map(e => <li className="xz-event" key={e.id}>
    <div><strong>{new Date(e.occurredAtEpochMillis).toLocaleTimeString('zh-CN',{hour:'2-digit',minute:'2-digit'})}</strong>
      <p>{e.note || '无备注'}</p></div>
    <div className="xz-inline"><Button size="sm" disabled={!!busy} onClick={()=>onEdit(e)}>备注</Button>
      <Button size="sm" destructive disabled={!!busy} onClick={()=>onDelete(e)}>删除</Button></div>
  </li>)}</ul>;
}
export function Detail({snapshot, habit: initial, act, open, close, notify, selectedDate}) {
  const habit = snapshot.habits.find(h=>h.id===initial?.id);
  const today = dateKey();
  const created = dateKey(habit?.createdAt || Date.now());
  const events = snapshot.events.filter(e=>e.habitId===habit?.id);
  const first=events.reduce((d,e)=>e.localDate<d?e.localDate:d,created);
  const last=events.reduce((d,e)=>e.localDate>d?e.localDate:d,today);
  const initialDay = selectedDate ? dateKey(localDate(selectedDate)) : today;
  const [day, setDay] = useState(initialDay<first || initialDay>last ? today : initialDay);
  const [month, setMonth] = useState(day.slice(0,7)+'-01');
  const [note, setNote] = useState('');
  const [editing, setEditing] = useState(null);
  const [deleting, setDeleting] = useState(null);
  const [deleteHabit, setDeleteHabit] = useState(false);
  const {busy,run} = useOperation(act,notify);
  if (!habit) return <Modal {...panelProps('习惯详情', close, busy)}><div className="xz-panel-body">习惯已删除。</div></Modal>;

  const records = events.filter(e=>e.localDate===day).sort((a,b)=>b.occurredAtEpochMillis-a.occurredAtEpochMillis || b.id-a.id);
  const current = countFor(snapshot,habit,today), selected = countFor(snapshot,habit,day);
  const quota = habit.type === 'quota';
  const completed = !quota && current >= habit.target;
  const restriction = day>today || day<created ? '仅可查看或修改已有记录。' : habit.archivedAt ? '恢复习惯后可以继续记录。' : !isScheduled(habit,day) ? '这一天是休息日。' :
    !quota && selected >= habit.target ? '这个周期已达成。' : '';
  const editingValid=editing && events.some(e=>e.id===editing.id);
  const deletingValid=deleting && events.some(e=>e.id===deleting.id);
  const add = () => run('record', {id:habit.id, ...(day===today ? {} : {date:day}), note:note.trim()}, added => {
    if (added===false) { notify('这个周期已达成'); return; }
    setNote(''); notify(day===today?'已记录':'已补记');
  });
  const heading = `${typeLabels[habit.type]} · ${periodLabels[habit.period]}${habit.archivedAt ? ' · 已归档' : ''}`;
  return <Modal {...panelProps(heading,close,busy)} aria-label={habit.name}><div className="xz-panel-body">
    <Glass variant="regular" className="xz-detail-summary">
      <div className="xz-detail-info">
        <h2>{habit.name}</h2>
        <div className="xz-detail-count"><strong>{quota ? habit.target-selected : selected}</strong><span>{quota?'次剩余额度':' / '+habit.target+' 次'}</span></div>
      </div>
      <HabitObject name={habitIcon(habit)} size={76} colorToken={habit.colorToken}/>
      <Progress aria-label="所选周期进度" value={Math.min(selected,habit.target)} max={habit.target}/>
    </Glass>
    <div className="xz-inline wrap"><Button onClick={()=>open('editor',habit)} disabled={completed || !!busy}>编辑习惯</Button>
      <Button disabled={!!busy || !current} onClick={()=>run('undo',{id:habit.id},undone=>notify(undone===false ? '当前周期没有可撤销记录' : '已撤销本周期最后一次记录'))}>撤销最近一次</Button>
      <Button disabled={!!busy} onClick={()=>run('archive',{id:habit.id,archived:!habit.archivedAt},()=>notify(habit.archivedAt?'习惯已恢复':'习惯已归档'))}>{habit.archivedAt?'恢复习惯':'归档习惯'}</Button>
    </div>
    <Section title="历史记录">
      <Calendar day={day} month={month} setDay={d=>{setDay(d);setNote('');}} setMonth={setMonth} first={first} last={last} created={created} today={today} events={events}/>
      <div className="xz-record-head"><h3>{dateLabel(day)}</h3><span>{records.length} 条记录</span></div>
      <EventList events={records} onEdit={e=>setEditing({id:e.id,note:e.note || ''})} onDelete={setDeleting} busy={busy}/>
      {restriction ? <p className="xz-muted">{restriction}</p> : <div className="xz-add-record"><Input aria-label="记录备注" placeholder="添加备注（选填）"
        maxLength={500} value={note} onValueChange={setNote}/><Button variant="filled" loading={busy==='record'} disabled={!!busy} onClick={add}>
        {day===today ? '记录一次' : '补记一次'}</Button></div>}
    </Section>
    <div className="xz-delete"><Button destructive disabled={!!busy} onClick={()=>setDeleteHabit(true)}>删除习惯</Button></div>
    </div>
    {editingValid && <Modal {...panelProps('编辑备注',()=>setEditing(null),busy)} footer={<Button variant="filled" loading={!!busy}
      onClick={()=>run('editNote',{id:editing.id,note:editing.note.trim()},()=>{setEditing(null);notify('备注已保存');})}>保存备注</Button>}>
      <div className="xz-panel-body"><Input aria-label="记录备注" value={editing.note} maxLength={500} onValueChange={note=>setEditing({...editing,note})}/></div></Modal>}
    {deletingValid && <Confirm title="删除这条记录？" description={dateLabel(day)+'的次数和统计将同步更新。'} busy={busy}
      onCancel={()=>setDeleting(null)} onConfirm={()=>run('deleteEvent',{id:deleting.id},()=>{setDeleting(null);notify('记录已删除');})}/>}
    {deleteHabit && <Confirm title={'删除「'+habit.name+'」？'} description="这项习惯的所有记录和提醒也将永久删除。"
      busy={busy} onCancel={()=>setDeleteHabit(false)} onConfirm={()=>run('deleteHabit',{id:habit.id},()=>{notify('习惯已删除');close();})}/>}
  </Modal>;
}

export function Manage({snapshot,act,open,close,notify}) {
  const [scope, setScope] = useState('active');
  const [search, setSearch] = useState('');
  const {busy,run}=useOperation(act,notify);
  const ordered = [...snapshot.habits].sort((a,b)=>a.sortOrder-b.sortOrder || a.id-b.id);
  const active = ordered.filter(h=>!h.archivedAt);
  const list = ordered.filter(h=>(scope==='archived') === !!h.archivedAt && h.name.toLocaleLowerCase().includes(search.trim().toLocaleLowerCase()));
  function move(habit, offset) {
    const ids = active.map(h=>h.id), index = ids.indexOf(habit.id);
    [ids[index], ids[index+offset]] = [ids[index+offset], ids[index]];
    run('reorder',{ids});
  }
  return <Modal {...panelProps('习惯管理',close,busy)}><div className="xz-panel-body">
    <SearchField aria-label="搜索习惯" placeholder="搜索习惯名称" value={search} onValueChange={setSearch}/>
    <div className="xz-inline spread"><SegmentedControl aria-label="管理范围" items={items({active:'进行中',archived:'已归档'})} value={scope} onValueChange={setScope}/>
      <span className="xz-muted">{list.length} 项</span></div>
    {list.length ? <ul className="xz-list">{list.map(h=>{
      const index=active.findIndex(a=>a.id===h.id);
      return <li key={h.id} className="xz-manage-row">
        <SidebarMenuButton className="habit-open" size="lg" aria-label={h.name} onClick={()=>open('detail',h)}>
          <span className="habit-symbol"><HabitObject name={habitIcon(h)} colorToken={h.colorToken}/></span>
          <span className="habit-info"><strong>{h.name}</strong>
            <span className="habit-sub">{typeLabels[h.type]} · {periodLabels[h.period]}</span>
          </span>
        </SidebarMenuButton>
        <div className="xz-inline wrap">{scope==='active' && !search.trim() && <>
          <Button aria-label={'上移 '+h.name} size="sm" disabled={index<1 || !!busy} onClick={()=>move(h,-1)}>↑</Button>
          <Button aria-label={'下移 '+h.name} size="sm" disabled={index===active.length-1 || !!busy} onClick={()=>move(h,1)}>↓</Button></>}
          <Button size="sm" disabled={!!busy} onClick={()=>run('archive',{id:h.id,archived:!h.archivedAt},()=>notify(h.archivedAt?'习惯已恢复':'习惯已归档'))}>
            {h.archivedAt?'恢复':'归档'}</Button></div></li>;
    })}</ul> : <div className="xz-empty">{search.trim() ? '没有匹配的习惯。' : scope==='archived' ? '还没有已归档的习惯。' : '还没有进行中的习惯。'}</div>}
    <div className="xz-inline wrap"><Button variant="filled" onClick={()=>open('newGoal')}>新建养成</Button><Button onClick={()=>open('newQuota')}>新建克制</Button></div>
  </div></Modal>;
}

function SettingRow({title, description, children}) {
  return <div className="xz-setting-row"><div><strong>{title}</strong>{description && <p>{description}</p>}</div>
    <div className="xz-inline wrap">{children}</div></div>;
}
export function Settings({snapshot, act, open, notify}) {
  const {busy,run}=useOperation(act,notify);
  const [backup, setBackup] = useState(null);
  const [restorePreferences, setRestorePreferences] = useState(false);
  const [help, setHelp] = useState('');
  const web = snapshot.platform==='web';
  const capability = {available:'通知已授权',degraded:web ? '通知已授权，仅在网页打开时提醒' : '通知可用，时间可能延迟',
    unavailable: '尚未授权或设备不支持'}[snapshot.capability] || '尚未检查';
  return <div className="xz-secondary xz-settings">
    <h1>我的</h1>
    <Section title="外观" className="xz-appearance"><Glass variant="regular" className="xz-glass-group">
      <SettingRow title="主题">
        <SegmentedControl aria-label="主题" items={items({system:'随系统',light:'浅色',dark:'深色'})}
          value={snapshot.preferences.themeMode || 'system'} onValueChange={themeMode=>run('setTheme',{themeMode})}/>
      </SettingRow>
    </Glass></Section>
    <Section title="习惯与提醒"><Glass variant="regular" className="xz-glass-group">
      <SettingRow title="习惯管理" description={snapshot.habits.filter(h=>!h.archivedAt).length+' 项进行中 · '+snapshot.habits.filter(h=>h.archivedAt).length+' 项已归档'}>
        <Button onClick={()=>open('manage')}>打开管理</Button></SettingRow>
      <SettingRow title="通知权限" description={capability}>
        <Button disabled={!!busy} loading={busy==='refreshNotifications'} onClick={()=>run('refreshNotifications',{},()=>notify('通知状态已刷新'))}>刷新</Button>
        {snapshot.capability==='unavailable' && <Button disabled={!!busy} loading={busy==='permission'} onClick={()=>run('permission')}>申请权限</Button>}
        <Button disabled={!!busy} onClick={()=>run('openSettings',{},result=>{if (result===false || web) setHelp('在浏览器的网站权限中修改通知设置，再返回此页刷新。');})}>
          {web?'权限设置':'系统设置'}</Button></SettingRow>
      {help && <p className="xz-note" role="status">{help}</p>}
    </Glass></Section>
    <Section title="数据管理" className="xz-backups"><Glass variant="regular" className="xz-glass-group">
      <SettingRow title="备份全部数据" description="包含习惯、记录、专注历史、倒数日、提醒和偏好。进行中的计时留在本机。"><Button disabled={!!busy} loading={busy==='exportJson'}
        onClick={()=>run('exportJson')}>导出 JSON</Button></SettingRow>
      <SettingRow title="导出记录" description="CSV 文件可以在电子表格中打开。"><Button disabled={!!busy} loading={busy==='exportCsv'}
        onClick={()=>run('exportCsv')}>导出 CSV</Button></SettingRow>
      <SettingRow title="恢复备份" description="选择行止 JSON 文件，将习惯与记录追加到当前设备。"><Button disabled={!!busy} loading={busy==='pickBackup'}
        onClick={()=>run('pickBackup',{},file=>{if(file){setBackup(file);setRestorePreferences(false);}})}>选择备份</Button></SettingRow>
    </Glass></Section>
    {backup && <Modal {...panelProps('恢复这份备份？',()=>setBackup(null),busy)} footer={<><Button disabled={!!busy} onClick={()=>setBackup(null)}>取消</Button>
      <Button variant="filled" loading={!!busy} onClick={()=>run('importBackup',{backup,restorePreferences},()=>{setBackup(null);notify('已恢复备份');})}>追加恢复</Button></>}>
      <div className="xz-panel-body"><p>将追加 {backup.habits.length} 项习惯、{backup.events.length} 条记录和 {backup.reminders.length} 个提醒，另有 {backup.planner?.dates.length??0} 个倒数日和 {backup.planner?.sessions.length??0} 轮计时。重复恢复同一备份会新增副本。</p>
        <div className="xz-inline spread"><strong>同时恢复主题与偏好</strong><Switch aria-label="同时恢复主题与偏好" checked={restorePreferences} onCheckedChange={setRestorePreferences}/></div>
      </div></Modal>}
  </div>;
}

function TrendChart({trend, start, end, selected, setSelected, focus=false}) {
  const peak=Math.max(0,...trend), max=Math.max(1,peak);
  const ticks=[...new Set([0,Math.round(peak/2),peak])];
  const width=640, height=118, y = n=>height-8-n/max*(height-24);
  const edge=7;
  const points=trend.map((value,i)=>[trend.length===1 ? width/2 : edge+i*(width-2*edge)/(trend.length-1), y(value)]);
  const path=points.map((point,i)=>(i?'L':'M')+point.join(' ')).join(' ');
  const active = dayIndex(start,selected);
  return <div className="xz-chart">
    <div className="xz-chart-legend"><span>{focus?'每日专注':'每日记录'}</span><small>{shortDate(selected)} · {trend[active] || 0} {focus?'分钟':'次'}</small></div>
    <div className="xz-plot"><div className="xz-y-axis" style={{width:String(peak).length+'ch'}} aria-hidden="true">
      {ticks.map(tick=><span key={tick} style={{top:y(tick)/height*100+'%'}}>{tick}</span>)}</div>
    <svg viewBox={'0 0 '+width+' '+height} preserveAspectRatio="none" aria-hidden="true" onClick={e=>{
      const r=e.currentTarget.getBoundingClientRect(), frac=Math.min(1,Math.max(0,((e.clientX-r.left)*width/r.width-edge)/(width-2*edge)));
      setSelected(shiftDay(start,Math.round(frac*Math.max(0,trend.length-1))));
    }}>
      {ticks.map(tick=><line key={tick} className="xz-grid-line" x1="0" x2={width} y1={y(tick)} y2={y(tick)}/>)}
      {points.length>0 && <>
        <path d={path+' L '+points[points.length-1][0]+' '+height+' L '+points[0][0]+' '+height+' Z'} className="xz-chart-fill"/>
        <path d={path} className="xz-chart-line"/>
        {points[active] && <><line x1={points[active][0]} x2={points[active][0]} y1="5" y2={height} className="xz-chart-guide"/>
          <circle cx={points[active][0]} cy={points[active][1]} r="4.5" className="xz-chart-point"/></>}</>}
    </svg></div>
    <div className="xz-chart-axis"><span>{start}</span><span>{end}</span></div>
  </div>;
}
function ActivityCalendar({trend,start,selected,setSelected}) {
  const peak=Math.max(1,...trend), offset=(localDate(start).getDay()+6)%7, compact=trend.length>42;
  const scroller = useRef(null);
  React.useLayoutEffect(()=>{
    if (!compact) return;
    const container=scroller.current, cell=container.querySelector('[aria-pressed=true]');
    if (!cell) return;
    const viewport=container.getBoundingClientRect(), selectedCell=cell.getBoundingClientRect();
    const visibleLeft=viewport.left+3, visibleRight=viewport.right-3;
    if (selectedCell.left<visibleLeft) container.scrollLeft+=selectedCell.left-visibleLeft;
    else if (selectedCell.right>visibleRight) container.scrollLeft+=selectedCell.right-visibleRight;
  },[selected,start,compact]);
  function navigate(event) {
    const steps = compact ? {ArrowUp:-1,ArrowDown:1,ArrowLeft:-7,ArrowRight:7} : {ArrowUp:-7,ArrowDown:7,ArrowLeft:-1,ArrowRight:1};
    if (!(event.key in steps)) return;
    const index = Number(event.target.dataset.index);
    if (!Number.isInteger(index)) return;
    event.preventDefault();
    const next=Math.max(0,Math.min(trend.length-1,index+steps[event.key]));
    setSelected(shiftDay(start,next));
    event.currentTarget.querySelector('[data-index="'+next+'"]').focus();
  }
  return <div className={'xz-activity' + (compact?' compact':'')}>
    <div className="xz-chart-legend"><span>每日记录</span><small>{shortDate(selected)} · {trend[dayIndex(start,selected)] || 0} 次</small></div>
    <div className="xz-calendar-board">
      {compact && <div className="xz-weekday-column">{dayNames.map(name=><span key={name} className="xz-weekday">{name}</span>)}</div>}
      <div className="xz-heat-scroll" ref={scroller}><div className="xz-heatmap" role="group" aria-label="记录热力图" onKeyDown={navigate}>
      {!compact && dayNames.map(name=><span className="xz-weekday" key={name}>{name}</span>)}
      {Array.from({length:offset},(_,i)=><span key={'gap'+i}/>)}
      {trend.map((v,i)=>{const day=shiftDay(start,i), level=v?Math.ceil(4*v/peak):0;
        return <Button className="xz-heat-day" size="sm" key={day} data-index={i} tabIndex={day===selected?0:-1}
          variant={day===selected || v>0?'filled':'glass'} tint={day===selected || !level ? undefined : activityTints[level-1]}
          title={day+' · '+v+' 次'} aria-label={day+'，'+v+' 次记录'}
          icon={<span className={day===selected ? 'xz-selected-date' : undefined}>{Number(day.slice(-2))}</span>}
          aria-pressed={day===selected} onClick={()=>setSelected(day)}/>;
      })}
    </div></div></div>
  </div>;
}
export function Stats({snapshot,open,windowState,setWindow}) {
  const today=dateKey();
  const {range,customStart=shiftDay(today,-6),customEnd=today,chart='line'}=windowState;
  const setRange=range=>setWindow({...windowState,range});
  const setChart=chart=>setWindow({...windowState,chart});
  const [day,setDay]=useState(today);
  const yearAgo=localDate(today);
  yearAgo.setFullYear(yearAgo.getFullYear()-1);
  const firstDate=snapshot.habits.reduce((first,h)=>dateKey(h.createdAt)<first ? dateKey(h.createdAt) : first,dateKey(yearAgo));
  const valid=range!=='custom' || (!!customStart && !!customEnd && customStart>=firstDate && customStart<=customEnd && customEnd<=today);
  const start=range==='custom' ? customStart : shiftDay(today,1-Number(range));
  const end=range==='custom' ? customEnd : today;
  const stats=React.useMemo(()=>valid ? getStats(snapshot,start,end,today) : null,[snapshot,start,end,today,valid]);
  const review=React.useMemo(()=>getWeeklyReview(snapshot,today),[snapshot,today]);
  const rounds=React.useMemo(()=>snapshot.planner.sessions.filter(s=>s.mode!=='break' && s.localDate>=start && s.localDate<=end),[snapshot.planner,start,end]);
  const focusTrend=React.useMemo(()=>{
    if (!rounds.length || !stats) return [];
    const series=Array(stats.trend.length).fill(0);
    for(const round of rounds) series[dayIndex(start,round.localDate)]+=round.seconds;
    return series.map(n=>Math.floor(n/60));
  },[rounds,start,stats]);
  const selected=valid && day>=start && day<=end ? day : end;
  const named=new Map(snapshot.habits.map(h=>[h.id,h]));
  const events=snapshot.events.filter(e=>e.localDate===selected).sort((a,b)=>b.occurredAtEpochMillis-a.occurredAtEpochMillis || b.id-a.id);
  const rate=p=>p==null ? '—' : p+'%';
  return <div className="xz-secondary xz-stats">
    <header className="xz-range">
      <div><h1>统计</h1>{range!=='custom' && <p className="xz-muted">{start} 至 {end}</p>}</div>
      <div className="xz-range-tabs"><SegmentedControl aria-label="统计时间范围" value={range} onValueChange={setRange} items={rangeItems}/></div>
      <div className="xz-range-select"><Select aria-label="统计时间范围" value={range} onValueChange={setRange} items={rangeItems}/></div>
    </header>
    {range==='custom' && <div className="xz-inline wrap"><label className="xz-date-label">从<Input type="date" aria-label="开始日期" value={customStart}
      min={firstDate} max={customEnd || today} onValueChange={customStart=>setWindow({...windowState,customStart})}/></label><label className="xz-date-label">至<Input type="date" aria-label="结束日期" value={customEnd}
      min={customStart} max={today} onValueChange={customEnd=>setWindow({...windowState,customEnd})}/></label></div>}
    {!valid ? <p className="xz-error" role="alert">请选择 {firstDate} 至 {today} 之间的有效日期范围。</p> : <>
      <Glass variant="regular" className="xz-metrics">
        {[[rate(stats.goalRatePercent),'养成达成率',stats.goalMetCycles+' / '+stats.goalEndedCycles+' 个结束周期'],
          [rate(stats.quotaRatePercent),'克制守住率',stats.quotaHeldCycles+' / '+stats.quotaEndedCycles+' 个结束周期'],
          [stats.totalRecords,'记录总数','所选时段内'],[stats.currentGoalStreak,'连续达成','每日养成计划日']].map(([value,label,info])=>
          <div className="xz-metric" key={label}><span>{label}</span><strong>{value}</strong><small>{info}</small></div>)}
      </Glass>
      {rounds.length>0 && <Glass variant="regular" className="focus-stats">
        <h2>专注</h2><strong>{Math.floor(rounds.reduce((n,s)=>n+s.seconds,0)/60)} 分钟</strong>
        <span>{rounds.length} 轮 · 自动打卡 {rounds.filter(s=>s.recorded).length} 次</span>
        <TrendChart focus trend={focusTrend} start={start} end={end} selected={selected} setSelected={setDay}/>
      </Glass>}
      <div className="xz-report">
      <Section title="记录趋势" className="xz-trend-section" aside={<SegmentedControl aria-label="图表视图" value={chart} onValueChange={setChart}
        items={items({line:'曲线',calendar:'日历'})}/>}><Glass variant="regular" className="xz-chart-glass">
        {chart==='line' ? <TrendChart trend={stats.trend} start={start} end={end} selected={selected} setSelected={setDay}/> :
          <ActivityCalendar trend={stats.trend} start={start} selected={selected} setSelected={setDay}/>}
      </Glass></Section>
      <Section title="本周复盘" className="xz-review-section"><Glass variant="regular" className="xz-review">
        <div className="xz-review-lead"><span>可比养成达成率</span><strong>{review.hasComparison ? rate(review.currentRatePercent) : '—'}</strong></div>
        <div className="xz-review-text">{review.hasComparison ? <><strong>{shortDate(review.currentStart)} 至 {shortDate(review.currentEnd)}，完成 <span className="xz-total">{review.completedCount} / {review.scheduledCount} 项</span></strong>
          <span>上周同期完成 {review.previousCompletedCount} 项，{review.completedDelta>0 ? '多 '+review.completedDelta+' 项' : review.completedDelta<0 ? '少 '+(-review.completedDelta)+' 项' : '与本周持平'}。</span></> :
          <><strong>还没有可比较的计划日</strong><span>{review.hasEndedDays ? shortDate(review.currentStart)+'至'+shortDate(review.currentEnd)+'没有两周共有的计划日。' : '本周首个计划日尚未结束。'}</span></>}</div></Glass></Section>
      </div>
      <div className="xz-breakdown">
      <Section title="当日记录" detail={dateLabel(selected)+' · '+events.length+' 条记录'} aside={<Input className="xz-date-input" type="date" min={start} max={end} value={selected}
          aria-label="查看某日记录" onValueChange={value=>{if(value>=start && value<=end)setDay(value);}}/>}>
        <Glass variant="regular" className="xz-events-sheet">
        {events.length ? <ul className="xz-list">{events.map(e=>{const h=named.get(e.habitId);
          return <li key={e.id} className="xz-record-row">
            <SidebarMenuButton className="habit-open" size="lg" disabled={!h}
              aria-label={h?.name || '已删除习惯'} aria-describedby={'record-note-'+e.id} onClick={()=>open('detail',h,selected)}>
              {h && <span className="habit-symbol"><HabitObject name={habitIcon(h)} colorToken={h.colorToken}/></span>}
              <span className="habit-info"><strong>{h?.name || '已删除习惯'}</strong>
                <span className="habit-sub" id={'record-note-'+e.id}>{e.note || (h?.type==='quota'?'使用 1 次额度':'记录 1 次')}</span>
              </span>
            </SidebarMenuButton>
            <time>{new Date(e.occurredAtEpochMillis).toLocaleTimeString('zh-CN',{hour:'2-digit',minute:'2-digit'})}</time></li>;
        })}</ul> : <div className="xz-empty">这一天还没有记录。</div>}
      </Glass></Section>
      <Section title="逐习惯摘要" detail={'报告期内完成 '+stats.oneTimeGoalCompletedCount+' 项一次性目标。'}>
        {stats.summaries.length ? <Glass variant="regular" className="xz-table-holder" role="region" aria-label="逐习惯摘要" tabIndex={0}>
          <table className="xz-table"><thead><tr>
          <th scope="col">习惯</th><th scope="col">记录</th><th scope="col">达成 / 周期</th><th scope="col">当前 / 最长连续</th></tr></thead><tbody>
          {stats.summaries.map(row=><tr key={row.habit.id}><th scope="row"><SidebarMenuButton className="xz-link" onClick={()=>open('detail',row.habit)}>
            <span>{row.habit.name}</span></SidebarMenuButton></th><td>{row.recordCount}</td>
            <td>{row.habit.period==='once' ? (row.habit.type==='goal' ? row.oneTimeCompletedCount+' 项完成' : '—') : row.metCycleCount+' / '+row.endedCycleCount}</td>
            <td>{row.habit.period==='once' ? '—' : row.streak.current+' / '+row.streak.longest}</td></tr>)}</tbody></table></Glass> :
          <p className="xz-empty">创建习惯后，这里会显示每项习惯的记录与达成情况。</p>}
      </Section>
      </div>
    </>}
  </div>;
}
