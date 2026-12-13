import { Buffer } from 'node:buffer';

const MB = 1024 * 1024;
const CDN = new Set(['release-assets.githubusercontent.com', 'objects.githubusercontent.com',
  'github-releases.githubusercontent.com']);
const invalid = 'GitHub 返回的版本信息无效，请稍后重试';
const interrupted = 'GitHub 下载中断或文件大小不符，请重新导入';
const isId = value => Number.isSafeInteger(value) && value > 0;

export class GitHubError extends Error {
  constructor(status, message) {
    super(message);
    this.name = 'GitHubError';
    this.status = status;
  }
}

export function normalizeRepo(input) {
  if (input == null) return '';
  if (typeof input === 'string') {
    const value = input.trim();
    if (!value) return '';
    // Match the original path, before a URL parser can normalize dot segments.
    const match = /^(?:https:\/\/github\.com\/)?([a-z0-9][a-z0-9-]{0,38})\/([a-z0-9._-]{1,104})\/?$/i.exec(value);
    if (match) {
      const owner = match[1], repo = match[2].replace(/\.git$/i, '');
      if (!owner.endsWith('-') && !owner.includes('--') && repo.length <= 100 &&
          repo && !/^\.{1,2}$|\.git$/i.test(repo)) return owner + '/' + repo;
    }
  }
  throw new GitHubError(400, '请填写 owner/repo 或完整的 GitHub 仓库地址');
}

function api(repo, token) {
  if (!repo) throw new GitHubError(400, '请先设置 GitHub 仓库');
  if (token != null && (typeof token !== 'string' || !/^[a-zA-Z0-9._-]{0,512}$/.test(token))) {
    throw new GitHubError(400, 'GitHub 令牌格式有误');
  }
  return (path, binary = false) => request('https://api.github.com/repos/' + repo + '/releases' + path, {
    'User-Agent': 'Xingzhi-Updates',
    'X-GitHub-Api-Version': '2026-03-10',
    'Accept': binary ? 'application/octet-stream' : 'application/vnd.github+json',
    ...(token ? { Authorization: 'Bearer ' + token } : {}),
  }, binary);
}

async function request(url, headers, binary, method='GET') {
  let res;
  try {
    res = await fetch(url, {
      method, headers, redirect: 'manual', cache: 'no-store', credentials: 'omit',
      signal: AbortSignal.timeout(binary && method==='GET' ? 120000 : 20000),
    });
  } catch {
    throw new GitHubError(502, '无法连接 GitHub，请稍后重试');
  }
  if (res.status === 200 && (res.body || method==='HEAD')) return res;
  await res.body?.cancel().catch(() => {});
  if (binary && [301, 302, 303, 307, 308].includes(res.status)) return res;
  if (res.status === 404) throw new GitHubError(404, '找不到仓库、版本或附件，请检查仓库地址和读取权限');
  if (res.status === 429 || res.headers.get('x-ratelimit-remaining') === '0') {
    throw new GitHubError(429, 'GitHub 请求次数已达上限，请稍后重试');
  }
  if (res.status === 401 || res.status === 403) {
    throw new GitHubError(403, '无法读取仓库，请检查 GitHub 令牌和仓库内容读取权限');
  }
  throw new GitHubError(502, 'GitHub 请求失败，请检查仓库地址或稍后重试');
}

async function metadata(res, html=false) {
  // Large asset lists and release notes must not exhaust a Worker isolate.
  try {
    const parts = [];
    let length = 0;
    for await (const chunk of res.body) {
      length += chunk.byteLength;
      if (length > 4 * MB) throw new Error();
      parts.push(chunk);
    }
    const value = Buffer.concat(parts).toString();
    return html ? value : JSON.parse(value);
  } catch {
    throw new GitHubError(502, invalid);
  }
}

