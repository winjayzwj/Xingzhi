const $ = selector => document.querySelector(selector);
const login = $('#login'), desk = $('#desk'), outage = $('#outage');
const auth = $('#auth'), editor = $('#editor'), detail = $('#detail'), confirm = $('#confirm');
const draft = $('#draft'), apk = $('#apk'), filter = $('#filter');
const settings = $('#settings-dialog'), settingsForm = $('#settings-form');
const github = $('#github'), githubForm = $('#github-form');
const pull = $('#pull'), repository = $('#repository'), autoSync = $('#auto-sync');
const pulling = new Set();
const requested = { 'X-Requested-With': 'SmallHabits' };
const labels = { draft: '草稿', active: '已上线', archived: '已归档' };
const platforms = { android: 'Android', ios: 'iOS', macos: 'macOS', windows: 'Windows', linux: 'Linux', web: 'Web', other: '其他' };
const lastPlatform = new Map();
const product = a => a.productId || a.slug;
const members = () => apps.filter(a => product(a) === product(app));
const targetName = () => app.name + ' · ' + platforms[app.platform];
const android = () => app.platform === 'android';
const endpoint = suffix => 'apps/' + encodeURIComponent(app.slug) + suffix;
let releases = [], active, editing, toastTimeout;
let apps = [], app, controller, githubReleases = [], publicListing = false;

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

function artwork(group) {
  if (group.some(a => a.slug === 'xiaoxiguan')) return $('#panda');
  if (group.some(a => a.repo?.toLowerCase() === 'winjayzwj/yg-vpn' ||
      ['yg-vpn-macos', 'yg-vpn-windows'].includes(a.slug))) return $('#yg');
  return $('svg.feature');
}

function show(view) {
  for (const panel of [login, desk, outage, $('#pending')]) panel.hidden = panel !== view;
  $('#mast').hidden = view !== desk;
  (view === desk ? $('.spotlight') : $('#login .sky')).append($('.scene'));
  document.title = (view === desk ? targetName() : view === login ? '登录' : '管理') + ' · 版本中心';
  const feature = artwork(view === desk ? members() : []);
  for (const node of document.querySelectorAll('.scene .feature')) node.toggleAttribute('hidden', node !== feature);
}

function notice(text) {
  clearTimeout(toastTimeout);
  $('#toast').textContent = text;
  toastTimeout = setTimeout(() => { $('#toast').textContent = ''; }, 3400);
}

function error(scope, message = '') {
  scope.querySelector('.error').textContent = message;
}

function clearApp() {
  $('#toast').textContent = '';
  for (const dialog of document.querySelectorAll('dialog[open]')) dialog.close();
  settingsForm.dataset.product = '';
  slug.defaultValue = '';
  settingsForm.reset();
  resetGithub();
  draft.reset();
  $('#filename').textContent = '';
  $('#editor-title').textContent = '';
  releases = [];
  active = editing = undefined;
  filter.value = '';
  $('tbody').replaceChildren();
  $('#quick').replaceChildren();
  $('#platforms').replaceChildren();
  $('#app-name').replaceChildren();
  $('#repo span').textContent = '';
  $('#sync-result').textContent = $('#sync-time').textContent = '';
  $('#repo').removeAttribute('href');
  $('#latest').removeAttribute('href');
  $('#detail dl').replaceChildren();
  $('#detail .controls').replaceChildren($('#detail [data-dismiss]'));
  for (const id of ['#description', '#name', '#current', '#summary', '#consequence', '#question']) $(id).textContent = '';
  $('#proceed').onclick = null;
}

function signOut(message) {
  controller?.abort();
  auth.reset();
  mask(true);
  clearApp();
  apps = [];
  $('#apps').replaceChildren();
  lastPlatform.clear();
  app = undefined;
  show(login);
  error(auth, message);
}

// Bind a decision to the configuration that was visible when it was made.
function openDialog(dialog) {
  if (desk.inert || desk.hidden) return;
  dialog.dataset.revision = app.revision;
  dialog.showModal();
}

