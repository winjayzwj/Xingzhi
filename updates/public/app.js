const $ = selector => document.querySelector(selector);
const login = $('#login'), desk = $('#desk'), outage = $('#outage');
const auth = $('#auth'), editor = $('#editor'), detail = $('#detail'), confirm = $('#confirm');
const draft = $('#draft'), apk = $('#apk'), filter = $('#filter');
const requested = { 'X-Requested-With': 'SmallHabits' };
const labels = { draft: '草稿', active: '已上线', archived: '已归档' };
let releases = [], active, editing, toastTimeout;
let revision = 0;

function el(tag, text = '', className = '') {
  const node = document.createElement(tag);
  node.textContent = text;
  if (className) node.className = className;
  return node;
}

function icon(id) {
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  const use = document.createElementNS(svg.namespaceURI, 'use');
  svg.setAttribute('aria-hidden', 'true');
  use.setAttribute('href', '#' + id);
  svg.append(use);
  return svg;
}

function button(label, click, symbol, release) {
  const b = el('button', label);
  b.type = 'button';
  if (symbol) b.prepend(icon(symbol));
  if (release) b.setAttribute('aria-label', label + ' ' + release.version + ' 构建 ' + release.versionCode);
  b.onclick = click;
  return b;
}

function show(view) {
  for (const panel of [login, desk, outage, $('#pending')]) panel.hidden = panel !== view;
  $('#mast').hidden = view !== desk;
  (view === desk ? $('.spotlight') : $('#login .sky')).append($('.scene'));
  document.title = (view === login ? '登录' : '版本管理') + ' · 小习惯';
}

function notice(text) {
  clearTimeout(toastTimeout);
  $('#toast').textContent = text;
  toastTimeout = setTimeout(() => { $('#toast').textContent = ''; }, 3400);
}

function error(scope, message = '') {
  scope.querySelector('.error').textContent = message;
}

function signOut(message) {
  revision++;
  $('#toast').textContent = '';
  for (const dialog of document.querySelectorAll('dialog[open]')) dialog.close();
  auth.reset();
  mask(true);
  draft.reset();
  $('#filename').textContent = '';
  $('#editor-title').textContent = '';
  releases = [];
  active = editing = undefined;
  filter.value = '';
  $('tbody').replaceChildren();
  $('#quick').replaceChildren();
  $('#detail dl').replaceChildren();
  $('#detail .controls').replaceChildren($('#detail [data-dismiss]'));
  for (const id of ['#description', '#name', '#current', '#summary', '#consequence', '#question']) $(id).textContent = '';
  $('#proceed').onclick = null;
  show(login);
  error(auth, message);
}

async function api(path, method = 'GET', data) {
  const response = await fetch('/api/admin/' + path, {
    method, cache: 'no-store',
    headers: { ...requested, 'Content-Type': 'application/json' },
    body: data === undefined ? undefined : JSON.stringify(data),
  }).catch(() => { throw new Error('连接失败，请检查网络后重试。'); });
  if (response.status === 401 && path !== 'login') {
    signOut(desk.hidden ? '' : '登录已过期，请重新输入密钥。');
    return;
  }
  const result = response.status === 204 ? {} : await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(result.error || '操作失败，请稍后重试。');
  return result;
}

async function refresh() {
  const requestedRevision = ++revision;
  $('#refresh').disabled = true;
  try {
    const result = await api('releases');
    if (!result || requestedRevision !== revision) return;
    if (!Array.isArray(result.releases)) throw new Error('无法读取版本列表。');
    releases = result.releases.sort((a, b) => b.versionCode - a.versionCode);
    active = releases.find(r => r.status === 'active');
    show(desk);
    error(desk);
    overview();
    historyRows();
  } catch (err) {
    if (requestedRevision !== revision) return;
    if (desk.hidden) show(outage);
    error(desk.hidden ? outage : desk, err.message);
  } finally {
    if (requestedRevision === revision) $('#refresh').disabled = false;
  }
}

function mask(masked) {
  $('#secret').type = masked ? 'password' : 'text';
  $('#reveal').setAttribute('aria-pressed', String(!masked));
  $('#reveal').replaceChildren(icon(masked ? 'eye' : 'closed'));
}

$('#reveal').onclick = () => mask($('#secret').type === 'text');
$('#retry').onclick = $('#refresh').onclick = refresh;
$('#logout').onclick = async () => {
  try {
    await api('logout', 'POST', {});
    signOut('');
  } catch (err) { error(desk, err.message); }
};
auth.onsubmit = async event => {
  event.preventDefault();
  const submit = event.submitter || $('#auth [type=submit]');
  submit.disabled = true;
  error(auth);
  try {
    await api('login', 'POST', { key: $('#secret').value.trim() });
    auth.reset();
    mask(true);
    await refresh();
    if (!login.hidden) error(auth, '浏览器没有保留登录状态，请允许本站使用 Cookie。');
  } catch (err) {
    error(auth, err.message);
    $('#secret').select();
  } finally { submit.disabled = false; }
};