function notes(row) {
  return typeof row.body === 'string' ? row.body.trim().slice(0, 2000).replace(/[\ud800-\udbff]$/, '') : '';
}
function isApk(file) {
  return isId(file?.id) && typeof file.name === 'string' && /\.apk$/i.test(file.name) &&
    (!file.state || file.state === 'uploaded') && Number.isSafeInteger(file.size);
}

async function* releaseRows(repo, token) {
  const get = api(repo, token);
  for (let page = 1; page <= 10; page++) {
    const res = await get('?per_page=20&page=' + page);
    const rows = await metadata(res);
    if (!Array.isArray(rows)) throw new GitHubError(502, invalid);
    for (const row of rows) {
      if (row?.draft !== false) continue;
      const tag = row.tag_name;
      if (!isId(row.id) || typeof tag !== 'string' || !tag || !Array.isArray(row.assets)) {
        throw new GitHubError(502, invalid);
      }
      let url;
      try {
        url = 'https://github.com/' + repo + '/releases/tag/' + encodeURIComponent(tag);
      } catch { throw new GitHubError(502, invalid); }
      yield {row,tag,url};
    }
    // Never follow a Link URL with the caller's token. Build the next API URL.
    if (!/rel="next"/.test(res.headers.get('Link') || '')) break;
  }
}

export async function listReleases(repo, token) {
  const releases = [];
  for await (const {row,tag,url} of releaseRows(normalizeRepo(repo), token)) {
    releases.push({
      id: row.id, tag, name: typeof row.name === 'string' && row.name ? row.name : tag,
      notes: notes(row), url,
      assets: row.assets.filter(isApk).map(({id, name, size}) => ({id, name, size})),
    });
    if (releases.length === 20) break;
  }
  return releases;
}

// Use only an unambiguous APK. Never silently choose between two app flavors.
function selectApk(files) {
  const apks = files.filter(f => typeof f?.name === 'string' && /\.apk$/i.test(f.name));
  if (apks.length <= 1) return apks[0];
  for (const variant of [/(?:^|[._-])arm64(?:[._-])/i, /(?:^|[._-])universal(?:[._-])/i]) {
    const matches = apks.filter(f => variant.test(f.name));
    if (matches.length === 1) return matches[0];
    if (matches.length > 1) break;
  }
  throw new GitHubError(409, '此版本有多个 APK，请使用「从 GitHub 导入」选择附件');
}