function writeRevision() {
  if (desk.inert || !app?.revision ||
      [...document.querySelectorAll('dialog[open]')].some(d => d.dataset.revision !== app.revision)) {
    throw new Error('应用配置已变更，请刷新后重试。');
  }
  return app.revision;
}

async function api(path, method = 'GET', data, signal) {
  const scoped = method !== 'GET' && path.startsWith('apps/');
  const headers = { ...requested, 'Content-Type': 'application/json' };
  if (scoped) headers['X-App-Revision'] = writeRevision();
  const response = await fetch('/api/admin/' + path, {
    method, signal, headers, cache: 'no-store',
    body: data === undefined ? undefined : JSON.stringify(data),
  }).catch(() => { throw new Error('连接失败，请检查网络后重试。'); });
  if (signal?.aborted) return;
  if (response.status === 401 && path !== 'login') {
    signOut(desk.hidden ? '' : '登录已过期，请重新输入密钥。');
    return;
  }
  const result = response.status === 204 ? {} : await response.json().catch(() => ({}));
  if (!response.ok) {
    if (scoped && headers['X-App-Revision'] === app?.revision && !desk.inert &&
        [404, 409].includes(response.status)) await refresh();
    const err = new Error(result.error || '操作失败，请稍后重试。');
    err.status = response.status;
    throw err;
  }
  return result;
}

async function refresh(slug = app?.slug, reloadApps = false) {
  controller?.abort();
  controller = new AbortController();
  const { signal } = controller;
  const switching = app?.slug !== slug || !app;
  if (switching && desk.hidden) show($('#pending'));
  desk.setAttribute('aria-busy', 'true');
  desk.inert = $('#mast').inert = $('#refresh').disabled = true;
  try {
    let catalogApps = apps;
    if (!apps.length || reloadApps) {
      const catalog = await api('apps', 'GET', undefined, signal);
      if (!catalog || signal.aborted) return;
      if (!catalog.apps?.length) throw new Error('未找到应用，请检查版本中心配置。');
      catalogApps = catalog.apps;
    }
    const selected = catalogApps.find(a => a.slug === slug) || catalogApps.find(a => a.slug === 'xiaoxiguan') || catalogApps[0];
    const result = await api('apps/' + encodeURIComponent(selected.slug) + '/releases', 'GET', undefined, signal);
    if (!result || signal.aborted) return;
    if (!Array.isArray(result.releases) || result.app?.slug !== selected.slug ||
        typeof result.app.revision !== 'string' || !result.app.revision) throw new Error('无法读取应用配置和版本列表。');
    if (!reloadApps && selected.revision !== result.app.revision) {
      await refresh(selected.slug, true);
      return;
    }
    if (switching || app.revision !== result.app.revision) {
      clearApp();
      if (!switching) notice('应用配置已变更，请核对后重新操作。');
    }
    apps = catalogApps;
    app = result.app;
    apps[apps.indexOf(selected)] = app;
    releases = result.releases.sort((a, b) => b.versionCode - a.versionCode);
    active = releases.find(r => r.status === 'active');
    show(desk);
    error(desk);
    renderApps();
    overview();
    historyRows();
  } catch (err) {
    if (signal.aborted) return;
    if (!reloadApps && err.status === 404) {
      await refresh('xiaoxiguan', true);
      notice('应用已被删除，已重新加载应用列表。');
      return;
    }
    if (desk.hidden) show(outage);
    error(desk.hidden ? outage : desk, err.message);
  } finally {
    if (!signal.aborted) {
      desk.inert = $('#mast').inert = $('#refresh').disabled = false;
      desk.removeAttribute('aria-busy');
    }
  }
}

function mask(masked) {
  $('#secret').type = masked ? 'password' : 'text';
  $('#reveal').setAttribute('aria-pressed', String(!masked));
  $('#reveal').replaceChildren(icon(masked ? 'eye' : 'closed'));
}

$('#reveal').onclick = () => mask($('#secret').type === 'text');
$('#retry').onclick = () => refresh(undefined, true);
$('#refresh').onclick = () => refresh(app.slug, true);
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
    await refresh(undefined, true);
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