const formatter = new Intl.DateTimeFormat('zh-CN', {
  year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
});
const stamp = date => formatter.format(new Date(date));
const bytes = r => r.size ? (r.size / 1048576).toFixed(1) + ' MiB' : '待上传';
const path = r => 'releases/' + encodeURIComponent(r.id);
const hasFile = r => r.size > 0 && r.downloadUrl;
function download(r) {
  const a = el('a', '下载 APK');
  a.prepend(icon('download'));
  a.href = r.downloadUrl;
  a.download = '';
  a.setAttribute('aria-label', '下载 APK ' + r.version);
  return a;
}

function overview() {
  const actions = $('#quick');
  actions.replaceChildren();
  if (active) {
    $('#current').textContent = '当前版本 ' + active.version;
    $('#summary').textContent = '构建 ' + active.versionCode + ' · ' + bytes(active) + ' · ' + stamp(active.publishedAt);
    if (hasFile(active)) actions.append(download(active), button('复制下载链接', async () => {
      try {
        await navigator.clipboard.writeText(active.downloadUrl);
        notice('已复制下载链接');
      } catch {
        window.prompt('请手动复制下载链接', active.downloadUrl);
      }
    }, 'copy'));
  } else {
    const next = releases.find(r => r.status === 'draft') || releases[0];
    $('#current').textContent = '暂无线上版本';
    $('#summary').textContent = next
      ? '发布后即可在应用内检查更新。'
      : '先新建版本，再上传 APK 并发布。';
    if (next) actions.append(nextStep(next, true));
  }
}

function nextStep(r, prominent = false) {
  if (r.status === 'draft' && !hasFile(r)) {
    return button(prominent ? '上传 ' + r.version + ' 安装包' : '上传', () => openEditor(r), prominent ? 'upload' : null, r);
  }
  const action = r.status === 'active' ? '撤回' : r.status === 'archived' ? '恢复发布' : '发布';
  return button(action + (prominent ? ' ' + r.version : ''), () => ask(r, action), null, r);
}

function historyRows() {
  const term = filter.value.trim().toLowerCase();
  const list = releases.filter(r => [r.version, r.versionCode, r.notes, labels[r.status]]
    .some(value => String(value).toLowerCase().includes(term)));
  $('#count').textContent = list.length;
  const body = $('tbody');
  body.replaceChildren();
  for (const r of list) {
    const row = el('tr');
    const title = el('th', r.version);
    title.scope = 'row';
    title.append(el('span', '构建 ' + r.versionCode));
    const status = el('td'), notes = el('td'), created = el('td'), controls = el('td');
    status.append(el('span', labels[r.status], 'status ' + r.status));
    notes.append(el('span', r.notes, 'excerpt'));
    const time = el('time', stamp(r.createdAt));
    time.dateTime = r.createdAt;
    created.append(time);
    const actions = el('div', '', 'actions');
    actions.append(button('详情', () => showDetails(r), null, r), nextStep(r));
    controls.append(actions);
    row.append(title, status, notes, el('td', bytes(r)), created, controls);
    body.append(row);
  }
  $('#empty').hidden = Boolean(list.length);
  $('#empty').textContent = term ? '没有匹配的版本' : '还没有版本记录';
}
filter.oninput = historyRows;

function showDetails(r) {
  $('#name').textContent = '版本 ' + r.version;
  $('#description').textContent = r.notes;
  const list = $('#detail dl');
  list.replaceChildren();
  for (const [key, value] of [
    ['构建号', r.versionCode], ['状态', labels[r.status]], ['创建时间', stamp(r.createdAt)],
    ['发布时间', r.publishedAt && stamp(r.publishedAt)], ['安装包', bytes(r)], ['SHA-256', r.sha256],
  ]) if (value) list.append(el('dt', key), el('dd', value));
  const controls = $('#detail .controls');
  controls.replaceChildren(controls.querySelector('[data-dismiss]'));
  if (r.status === 'draft') {
    const remove = button('删除草稿', () => ask(r, '删除草稿'));
    remove.className = 'danger';
    controls.prepend(remove);
  }
  if (hasFile(r)) controls.prepend(download(r));
  detail.showModal();
}

function ask(r, action) {
  const remove = action === '删除草稿', withdraw = action === '撤回';
  const proceed = $('#proceed');
  const currentId = active?.id ?? null;
  $('#question').textContent = action + ' ' + r.version + '（构建 ' + r.versionCode + '）？';
  $('#consequence').textContent = remove
    ? '草稿和已上传的安装包将永久删除。'
    : withdraw
      ? '更新通道将暂停提供这个版本。已经安装它的用户不受影响。'
      : '请确认新旧安装包使用同一签名证书。' +
        (active ? '当前线上版本 ' + active.version + ' 将归档。' : '') +
        '构建号低于 ' + r.versionCode + ' 的用户可以获取此版本。已安装更高版本的设备不会降级。';
  error(confirm);
  proceed.classList.toggle('danger', remove || withdraw);
  proceed.textContent = '确认' + action;
  proceed.onclick = async () => {
    busy(confirm, true);
    error(confirm);
    try {
      const result = remove ? await api(path(r), 'DELETE', {})
        : await api(path(r) + (withdraw ? '/withdraw' : '/publish'), 'POST', { currentId });
      if (!result) return;
      confirm.close();
      detail.close();
      filter.value = '';
      await refresh();
      notice(action + '成功');
    } catch (err) { error(confirm, err.message); }
    finally { busy(confirm, false); }
  };
  confirm.showModal();
}

