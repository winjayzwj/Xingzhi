const storageKey = 'xingzhi.web.v1';
const maxFileBytes = 10 * 1024 * 1024;
const allDays = [1, 2, 3, 4, 5, 6, 7];
const colors = ['blue', 'gold', 'coral', 'cyan', 'sage', 'sky', 'wheat', 'mist', 'teal', 'sun', 'orange', 'ice'];
const preferences = {themeMode: 'system', selectedTab: 'home', lastQuoteShownDate: null};
let snapshot = null;
let startup;
let native = false;
let nextRequest = 1;
const waiting = new Map();
const listeners = new Set();
const inFlight = new Set();
let usedSnapshot;
let statsCache;
let weeklyCache;
let templates;

const browser = () => globalThis.window || globalThis;

function domain(action, input = {}) {
  const dispatch = globalThis.xingzhiDomain || browser().xingzhiDomain;
  if (!dispatch) throw new Error('行止统计与备份组件尚未加载');
  const result = JSON.parse(dispatch(action, JSON.stringify(input)));
  if ('error' in result) throw new Error(result.error);
  return result.value;
}

function useDomain(s) {
  if (usedSnapshot?.events === s.events && usedSnapshot?.habits === s.habits) return;
  domain('snapshot', {habits: s.habits, events: s.events});
  usedSnapshot = s;
  statsCache = weeklyCache = undefined;
}

function dateValue(value) {
  if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value)) {
    const [year, month, day] = value.split('-').map(Number);
    const result = new Date(year, month - 1, day);
    if (result.getFullYear() !== year || result.getMonth() !== month - 1 || result.getDate() !== day) {
      throw new Error('日期无效');
    }
    return result;
  }
  const result = new Date(value);
  if (!Number.isFinite(result.getTime())) throw new Error('日期无效');
  return result;
}

export function dateKey(value = new Date()) {
  const date = dateValue(value);
  return [date.getFullYear(), date.getMonth() + 1, date.getDate()]
    .map((n, index) => String(n).padStart(index ? 2 : 4, '0')).join('-');
}

export function cycleKey(period, date = new Date()) {
  const key = dateKey(date);
  if (period === 'daily') return key;
  if (period === 'monthly') return key.slice(0, 7);
  if (period === 'once') return 'once';
  return domain('cycleKey', {period, date: key});
}

export function isScheduled(habit, date = new Date()) {
  const day = dateKey(date);
  const open = habit.pausedPeriods?.at(-1);
  const archiveDay = habit.archivedAt == null ? null : (open && open.end == null ? open.start : dateKey(habit.archivedAt));
  if (day < dateKey(habit.createdAt) || (archiveDay && day > archiveDay)) return false;
  if (habit.pausedPeriods?.some(pause => pause.start <= day && (pause.end == null || day < pause.end))) return false;
  return habit.period !== 'daily' || habit.weekdays.includes(dateValue(date).getDay() || 7);
}

// A published events array is immutable. Each commit and storage event supplies a fresh one.
const counts = new WeakMap();
export function countFor(s, habit, date = new Date()) {
  let index = counts.get(s.events);
  if (!index) {
    index = new Map();
    for (const {habitId,cycleKey} of s.events) {
      let row = index.get(habitId);
      if (!row) index.set(habitId, row = new Map());
      row.set(cycleKey,(row.get(cycleKey) || 0) + 1);
    }
    counts.set(s.events,index);
  }
  return index.get(habit.id)?.get(cycleKey(habit.period,date)) || 0;
}

export function getTemplates() {
  return templates ??= domain('templates');
}

export function getStats(s, start, end, today = new Date()) {
  useDomain(s);
  const range = {start: dateKey(start), end: dateKey(end), today: dateKey(today)};
  const key = Object.values(range).join('/');
  if (statsCache?.key === key) return statsCache.value;
  const stats = domain('stats', range);
  const habits = new Map(s.habits.map(habit => [habit.id, habit]));
  for (const row of stats.summaries) row.habit = habits.get(row.habitId);
  statsCache = {key, value: stats};
  return stats;
}

export function getWeeklyReview(s, today = new Date()) {
  useDomain(s);
  const key = dateKey(today);
  if (weeklyCache?.key !== key) weeklyCache = {key, value: domain('weeklyReview', {today: key})};
  return weeklyCache.value;
}