function platformMark(key) {
  const mark = icon('os-' + key);
  mark.classList.add('platform-mark');
  return mark;
}

async function choose(entry, event) {
  if (entry.slug === app.slug) return;
  const source = event.currentTarget.parentElement;
  await refresh(entry.slug);
  if (desk.hidden || desk.inert) return;
  const next = source.querySelector('[aria-current], [aria-pressed=true]');
  if (event.detail === 0) next?.focus({ preventScroll: true });
  next?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
}

function renderApps() {
  const groups = new Map(), names = new Set(), duplicates = new Set();
  for (const entry of apps) {
    const id = product(entry);
    if (!groups.has(id)) {
      if (names.has(entry.name)) duplicates.add(entry.name);
      names.add(entry.name);
      groups.set(id, []);
    }
    groups.get(id).push(entry);
  }
  lastPlatform.set(product(app), app.slug);
  const links = [];
  for (const [id, group] of groups) {
    const entry = group.find(a => a.slug === lastPlatform.get(id)) || group[0];
    const link = button('', event => choose(entry, event));
    if (id === product(app)) link.setAttribute('aria-current', 'page');
    const badge = el('span', '', 'app-icon');
    const art = artwork(group);
    if (art instanceof HTMLImageElement) {
      const image = el('img');
      image.src = art.src;
      image.alt = '';
      badge.classList.add(art.id);
      badge.append(image);
    } else badge.append(platformMark(group.length === 1 ? entry.platform : 'other'));
    const name = el('span', entry.name, 'product-name');
    if (duplicates.has(entry.name)) name.append(el('small', group[0].slug));
    link.title = group.map(a => platforms[a.platform]).join('、');
    link.setAttribute('aria-label', name.textContent + ' · ' + link.title);
    if (art instanceof HTMLImageElement || group.length > 1) {
      const marks = el('span', '', 'platform-marks');
      for (const a of group) marks.append(platformMark(a.platform));
      name.append(marks);
    }
    link.append(badge, name);
    links.push(link);
  }
  $('#apps').replaceChildren(...links);
  const group = groups.get(product(app));
  $('#app-name').textContent = app.name;
  $('#platforms').replaceChildren(...group.map(entry => {
    const toggle = button(platforms[entry.platform], event => choose(entry, event));
    toggle.prepend(platformMark(entry.platform));
    toggle.setAttribute('aria-pressed', String(entry.slug === app.slug));
    return toggle;
  }));
  $('#add-platform').hidden = group.length >= Object.keys(platforms).length;
  $('#latest').href = app.latestUrl;
  $('#repo').hidden = $('#sync-summary').hidden = !app.repo;
  $('#no-repo').hidden = Boolean(app.repo);
  pull.setAttribute('aria-describedby', app.repo ? 'sync-summary' : 'no-repo');
  pull.setAttribute('aria-haspopup', app.repo ? 'false' : 'dialog');
  if (app.repo) {
    $('#repo span').textContent = app.repo;
    $('#repo').href = 'https://github.com/' + app.repo;
  }
  renderSync();
  $('#source').textContent = android() ? '安装包' : '来源';
}

function renderSync() {
  const pending = pulling.has(app.revision);
  pull.setAttribute('aria-disabled', String(pending));
  pull.setAttribute('aria-busy', String(pending));
  pull.querySelector('span').textContent = pending ? '拉取中…' : '拉取更新';
  if (!app.repo) return;
  const { sync } = app;
  $('#sync-mode').textContent = app.autoSync ? '每小时自动拉取' : '自动拉取已关闭';
  const time = $('#sync-time');
  time.hidden = !sync?.checkedAt;
  if (!time.hidden) {
    time.dateTime = sync.checkedAt;
    time.textContent = '上次检查 ' + stamp(sync.checkedAt);
  }
  const result = $('#sync-result');
  result.dataset.state = sync?.status || '';
  const message = sync?.message || '尚未检查';
  if (result.textContent !== message) result.textContent = message;
}