function busy(dialog, state) {
  dialog.oncancel = state ? e => e.preventDefault() : null;
  for (const control of dialog.querySelectorAll('input,textarea,button')) control.disabled = state;
}

function openEditor(release) {
  editing = release;
  draft.reset();
  uploaded(0);
  $('#uploading').hidden = true;
  error(draft);
  $('#editor-title').textContent = release ? '上传 ' + release.version + ' 安装包' : '新建版本';
  $('#fields').hidden = $('#optional').hidden = apk.required = Boolean(release);
  for (const field of $('#fields').querySelectorAll('input,textarea')) field.required = !release;
  if (!release) $('#code').value = (releases[0]?.versionCode ?? 0) + 1;
  updateFile();
  if (!editor.open) editor.showModal();
}
$('#create').onclick = () => openEditor();

function updateFile() {
  const file = apk.files[0];
  $('#filename').textContent = file?.name || '选择 APK 文件';
  $('#draft [type=submit]').textContent = editing ? '上传安装包' : file ? '保存并上传' : '保存草稿';
  apk.setCustomValidity(!file ? '' : !/\.apk$/i.test(file.name) || file.size === 0
    ? '请选择有效的 APK 文件。' : file.size > 64 * 1048576 ? 'APK 不能超过 64 MiB。' : '');
  if (file && !apk.validity.valid) apk.reportValidity();
}
apk.onchange = updateFile;

function uploaded(value) {
  $('#uploading progress').value = value;
  $('#uploading span').textContent = value === 100 ? '正在校验' : value + '%';
}

function upload(release, file) {
  $('#uploading').hidden = false;
  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open('PUT', '/api/admin/' + path(release) + '/apk');
    xhr.responseType = 'json';
    xhr.timeout = 300000;
    xhr.setRequestHeader('Content-Type', 'application/octet-stream');
    xhr.setRequestHeader('X-Requested-With', requested['X-Requested-With']);
    xhr.upload.onprogress = e => uploaded(Math.round(e.loaded / file.size * 100));
    xhr.ontimeout = xhr.onerror = () => reject(new Error('上传中断，请刷新后检查安装包状态。'));
    xhr.onload = () => {
      if (xhr.status === 401) signOut('登录已过期，请重新输入密钥。');
      if (xhr.status >= 200 && xhr.status < 300 && xhr.response?.release) resolve();
      else reject(new Error(xhr.response?.error || '上传失败，请检查文件并重试。'));
    };
    xhr.send(file);
  });
}

draft.onsubmit = async event => {
  event.preventDefault();
  const file = apk.files[0];
  error(draft);
  busy(editor, true);
  try {
    if (!editing) {
      const result = await api('releases', 'POST', {
        version: $('#version').value.trim(), versionCode: Number($('#code').value), notes: $('#notes').value.trim(),
      });
      if (!result) return;
      editing = result.release;
    }
    if (file) await upload(editing, file);
    editor.close();
    filter.value = '';
    await refresh();
    notice(file ? '安装包已上传，等待发布' : '草稿已保存');
  } catch (err) {
    if (editing) {
      const saved = editing;
      await refresh();
      if (!editor.open) return;
      if (releases.some(r => r.id === saved.id && hasFile(r))) {
        editor.close();
        notice('安装包已上传，请核对文件摘要。');
        return;
      }
      openEditor(saved);
      error(draft, '草稿已保存。' + err.message);
    } else error(draft, err.message);
  } finally { busy(editor, false); }
};

for (const b of document.querySelectorAll('[data-dismiss]')) b.onclick = () => b.closest('dialog').close();
document.addEventListener('invalid', e => {
  const field = e.target;
  if (field.form.querySelector(':invalid') !== field) return;
  field.setAttribute('aria-invalid', 'true');
  const message = field === $('#version') && field.validity.patternMismatch
    ? '版本号应为三段数字，例如 1.0.1。' : field.validationMessage;
  error(field.form, message);
}, true);
document.addEventListener('input', e => {
  if (!e.target.form) return;
  e.target.removeAttribute('aria-invalid');
  error(e.target.form);
});
document.addEventListener('reset', e => {
  for (const field of e.target.querySelectorAll('[aria-invalid]')) field.removeAttribute('aria-invalid');
});
refresh();