function backupOf(s, exporting = false) {
  return {format: 'xingzhi', version: 1, exportedAt: Date.now(), habits: s.habits,
    planner: exporting && s.planner ? {...s.planner,timer:null} : s.planner,
    events: s.events, reminders: s.reminders, preferences: s.preferences};
}

function seed() {
  const now = new Date();
  const dayAgo = n => new Date(now.getFullYear(), now.getMonth(), now.getDate() - n);
  const createdAt = dayAgo(35).getTime();
  const examples = [
    ['阅读 20 分钟', 'goal', 'daily', 1, 'sky'],
    ['步行 6,000 步', 'goal', 'daily', 1, 'sage'],
    ['喝水 8 杯', 'goal', 'daily', 8, 'ice'],
    ['写一页日记', 'goal', 'daily', 1, 'wheat'],
    ['外卖', 'quota', 'weekly', 3, 'orange'],
    ['刷短视频', 'quota', 'daily', 3, 'teal'],
  ];
  const habits = examples.map(([name, type, period, target, colorToken], index) => ({
    id: index + 1, name, type, period, target, colorToken, thresholdMode: 'auto', fixedThreshold: null,
    weekdays: [...allDays], archivedAt: null, sortOrder: index, lastWarnedCycleKey: null, createdAt, updatedAt: createdAt,
  }));
  const events = [];
  for (let ago = 34; ago >= 0; ago--) {
    const day = dayAgo(ago);
    const weekday = day.getDay();
    const counts = ago === 0 ? [0, 1, 4, 0, 0, 1] : [
      Number(ago % 6 !== 0), Number(ago % 4 !== 0), ago % 5 === 0 ? 5 : 8,
      Number(ago % 3 !== 0), Number(weekday === 2 || weekday === 5), (ago % 4) + 1,
    ];
    for (const [i, habit] of habits.entries()) {
      for (let n = 0; n < counts[i]; n++) {
        const time = Math.min(now.getTime(), day.getTime() + (8 + i + n) * 3600000);
        events.push({id: events.length + 1, habitId: habit.id, localDate: dateKey(day),
          cycleKey: cycleKey(habit.period, day), occurredAtEpochMillis: time, note: ''});
      }
    }
  }
  return {habits, events, reminders: [], preferences: {...preferences, lastQuoteShownDate: dateKey(now)}};
}

export const getSnapshot = () => snapshot;
export function subscribe(listener) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

function publish(data) {
  snapshot = {...data, planner:data.planner ?? {timer:null,dates:[],sessions:[]}, platform: native ? 'native' : 'web'};
  for (const listener of listeners) listener();
}

function capability() {
  return browser().Notification?.permission === 'granted' ? 'degraded' : 'unavailable';
}

function decodeStored(raw) {
  const stored = JSON.parse(raw);
  if (stored?.format !== 'xingzhi' || stored.version !== 1 || !Array.isArray(stored.habits)
    || !Array.isArray(stored.events) || !Array.isArray(stored.reminders) || !stored.preferences) {
    throw new Error('本地数据格式异常，请保留浏览器数据');
  }
  return {...stored, capability: capability(), platform: 'web'};
}

function readWeb() {
  const raw = browser().localStorage.getItem(storageKey);
  if (raw != null) return decodeStored(raw);
  const initial = backupOf(seed());
  browser().localStorage.setItem(storageKey, JSON.stringify(initial));
  return {...initial, capability: capability(), platform: 'web'};
}

function locked(fn) {
  const locks = browser().navigator?.locks;
  return locks ? locks.request(storageKey, fn) : fn();
}

function requestNative(action, payload) {
  return new Promise((resolve, reject) => {
    const id = nextRequest++;
    waiting.set(id, {resolve, reject});
    try {
      browser().XingzhiNative.postMessage(JSON.stringify({id, action, payload}));
    } catch (error) {
      waiting.delete(id);
      reject(error);
    }
  });
}

function notify(title, body, tag) {
  if (capability() !== 'degraded') return;
  try { new (browser().Notification)(title, {body, tag}); } catch { /* Some browsers require a service worker. */ }
}