function ensureRepo() {
  if (app.repo) return true;
  openSettings(false);
  repository.focus();
  error(settings, '请先填写并保存 GitHub 仓库。');
  return false;
}

pull.addEventListener('click', async () => {
  const { revision } = app;
  if (pulling.has(revision) || !ensureRepo()) return;
  pulling.add(revision);
  renderSync();
  try {
    const result = await api(endpoint('/sync'), 'POST', {});
    if (!result || app?.revision !== revision || desk.inert) return;
    if (result.sync?.message && result.sync.message === app.sync?.message) notice(result.sync.message);
    app.sync = result.sync;
    if (result.release) filter.value = '';
    const focused = document.activeElement === pull;
    await refresh();
    if (focused && app?.revision === revision && !desk.inert && document.activeElement === document.body) pull.focus();
  } catch (err) {
    if (app?.revision === revision) app.sync = {status:'error', message:err.message};
  } finally {
    pulling.delete(revision);
    if (app?.revision === revision) renderSync();
  }
});

const platform = $('#platform'), slug = $('#slug'), displayName = $('#display-name');
function suggestSlug() {
  const base = app.slug.replace(new RegExp('-' + app.platform + '$'), '');
  for (let n = 1; ; n++) {
    const suffix = '-' + platform.value + (n === 1 ? '' : '-' + n);
    const value = base.slice(0, 40 - suffix.length).replace(/-+$/, '') + suffix;
    if (!apps.some(a => a.slug === value)) return value;
  }
}
platform.onchange = () => {
  $('#package-hint').hidden = $('#package-name').required = platform.value === 'android';
  if (settingsForm.dataset.product && (!slug.value || slug.value === slug.defaultValue)) {
    slug.defaultValue = slug.value = suggestSlug();
  }
};

repository.oninput = () => { $('#sync-option').hidden = !repository.value.trim(); };

function openSettings(create, addingPlatform = false) {
  slug.defaultValue = '';
  settingsForm.reset();
  error(settings);
  const group = members();
  settingsForm.dataset.product = addingPlatform ? app.productId : '';
  platform.replaceChildren(...Object.entries(platforms)
    .filter(([key]) => !addingPlatform || !group.some(a => a.platform === key))
    .map(([key, label]) => new Option(label, key)));
  displayName.readOnly = addingPlatform;
  $('#name-hint').hidden = create || group.length < 2;
  if (addingPlatform) {
    displayName.value = app.name;
    repository.value = app.repo;
  }
  if (!create) {
    for (const field of settingsForm.querySelectorAll('[name]')) field.value = app[field.name] || '';
  }
  autoSync.checked = create || !app.repo || app.autoSync !== false;
  repository.oninput();
  $('#app-title').textContent = addingPlatform ? '添加平台' : create ? '添加应用' : '应用设置 · ' + platforms[app.platform];
  $('#settings-form [type=submit]').textContent = create ? '添加' : '保存';
  slug.readOnly = platform.disabled = $('#slug-hint').hidden = !create;
  $('#delete-app').textContent = group.length > 1 ? '删除平台' : '删除应用';
  $('#package-name').readOnly = !create && (app.slug === 'xiaoxiguan' || releases.some(r => r.size > 0));
  $('#delete-app').hidden = create || app.slug === 'xiaoxiguan' || releases.length > 0;
  platform.onchange();
  openDialog(settings);
  if (addingPlatform && settings.open) platform.focus();
}
$('#settings-btn').onclick = () => openSettings(false);
$('#add').onclick = () => openSettings(true);
$('#add-platform').onclick = () => openSettings(true, true);
settingsForm.onsubmit = async event => {
  event.preventDefault();
  const create = !$('#slug').readOnly;
  const data = Object.fromEntries([...settingsForm.querySelectorAll('[name]')].map(field => [field.name, field.value.trim()]));
  if (settingsForm.dataset.product) data.productId = settingsForm.dataset.product;
  data.autoSync = Boolean(data.repo) && autoSync.checked;
  busy(settings, true);
  error(settings);
  try {
    const result = await api(create ? 'apps' : endpoint(''), create ? 'POST' : 'PUT', data);
    if (!result) return;
    settings.close();
    await refresh(result.app.slug, true);
    notice(data.productId ? '已添加 ' + platforms[data.platform] : create ? '已添加应用' : '应用设置已保存');
  } catch (err) { error(settings, err.message); }
  finally { busy(settings, false); $('#platform').disabled = !create; }
};
$('#delete-app').onclick = () => {
  const remaining = members().find(a => a.slug !== app.slug);
  $('#question').textContent = '删除「' + targetName() + '」？';
  $('#consequence').textContent = remaining ? '仅删除这个平台的配置和更新接口，其他平台不受影响。' : '将删除此应用的配置，原有更新接口将不可用。';
  const proceed = $('#proceed');
  proceed.textContent = '确认删除';
  proceed.classList.add('danger');
  error(confirm);
  proceed.onclick = async () => {
    busy(confirm, true);
    try {
      if (!await api(endpoint(''), 'DELETE', {})) return;
      confirm.close();
      settings.close();
      await refresh(remaining?.slug || 'xiaoxiguan', true);
      notice(remaining ? '平台已删除' : '应用已删除');
    } catch (err) { error(confirm, err.message); }
    finally { busy(confirm, false); }
  };
  openDialog(confirm);
};