function candidateAsset(repo, tag, file, description) {
  const {name,size,digest,browser_download_url:url} = file;
  if (!isApk(file) || file.state !== 'uploaded' || typeof digest !== 'string' ||
      !/^sha256:[a-f0-9]{64}$/i.test(digest)) {
    throw new GitHubError(409, 'GitHub 安装包未就绪或缺少有效的 SHA-256，请检查附件');
  }
  if (size < 1 || size > 64 * MB) throw new GitHubError(413, '安装包应大于 0 字节且不超过 64 MiB');
  // Only the trusted, numeric REST asset id is used for network requests.
  if (url !== undefined) {
    let matches = false;
    try {
      const parts = /^https:\/\/github\.com\/([^/]+\/[^/]+)\/releases\/download\/([^?#/]+)\/([^?#/]+)$/.exec(url);
      matches = parts && parts[1].toLowerCase() === repo.toLowerCase() &&
        decodeURIComponent(parts[2]) === tag && decodeURIComponent(parts[3]) === name;
    } catch {}
    if (!matches) throw new GitHubError(502, 'GitHub 下载地址与仓库或附件不符');
  }
  return {tag, name, size, digest, notes:description};
}

const webHeaders = {'User-Agent':'Xingzhi-Updates',Accept:'text/html'};
const readHtml = async url=>metadata(await request(url,webHeaders,false),true);
const limited = err=>err instanceof GitHubError && [429,403].includes(err.status);
function decoded(text) {
  try { return decodeURIComponent(text); }
  catch { throw new GitHubError(502,invalid); }
}
const segment = s => typeof s === 'string' && s.length <= 255 && s === s.trim() &&
  !s.startsWith('.') && !s.includes('..');
const safeTag = s => segment(s) && /^[\p{L}\p{M}\p{N}._+@-]+$/u.test(s) && !s.endsWith('.');
const safeApkName = s => segment(s) && /^[\p{L}\p{M}\p{N} ._+@()-]+\.apk$/iu.test(s);
const publicFileUrl = (repo,tag,name) => 'https://github.com/' + repo + '/releases/download/' +
  encodeURIComponent(tag) + '/' + encodeURIComponent(name);

// Only use public release headings and plain text. Never follow links from release notes.
async function publicRows(repo) {
  const html = await readHtml('https://github.com/'+repo+'/releases');
  const rows=[];
  const sections = html.split(/<section id="release-/i).slice(1,6);
  if (!sections.length) throw new GitHubError(502,'无法读取 GitHub 公开版本，请稍后重试');
  for (const section of sections) {
    const [heading,body] = section.split('data-test-selector="body-content"',2);
    if (/>\s*(?:Pre-release|Draft)\s*</i.test(heading)) continue;
    const match = /<a href="\/([^/]+\/[^/]+)\/releases\/tag\/([^/?#"]+)"/i.exec(heading);
    if (!match || match[1].toLowerCase() !== repo.toLowerCase()) continue;
    const tag = decoded(match[2]);
    if (!safeTag(tag)) continue;
    const text = body?.split('</div>',1)[0].replace(/^[^>]*>/,'').replace(/<\/(?:p|li|h[1-6])>|<br\s*\/?>/gi,'\n')
      .replace(/<[^>]*>/g,'').replaceAll('&lt;','<').replaceAll('&gt;','>').replaceAll('&quot;','"')
      .replaceAll('&#39;',"'").replaceAll('&amp;','&').trim();
    rows.push({tag,url:'https://github.com/'+repo+'/releases/tag/'+encodeURIComponent(tag),
      row:{body:text || 'GitHub 未提供更新说明，请核对发布内容。'}});
  }
  return rows;
}

async function publicAssets(repo,tag) {
  const html = await readHtml('https://github.com/'+repo+'/releases/expanded_assets/'+encodeURIComponent(tag));
  if (!/<ul\b/i.test(html)) throw new GitHubError(502,invalid);
  const files=[];
  for (const item of html.split(/<li\b/i).slice(1)) {
    const link = /<a href="\/([^/]+\/[^/]+)\/releases\/download\/([^/?#"]+)\/([^/?#"]+)"/i.exec(item);
    if (!link) continue;
    if (link[1].toLowerCase() !== repo.toLowerCase() || decoded(link[2])!==tag) throw new GitHubError(502,invalid);
    const name = decoded(link[3]);
    const digest = /\bvalue="(sha256:[0-9a-f]{64})"/i.exec(item)?.[1];
    files.push({name,digest});
  }
  return files;
}

async function publicApk(repo,tag,file,description) {
  const {name,digest}=file;
  if (!digest || !safeApkName(name)) throw new GitHubError(409,'公开附件名称无效或缺少 SHA-256，请手动导入');
  // The web UI shows rounded sizes. Get the exact byte count from the CDN.
  const redirect = await request(publicFileUrl(repo,tag,name),webHeaders,true,'HEAD');
  const head = await request(cdnUrl(redirect.headers.get('Location')),{},false,'HEAD');
  const size = Number(head.headers.get('Content-Length'));
  if (!Number.isSafeInteger(size) || size<1 || size>64*MB) throw new GitHubError(413,'安装包应大于 0 字节且不超过 64 MiB');
  return {tag,name,digest,size,notes:description};
}

const platformFiles = {
  android: /\.(apk|aab)$/i,
  ios: /\.ipa$/i,
  macos: /\.(dmg|pkg)$/i,
  windows: /\.(exe|msi|msix|appx)$/i,
  linux: /\.(deb|rpm|appimage)$/i,
};
function matchesPlatform(files,platform) {
  const found = new Set();
  for (const file of files) {
    const name = file?.name || '';
    for (const [os,pattern] of Object.entries(platformFiles)) {
      if (pattern.test(name)) found.add(os);
    }
    const variant = /(?:^|[._-])(windows|win32|win64|win|darwin|macos|mac|linux|android|ios|web)(?:[._-]|$)/i.exec(name)?.[1].toLowerCase();
    if (variant) found.add(variant.startsWith('win')?'windows':['darwin','mac'].includes(variant)?'macos':variant);
  }
  return !found.size || found.has(platform);
}

// Creation order may differ from version order in multi-platform repos.
function newest(a,b) {
  const left=a.version.split('.'), right=b.version.split('.');
  for (let i=0;i<3;i++) {
    if (+left[i] !== +right[i]) return +right[i] - +left[i];
  }
  return (b.versionCode - a.versionCode) || (b.specific - a.specific);
}

export async function latestCandidate(app, token) {
  const repo = normalizeRepo(app.repo);
  const android = app.platform === 'android';
  let rows=[];
  try {
    for await (const entry of releaseRows(repo, token)) {
      if (entry.row.prerelease===false) rows.push(entry);
      if (rows.length>=20) break;
    }
  } catch (error) {
    if (token || !limited(error)) throw error;
    rows=await publicRows(repo);
  }
  const candidates=[];
  for (const {row,tag,url} of rows) {
    const prefix = /^(android|ios|macos|windows|linux|web|other)[-_/]/i.exec(tag);
    if (prefix && prefix[1].toLowerCase() !== app.platform) continue;
    const parsed = /^v?(\d+\.\d+\.\d+)(?:[-+](\d+))?$/i.exec(tag.slice(prefix?.[0].length || 0));
    if (!android && !parsed) continue;
    const version = parsed?.[1] || null;
    const versionCode = parsed?.[2] ? Number(parsed[2]) : null;
    if (version?.length > 32 || (versionCode !== null && (versionCode < 1 || versionCode > 2100000000))) {
      throw new GitHubError(409, 'GitHub 标签中的版本号或构建号无效，请手动导入');
    }
    candidates.push({row,tag,url,version,versionCode,specific:!!prefix});
  }
  if (!android) candidates.sort(newest);
  for (const {row,tag,url,version,versionCode} of candidates) {
    const files = row.assets || await publicAssets(repo,tag);
    if (!android && !matchesPlatform(files,app.platform)) continue;
    const description = notes(row);
    const file = android && selectApk(files);
    if (android && !file) continue;
    const asset = !android ? null : row.assets
      ? candidateAsset(repo,tag,file,description) : await publicApk(repo,tag,file,description);
    return {
      key: repo.toLowerCase() + ':' + tag + (asset ? ':' + asset.name + ':' + asset.digest.toLowerCase() : ''),
      tag, notes:description, version, versionCode, externalUrl:android ? null : url, asset,
      releaseId:row.id ?? null, assetId:file?.id ?? null,
    };
  }
  return null;
}

export async function downloadCandidate(app, candidate, token) {
  const get = api(normalizeRepo(app.repo), token);
  const {asset,assetId} = candidate;
  if (app.platform !== 'android' || !asset?.digest) {
    throw new GitHubError(400, '请选择有效的 GitHub 安装包');
  }
  if (assetId===null && !token) return downloadPublicApk(app.repo,asset);
  if (!isId(assetId)) throw new GitHubError(400,'请选择有效的 GitHub 安装包');
  try {
    return await receiveApk(asset, asset.notes, () => get('/assets/' + assetId, true));
  } catch (error) {
    if (token || !limited(error)) throw error;
    return downloadPublicApk(app.repo,asset);
  }
}

function cdnUrl(location) {
  let url;
  try { url = new URL(location); } catch {}
  if (!url || !/^https:\/\/[a-z0-9.-]+\//i.test(location) || !CDN.has(url.hostname) ||
      url.port || url.username || url.password || url.hash) {
    throw new GitHubError(502, 'GitHub 下载地址异常，已停止导入');
  }
  return url.href;
}

function verifiedLength(body, size) {
  const reader = body.getReader();
  let remaining = size;
  const cancel = () => reader.cancel().catch(() => {});
  return new ReadableStream({
    async pull(controller) {
      try {
        const { value, done } = await reader.read();
        if (done && remaining === 0) return controller.close();
        if (!done && value.byteLength <= remaining) {
          remaining -= value.byteLength;
          return controller.enqueue(value);
        }
      } catch {}
      controller.error(new GitHubError(502, interrupted));
      await cancel();
    },
    cancel,
  });
}

export async function downloadApk(repo, token, releaseId, assetId) {
  const get = api(normalizeRepo(repo), token);
  if (!isId(releaseId) || !isId(assetId)) throw new GitHubError(400, '请选择有效的 GitHub 版本和附件');
  const row = await metadata(await get('/' + releaseId));
  const file = row?.id === releaseId && row.draft === false && Array.isArray(row.assets) &&
    row.assets.find(item => item?.id === assetId);
  if (!isApk(file)) throw new GitHubError(404, '该版本没有此 APK，请重新选择');
  return receiveApk(file, notes(row), () => get('/assets/' + assetId, true));
}

// The anonymous browser lookup supplies hints, never a URL or request headers.
// Encode two *individual* path segments after rejecting traversal and escapes.
export async function downloadPublicApk(repo, publicAsset) {
  repo = normalizeRepo(repo);
  if (!repo || !publicAsset || typeof publicAsset !== 'object' || Array.isArray(publicAsset) ||
      Object.keys(publicAsset).some(key => !['tag', 'name', 'size', 'digest', 'notes'].includes(key))) {
    throw new GitHubError(400, '请重新选择公开仓库和 APK 附件');
  }
  const {tag, name, digest, notes: description} = publicAsset;
  if (!safeTag(tag) || !safeApkName(name) ||
      typeof description !== 'string' || description.length > 2000 || description.includes('\0') ||
      digest === undefined) {
    throw new GitHubError(400, '公开版本、附件名称或更新说明不符合要求');
  }
  const url = publicFileUrl(repo,tag,name);
  return receiveApk(publicAsset, description.trim(), () => request(url, {
    'User-Agent': 'Xingzhi-Updates', 'Accept': 'application/octet-stream',
  }, true), true);
}

async function receiveApk({size, digest}, description, start, anonymous = false) {
  if (!Number.isSafeInteger(size) || size < 1 || size > 64 * MB) {
    throw new GitHubError(413, '安装包应大于 0 字节且不超过 64 MiB');
  }
  const sha256 = typeof digest === 'string' && /^sha256:[a-f0-9]{64}$/i.test(digest)
    ? digest.slice(7).toLowerCase() : null;
  if (digest != null && !sha256) throw new GitHubError(anonymous ? 400 : 502, 'GitHub 附件校验值无效');

  let res = await start();
  if (anonymous && res.status === 200) {
    await res.body.cancel().catch(() => {});
    throw new GitHubError(502, '未收到 GitHub 公开附件的下载地址');
  }
  for (let redirects = 0; res.status !== 200; redirects++) {
    if (redirects >= 2) throw new GitHubError(502, 'GitHub 下载跳转次数过多');
    // Only the REST host receives Authorization. CDN URLs are already signed.
    res = await request(cdnUrl(res.headers.get('Location')), {}, true);
  }
  const length = res.headers.get('Content-Length');
  if (length !== null && Number(length) !== size) {
    await res.body.cancel().catch(() => {});
    throw new GitHubError(502, interrupted);
  }
  // ReleaseStore.upload hashes the entire stream and checks this before saving.
  return { body: verifiedLength(res.body, size), size, notes: description, sha256 };
}