function enableForegroundReminders() {
  let lastMinute = '';
  const tick = () => {
    if (browser().document?.visibilityState !== 'visible' || capability() !== 'degraded') return;
    const now = new Date();
    const minute = now.getHours() * 60 + now.getMinutes();
    const key = dateKey(now) + '/' + minute;
    if (key === lastMinute) return;
    lastMinute = key;
    if (minute === 540) for (const item of snapshot.planner.dates) {
      if (item.remind && item.date === dateKey(now)) notify('今天是' + item.title, item.date, 'xingzhi/date/' + item.id);
    }
    for (const reminder of snapshot.reminders) {
      if (!reminder.enabled || reminder.minuteOfDay !== minute) continue;
      const habit = snapshot.habits.find(h => h.id === reminder.habitId);
      if (!habit || habit.archivedAt != null || !isScheduled(habit, now)) continue;
      if (habit.type === 'goal' && countFor(snapshot, habit, now) >= habit.target) continue;
      notify('习惯提醒', habit.name, 'xingzhi/' + key + '/' + reminder.id);
    }
  };
  if (browser().document) {
    browser().setInterval(tick, 15000);
    browser().document.addEventListener('visibilitychange', tick);
    tick();
  }
}

async function initialize() {
  const host = browser();
  native = Boolean(host.XingzhiNative) || /\/flutter_assets\//.test(host.location?.pathname || '');
  if (native) {
    host.xingzhiUpdate = data => publish({...snapshot,...data});
    host.xingzhiReply = (id, reply) => {
      const pending = waiting.get(id);
      if (!pending) return;
      waiting.delete(id);
      if (reply.ok === false) return pending.reject(new Error(reply.error || '设备操作失败'));
      if (reply.snapshot) publish(reply.snapshot);
      pending.resolve(reply.value ?? reply.data ?? reply.snapshot);
    };
    const initial = await requestNative('ready', {});
    if (initial?.habits) publish(initial);
  } else {
    publish(await locked(readWeb));
    host.addEventListener?.('storage', event => {
      if (event.key === storageKey && event.newValue != null) publish(decodeStored(event.newValue));
    });
    enableForegroundReminders();
  }
  return snapshot;
}

export function start() {
  return startup ??= initialize().catch(error => {startup = undefined; throw error;});
}

function nextId(rows) {
  return rows.reduce((id, row) => Math.max(id, row.id), 0) + 1;
}

function requireRow(rows, id, type) {
  const row = rows.find(item => item.id === id);
  if (!row) throw new Error(type + '已经删除');
  return row;
}

function noteText(value = '') {
  if (typeof value !== 'string' || value.length > 500) throw new Error('备注不能超过 500 个字');
  return value.trim();
}

function saveHabit(s, payload, now) {
  const {habit: draft, reminders = []} = payload;
  const old = draft.id != null ? requireRow(s.habits, draft.id, '习惯') : null;
  if (old?.type === 'goal' && countFor(s, old, now) >= old.target) throw new Error('已完成的目标不能编辑，请先撤销完成');
  const id = old?.id ?? nextId(s.habits);
  const habit = {
    name: '', type: 'goal', period: 'daily', target: 1, colorToken: 'sky', thresholdMode: 'auto',
    fixedThreshold: null, weekdays: [...allDays], ...draft, id,
    createdAt: old?.createdAt ?? now.getTime(), updatedAt: now.getTime(),
    archivedAt: old?.archivedAt ?? null, lastWarnedCycleKey: old?.lastWarnedCycleKey ?? null,
    pausedPeriods: old?.pausedPeriods ?? [],
    sortOrder: old?.sortOrder ?? s.habits.reduce((max,h) => Math.max(max,h.sortOrder), -1) + 1,
  };
  habit.name = habit.name.trim();
  if (!colors.includes(habit.colorToken)) throw new Error('请选择有效的标识色');
  domain('validateHabit', habit);
  let reminderId = nextId(s.reminders);
  const minutes = new Set();
  const edited = reminders.map(({minuteOfDay, enabled = true}) => {
    if (!Number.isInteger(minuteOfDay) || minuteOfDay < 0 || minuteOfDay >= 1440 || minutes.has(minuteOfDay)) {
      throw new Error('提醒时间无效或重复');
    }
    minutes.add(minuteOfDay);
    return {id: reminderId++, habitId: id, minuteOfDay, enabled: Boolean(enabled)};
  });
  s.habits = old ? s.habits.map(h => h.id === id ? habit : h) : [...s.habits, habit];
  s.reminders = [...s.reminders.filter(r => r.habitId !== id), ...edited];
  return id;
}