// The browser uses its own anonymous GitHub quota. Never forward session
// headers, tokens or a URL taken from a release's metadata.
async function publicReleases(repo) {
  if (repo !== app.repo || !/^[a-z0-9][a-z0-9-]{0,38}\/(?!\.{1,2}$)[a-z0-9._-]{1,100}$/i.test(repo)) {
    throw new Error('仓库地址已变更，请刷新后重试。');
  }
  const request = new AbortController();
  const timeout = setTimeout(() => request.abort(), 20000);
  const invalid = new Error('GitHub 返回的版本信息无效，请稍后重试。');
  try {
    const response = await fetch('https://api.github.com/repos/' + repo + '/releases?per_page=20', {
      headers: { Accept: 'application/vnd.github+json' },
      credentials: 'omit', redirect: 'error', cache: 'no-store', referrerPolicy: 'no-referrer',
      signal: request.signal,
    });
    if (response.status === 403 || response.status === 429) {
      throw new Error('GitHub 限制了匿名请求，请稍后重试或填写只读令牌。');
    }
    if (response.status === 404) throw new Error('找不到公开仓库，请核对仓库地址。私有仓库需要只读令牌。');
    if (!response.ok || !response.body) throw new Error('GitHub 读取失败，请稍后重试。');
    const reader = response.body.getReader();
    const decoder = new TextDecoder();
    let length = 0, text = '';
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      length += value.byteLength;
      if (length > 4 * 1048576) {
        request.abort();
        throw invalid;
      }
      text += decoder.decode(value, { stream: true });
    }
    let rows;
    try { rows = JSON.parse(text + decoder.decode()); } catch { throw invalid; }
    if (!Array.isArray(rows)) throw invalid;
    const isId = value => Number.isSafeInteger(value) && value > 0;
    return rows.filter(row => row?.draft === false).slice(0, 20).map(row => {
      const tag = row.tag_name;
      if (!isId(row.id) || typeof tag !== 'string' || !tag || !Array.isArray(row.assets)) throw invalid;
      return {
        id: row.id, tag, name: typeof row.name === 'string' && row.name ? row.name : tag,
        notes: typeof row.body === 'string' ? row.body.trim().slice(0, 2000).replace(/[\ud800-\udbff]$/, '') : '',
        url: 'https://github.com/' + repo + '/releases/tag/' + encodeURIComponent(tag),
        assets: row.assets.filter(file => isId(file?.id) && typeof file.name === 'string' && /\.apk$/i.test(file.name)
          && (!file.state || file.state === 'uploaded') && Number.isSafeInteger(file.size))
          .map(({id, name, size, digest}) => ({id, name, size, digest: digest ?? null})),
      };
    });
  } catch (err) {
    if (err === invalid || err instanceof URIError) throw invalid;
    if (request.signal.aborted) throw new Error('连接 GitHub 超时，请稍后重试。');
    if (err instanceof TypeError) throw new Error('无法连接 GitHub，请检查网络或填写只读令牌。');
    throw err;
  } finally { clearTimeout(timeout); }
}