function appendBackup(s, input) {
  const backup = domain('validateBackup', {text: JSON.stringify(input.backup)});
  let newHabitId = nextId(s.habits);
  let order = s.habits.reduce((max,h) => Math.max(max,h.sortOrder), -1) + 1;
  const ids = new Map();
  const habits = backup.habits.sort((a,b) => a.sortOrder - b.sortOrder || a.createdAt - b.createdAt || a.id - b.id);
  for (const habit of habits) {
    ids.set(habit.id, newHabitId);
    s.habits.push({...habit, id: newHabitId++, sortOrder: order++});
  }
  for (const field of ['events','reminders']) {
    let id = nextId(s[field]);
    for (const row of backup[field]) s[field].push({...row, id: id++, habitId: ids.get(row.habitId)});
  }
  if (backup.planner) s.planner = domain('planner', {op:'merge',planner:s.planner,incoming:backup.planner,
    ids:Object.fromEntries(ids),now:Date.now()}).planner;
  if (input.restorePreferences) s.preferences = {...s.preferences,
    selectedTab: backup.preferences.selectedTab, themeMode: backup.preferences.themeMode};
  return {habits: habits.length, events: backup.events.length, reminders: backup.reminders.length};
}

function mutate(s, action, p) {
  const now = new Date();
  switch (action) {
    case 'planner': {
      if (p.op === 'start' && p.habitId != null) {
        const h = requireRow(s.habits,p.habitId,'习惯');
        if (h.type !== 'goal' || h.archivedAt || !isScheduled(h,now) || countFor(s,h,now) >= h.target)
          throw new Error('请选择今天尚未完成的养成习惯');
      }
      const result = domain('planner', {...p,planner:s.planner,now:now.getTime()});
      s.planner = result.planner;
      if (result.record) {
        const {id,date,occurredAtEpochMillis} = result.record;
        const h = s.habits.find(h=>h.id===id);
        if (h?.type==='goal' && !h.archivedAt && isScheduled(h,date) && date<=dateKey(now)) {
          const recorded = mutate(s,'record',{id,date});
          if (recorded) {
            s.events.at(-1).occurredAtEpochMillis = occurredAtEpochMillis;
            s.planner.sessions.at(-1).recorded = true;
          }
        }
      }
      return;
    }
    case 'saveHabit': return saveHabit(s, p, now);
    case 'record': {
      const habit = requireRow(s.habits, p.id, '习惯');
      const date = p.date == null ? dateKey(now) : dateKey(p.date);
      useDomain(s);
      const plan = domain('validateRecord', {id: p.id, date, today: dateKey(now)});
      if (!plan.allowed) return false;
      const time = date === dateKey(now) ? now : dateValue(date);
      if (date !== dateKey(now)) time.setHours(12);
      s.events.push({id: nextId(s.events), habitId: p.id, localDate: date, cycleKey: plan.cycleKey,
        occurredAtEpochMillis: time.getTime(), note: noteText(p.note)});
      if (plan.warn && date === dateKey(now)) habit.lastWarnedCycleKey = plan.cycleKey;
      return true;
    }
    case 'undo': {
      const habit = requireRow(s.habits, p.id, '习惯');
      const key = cycleKey(habit.period, now);
      const matches = s.events.filter(e => e.habitId === p.id && e.cycleKey === key)
        .sort((a,b) => b.occurredAtEpochMillis - a.occurredAtEpochMillis || b.id - a.id);
      if (!matches.length) return false;
      s.events = s.events.filter(e => e.id !== matches[0].id);
      return true;
    }
    case 'archive': {
      const habit = requireRow(s.habits, p.id, '习惯');
      Object.assign(habit, domain('archive', {habit, archived: p.archived, now: now.getTime()}));
      return;
    }
    case 'deleteHabit':
      requireRow(s.habits, p.id, '习惯');
      s.habits = s.habits.filter(h => h.id !== p.id);
      s.events = s.events.filter(e => e.habitId !== p.id);
      s.reminders = s.reminders.filter(r => r.habitId !== p.id);
      if (s.planner) s.planner = domain('planner',{op:'unlink',planner:s.planner,habitId:p.id,now:Date.now()}).planner;
      return;
    case 'editNote': requireRow(s.events, p.id, '记录').note = noteText(p.note); return;
    case 'deleteEvent':
      requireRow(s.events, p.id, '记录');
      s.events = s.events.filter(e => e.id !== p.id);
      return;
    case 'reorder': {
      const active = s.habits.filter(h => h.archivedAt == null);
      if (!Array.isArray(p.ids) || p.ids.length !== active.length || new Set(p.ids).size !== p.ids.length
        || !active.every(h => p.ids.includes(h.id))) throw new Error('排序必须包含所有进行中的习惯');
      const ids = [...p.ids, ...s.habits.filter(h => h.archivedAt != null).map(h => h.id)];
      s.habits = ids.map((id,i) => ({...requireRow(s.habits,id,'习惯'), sortOrder:i}));
      return;
    }
    case 'setTheme':
      if (!['system','light','dark'].includes(p.themeMode)) throw new Error('无效主题');
      s.preferences.themeMode = p.themeMode; return;
    case 'selectTab':
      if (!['home','selfDiscipline','focus','stats','profile'].includes(p.tab)) throw new Error('无效页面');
      s.preferences.selectedTab = p.tab; return;
    case 'markQuoteShown': s.preferences.lastQuoteShownDate = dateKey(now); return;
    case 'importBackup': return appendBackup(s, p);
    default: throw new Error('不支持此操作');
  }
}