function resetGithub() {
  githubForm.reset();
  $('#token').value = '';
  $('#github-repo').textContent = '';
  $('#release').replaceChildren();
  $('#asset').replaceChildren();
  githubReleases = [];
  publicListing = false;
  $('#choices').hidden = true;
  $('#token-field').hidden = false;
  $('#github-state').textContent = '';
  $('#github-form [type=submit]').textContent = '读取版本';
  error(github);
}
github.onclose = resetGithub;
$('#from-github').onclick = () => {
  if (!ensureRepo()) return;
  resetGithub();
  $('#github-repo').textContent = app.repo + ' · ' + platforms[app.platform];
  openDialog(github);
};
$('#change-token').onclick = () => {
  resetGithub();
  $('#github-repo').textContent = app.repo + ' · ' + platforms[app.platform];
  $('#token').focus();
};
$('#release').onchange = () => {
  error(github);
  if (!android()) return;
  const release = githubReleases[$('#release').selectedIndex];
  const files = release.assets.filter(a => /\.apk$/i.test(a.name));
  $('#asset').replaceChildren(...files.map(a => new Option(a.name + ' · ' + bytes(a), a.id)));
  if (!files.length) error(github, '此版本没有 APK 文件，请选择其他版本。');
};
githubForm.onsubmit = async event => {
  event.preventDefault();
  const credentials = $('#token').value.trim() ? { token: $('#token').value.trim() } : {};
  const release = githubReleases[$('#release').selectedIndex];
  if (release && !android()) {
    openEditor();
    $('#version').value = release.tag.match(/\d+\.\d+\.\d+/)?.[0] || '';
    $('#notes').value = (release.notes || release.name || '').slice(0, $('#notes').maxLength);
    $('#external-url').value = release.url;
    github.close();
    return;
  }
  if (release && !$('#asset').value) return error(github, '此版本没有 APK 文件，请选择其他版本。');
  busy(github, true);
  error(github);
  $('#github-state').textContent = release ? '正在下载并校验 APK…' : '正在读取 GitHub Release…';
  try {
    if (!release) {
      const result = await api(endpoint('/github'), 'POST', credentials.token ? credentials : { viaBrowser: true });
      if (!result) return;
      publicListing = !credentials.token && !Array.isArray(result.releases) && Boolean(result.repo);
      githubReleases = publicListing ? await publicReleases(result.repo) : result.releases || [];
      if (!githubReleases.length) throw new Error('仓库中没有可导入的正式或预发布版本。');
      $('#release').replaceChildren(...githubReleases.map(r => new Option(r.name && r.name !== r.tag ? r.tag + ' · ' + r.name : r.tag, r.id)));
      $('#token-field').hidden = true;
      $('#choices').hidden = false;
      $('#apk-choices').hidden = !android();
      $('#github-form [type=submit]').textContent = android() ? '导入为草稿' : '填写版本';
      $('#release').onchange();
    } else {
      const assetId = Number($('#asset').value);
      const data = { releaseId: release.id, assetId, repo: app.repo };
      if (publicListing) {
        const { name, size, digest } = release.assets.find(a => a.id === assetId);
        if (digest !== null && (typeof digest !== 'string' || !/^sha256:[a-f0-9]{64}$/i.test(digest))) {
          throw new Error('GitHub 附件校验值无效。');
        }
        data.publicAsset = { tag: release.tag, name, size, digest, notes: release.notes };
      }
      const result = await api(endpoint('/import'), 'POST', publicListing ? data : { ...credentials, ...data });
      if (!result) return;
      github.close();
      filter.value = '';
      await refresh();
      notice('已导入 ' + result.release.version + ' 草稿');
    }
  } catch (err) { error(github, err.message); }
  finally {
    busy(github, false);
    $('#github-state').textContent = '';
    if (github.open && githubReleases.length) $('#release').focus();
  }
};