async function pickBackup() {
  const document = browser().document;
  const input = document.createElement('input');
  input.type = 'file';
  input.accept = '.json,application/json';
  const file = await new Promise(resolve => {
    input.onchange = () => resolve(input.files[0] ?? null);
    input.oncancel = () => resolve(null);
    input.click();
  });
  if (!file) return null;
  if (file.size > maxFileBytes) throw new Error('备份文件不能超过 10 MiB');
  return domain('validateBackup', {text: await file.text()});
}

function download(csv) {
  const s = readWeb();
  useDomain(s);
  const text = csv ? domain('csv') : JSON.stringify(backupOf(s,true));
  const blob = new Blob([text], {type: csv ? 'text/csv;charset=utf-8' : 'application/json'});
  if (blob.size > maxFileBytes) throw new Error('导出文件超过 10 MiB');
  const url = URL.createObjectURL(blob);
  const link = browser().document.createElement('a');
  link.href = url;
  link.download = (csv ? 'xingzhi-records-' : 'xingzhi-backup-') + dateKey() + (csv ? '.csv' : '.json');
  link.click();
  browser().setTimeout(() => URL.revokeObjectURL(url), 1000);
  return link.download;
}

export async function act(action, payload = {}) {
  await start();
  if (native) return requestNative(action, payload);
  switch (action) {
    case 'ready': return snapshot;
    case 'exportJson': return download(false);
    case 'exportCsv': return download(true);
    case 'pickBackup': return pickBackup();
    case 'openSettings': return false;
    case 'permission': {
      if (browser().Notification?.requestPermission) await browser().Notification.requestPermission();
      publish({...snapshot, capability: capability()});
      return snapshot.capability;
    }
    case 'refreshNotifications':
      publish({...snapshot, capability: capability()});
      return snapshot.capability;
  }
  if (action === 'record' && inFlight.has(payload.id)) return false;
  if (action === 'record') inFlight.add(payload.id);
  try {
    return await locked(() => {
      const data = readWeb();
      const priorTimer = data.planner?.timer;
      const before = action === 'record' ? data.habits.find(h => h.id === payload.id)?.lastWarnedCycleKey : null;
      const value = mutate(data, action, payload);
      if (value === false) return false;
      browser().localStorage.setItem(storageKey, JSON.stringify(backupOf(data)));
      publish(data);
      if (action==='planner' && priorTimer?.endsAt && !data.planner.timer && payload.op!=='cancel')
        notify(priorTimer.mode==='break'?'休息结束':'专注完成', '行止', 'xingzhi/focus/'+priorTimer.id);
      if (action === 'record') {
        const habit = data.habits.find(h => h.id === payload.id);
        if (habit.lastWarnedCycleKey !== before) notify('额度提醒', '「' + habit.name + '」已进入临界额度', 'xingzhi/quota/' + habit.id);
      }
      return value;
    });
  } finally {
    if (action === 'record') inFlight.delete(payload.id);
  }
}