const bytes = r => !android() ? '外部链接' : r.size ? (r.size / 1048576).toFixed(1) + ' MiB' : '待上传';
const path = r => endpoint('/releases/') + encodeURIComponent(r.id);
const hasFile = r => r.downloadUrl && (!android() || r.size > 0);
function download(r) {
  const a = el('a', android() ? '下载 APK' : '访问链接');
  a.setAttribute('aria-label', a.textContent + ' ' + r.version);
  a.prepend(icon(android() ? 'download' : 'external'));
  a.href = r.downloadUrl;
  if (android()) a.download = '';
  else { a.target = '_blank'; a.rel = 'noopener noreferrer'; }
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
      : android() ? '先新建版本，再上传 APK 并发布。' : '新建版本并添加下载或商店链接。';
    if (next) actions.append(nextStep(next, true));
    else actions.append(button('新建首个版本', () => openEditor(), 'plus'));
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
  $('#name').textContent = targetName() + ' · ' + r.version;
  $('#description').textContent = r.notes;
  const list = $('#detail dl');
  list.replaceChildren();
  for (const [key, value] of [
    ['构建号', r.versionCode], ['状态', labels[r.status]], ['创建时间', stamp(r.createdAt)],
    ['发布时间', r.publishedAt && stamp(r.publishedAt)], android() ? ['安装包', bytes(r)] : ['链接', r.downloadUrl], ['SHA-256', r.sha256],
  ]) if (value) list.append(el('dt', key), el('dd', value));
  const controls = $('#detail .controls');
  controls.replaceChildren(controls.querySelector('[data-dismiss]'));
  if (r.status === 'draft') {
    const remove = button('删除草稿', () => ask(r, '删除草稿'));
    remove.className = 'danger';
    controls.prepend(remove);
  }
  if (hasFile(r)) controls.prepend(download(r));
  openDialog(detail);
}

function ask(r, action) {
  const remove = action === '删除草稿', withdraw = action === '撤回';
  const proceed = $('#proceed');
  const currentId = active?.id ?? null;
  $('#question').textContent = action + '「' + targetName() + '」' + r.version + '（构建 ' + r.versionCode + '）？';
  $('#consequence').textContent = remove
    ? android() ? '草稿和已上传的安装包将永久删除。' : '将永久删除此版本的草稿。'
    : withdraw
      ? '更新通道将暂停提供这个版本。已经安装它的用户不受影响。'
      : (android() ? '请确认新旧安装包使用同一签名证书。' : '请确认下载或商店链接可以公开访问。') +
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
  openDialog(confirm);
}

function busy(dialog, state) {
  dialog.oncancel = state ? e => e.preventDefault() : null;
  for (const control of dialog.querySelectorAll('input,textarea,button,select')) control.disabled = state;
}

function openEditor(release) {
  editing = release;
  draft.reset();
  uploaded(0);
  $('#uploading').hidden = true;
  error(draft);
  $('#editor-title').textContent = release ? '上传 ' + release.version + ' 安装包' : '新建版本 · ' + platforms[app.platform];
  $('#fields').hidden = $('#optional').hidden = apk.required = Boolean(release);
  for (const field of $('#fields').querySelectorAll('input,textarea')) field.required = !release;
  $('#file-field').hidden = $('#external-url').required = !android();
  $('#external-field').hidden = android();
  if (!release) $('#code').value = (releases[0]?.versionCode ?? 0) + 1;
  updateFile();
  if (!editor.open) openDialog(editor);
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
    xhr.setRequestHeader('X-App-Revision', writeRevision());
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
      const result = await api(endpoint('/releases'), 'POST', {
        version: $('#version').value.trim(), versionCode: Number($('#code').value), notes: $('#notes').value.trim(),
        ...(!android() && { externalUrl: $('#external-url').value.trim() }),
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
    ? '版本号应为三段数字，例如 1.0.1。' : field === $('#slug') && field.validity.patternMismatch
    ? '标识需为 2 到 40 个字符，以小写字母开头，不能以短横线结尾。' : field.validationMessage;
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
