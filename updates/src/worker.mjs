import { normalizeRepo, listReleases, downloadApk, downloadPublicApk, latestCandidate, downloadCandidate, GitHubError } from './github.mjs';
import { DurableObject } from 'cloudflare:workers';
import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';
import { Buffer } from 'node:buffer';
import { readApkManifest } from './apk.mjs';

const MB = 1024 * 1024;
const MAX = 64 * MB;
const TTL = 12 * 3600;
const COOKIE = '__Host-xh-session';
const sha = value => createHash('sha256').update(value).digest('hex');
const common = {
  'Cache-Control': 'private, no-store, no-transform',
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
  'X-Frame-Options': 'DENY',
  'X-Robots-Tag': 'noindex, nofollow',
};
const json = (value, status = 200, headers = {}) =>
  Response.json(value, {status, headers: {...common, ...headers}});
class Problem extends Error {
  constructor(status, message) { super(message); this.status = status; }
}
function check(ok, status, message) {
  if (!ok) throw new Problem(status, message);
}

export default {
  async scheduled(_controller, env) {
    await env.RELEASES.getByName('android').syncEnabledApps();
  },

  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.protocol !== 'https:' && !['localhost','127.0.0.1'].includes(url.hostname)) {
      return json({error:'请通过 HTTPS 访问'}, 403);
    }
    if (url.pathname.startsWith('/api/')) {
      try {
        return await env.RELEASES.getByName('android').fetch(request);
      } catch {
        return json({error:'服务暂不可用，请稍后再试'}, 503);
      }
    }
    const asset = ADMIN_ASSETS[url.pathname];
    if (!asset || !['GET','HEAD'].includes(request.method)) return json({error:'未找到页面'}, 404);
    const [type, data] = asset;
    const body = type.startsWith('image/') ? Buffer.from(data, 'base64') : data;
    return new Response(request.method === 'HEAD' ? null : body, {headers:{
      ...common, 'Content-Type': type,
      'Content-Security-Policy': "default-src 'none'; img-src 'self'; script-src 'self'; style-src 'self'; connect-src 'self' https://api.github.com; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
    }});
  },
};

async function fields(request) {
  check(request.headers.get('content-type')?.split(';')[0] === 'application/json', 415, '请使用 JSON');
  let length = 0;
  const chunks = [];
  for await (const chunk of request.body || []) {
    length += chunk.byteLength;
    check(length <= 16384, 413, '请求内容过长');
    chunks.push(chunk);
  }
  try {
    const value = JSON.parse(Buffer.concat(chunks).toString());
    if (value && typeof value === 'object' && !Array.isArray(value)) return value;
  } catch {}
  throw new Problem(400, '请求格式有误');
}

function session(request) {
  const token = (request.headers.get('cookie') || '').split(';').map(v => v.trim())
    .find(v => v.startsWith(COOKIE + '='))?.slice(COOKIE.length + 1);
  return token && sha(token);
}

function cookie(token) {
  return {'Set-Cookie': COOKIE + '=' + token + '; HttpOnly; Secure; SameSite=Strict; Path=/; Max-Age=' + (token ? TTL : 0)};
}

const DEFAULT_APP = 'xiaoxiguan';
const platforms = ['android','ios','macos','windows','linux','web','other'];
const publicPath = slug => '/api/apps/' + slug;
const nameKey = name => name.normalize('NFC').toLowerCase();
function appInfo(app, origin) {
  const {productId, slug, name, platform, packageName, repo} = app;
  const sync = app.syncResult ? JSON.parse(app.syncResult) : null;
  return {productId, slug, name, platform, packageName, repo, revision:app.uid,
    autoSync:!!(repo && app.autoSync), sync, latestUrl:origin + publicPath(slug) + '/latest'};
}
function newerVersion(next, last) {
  const old = last.split('.');
  for (const [i,value] of next.split('.').entries()) {
    const diff = BigInt(value) - BigInt(old[i]);
    if (diff) return diff > 0n;
  }
  return false;
}
function describe(row, origin, prefix) {
  if (!row) return null;
  const {slug,externalUrl,...info} = row;
  const downloadUrl = externalUrl || (row.size ? origin + (prefix || publicPath(slug)) + '/download/' + row.id : null);
  return {...info, downloadUrl};
}

function validateBuild({version,versionCode,notes}) {
  check(typeof version === 'string' && version.length <= 32 && /^\d+\.\d+\.\d+$/.test(version),400,'请填写三段式版本号');
  check(Number.isInteger(versionCode) && versionCode >= 1 && versionCode <= 2100000000,400,'构建号超出范围');
  check(typeof notes === 'string' && notes.trim() && notes.length <= 2000,400,'请填写不超过 2000 字的更新说明');
}
function externalLink(value) {
  check(typeof value === 'string' && /^https:\/\//i.test(value) && value.length <= 2048 &&
    !/[\s\\]/.test(value) && URL.canParse(value),400,'请输入 HTTPS 下载或商店链接');
  const url = new URL(value);
  check(!url.username && !url.password,400,'链接不能包含登录凭据');
  return url.href;
}

export class ReleaseStore extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.db = ctx.storage.sql;
    this.uploading = new Set();
    this.syncing = new Set();
    this.failedLogins = new Map();
    if (!this.one("SELECT 1 FROM sqlite_master WHERE type='table' AND name='apps'")) {
      ctx.storage.transactionSync(()=>this.initialize());
    }
    if (!this.one("SELECT 1 FROM pragma_table_info('apps') WHERE name='autoSync'")) {
      ctx.storage.transactionSync(()=>{
        this.db.exec('ALTER TABLE apps ADD COLUMN autoSync INTEGER NOT NULL DEFAULT 1');
        this.db.exec('ALTER TABLE apps ADD COLUMN syncResult TEXT');
        this.db.exec('ALTER TABLE apps ADD COLUMN syncedKey TEXT');
      });
    }
    if (!this.one("SELECT 1 FROM pragma_table_info('apps') WHERE name='productId'")) {
      ctx.storage.transactionSync(()=>this.groupProducts());
    }
  }

  groupProducts() {
    this.db.exec("ALTER TABLE apps ADD COLUMN productId TEXT NOT NULL DEFAULT ''");
    const groups = new Map();
    for (const app of this.db.exec('SELECT slug,name,platform,repo FROM apps ORDER BY rowid')) {
      const key = app.repo ? JSON.stringify([nameKey(app.name),app.repo.toLowerCase()]) : app.slug;
      if (!groups.has(key)) groups.set(key,[]);
      groups.get(key).push(app);
    }
    for (const apps of groups.values()) {
      // Two existing records for one platform make the entire match ambiguous.
      const distinct = new Set(apps.map(a=>a.platform)).size === apps.length;
      const productId = crypto.randomUUID();
      for (const app of apps) {
        this.db.exec('UPDATE apps SET productId=?,name=? WHERE slug=?',
          distinct ? productId : crypto.randomUUID(),distinct ? apps[0].name : app.name,app.slug);
      }
    }
    this.db.exec('CREATE UNIQUE INDEX one_platform_per_product ON apps(productId,platform)');
  }

  initialize() {
    this.db.exec('CREATE TABLE apps (slug TEXT PRIMARY KEY, name TEXT NOT NULL, platform TEXT NOT NULL, packageName TEXT NOT NULL, repo TEXT NOT NULL, uid TEXT NOT NULL)');
    this.db.exec('INSERT INTO apps VALUES (?,?,?,?,?,?)', DEFAULT_APP,'小习惯','android','com.winjay.xingzhi','winjayzwj/Xingzhi',crypto.randomUUID());
    this.db.exec("CREATE TABLE builds (id TEXT PRIMARY KEY, slug TEXT NOT NULL REFERENCES apps(slug), version TEXT NOT NULL, versionCode INTEGER NOT NULL, notes TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'draft', size INTEGER NOT NULL DEFAULT 0, sha256 TEXT, createdAt TEXT NOT NULL, publishedAt TEXT, externalUrl TEXT, UNIQUE(slug,versionCode))");
    this.db.exec("CREATE UNIQUE INDEX one_active_per_app ON builds(slug) WHERE status='active'");
    this.db.exec('CREATE TABLE IF NOT EXISTS parts (id TEXT NOT NULL, part INTEGER NOT NULL, data BLOB NOT NULL, PRIMARY KEY(id,part)) WITHOUT ROWID');
    this.db.exec('CREATE TABLE IF NOT EXISTS sessions (hash TEXT PRIMARY KEY, expires INTEGER NOT NULL, keyId TEXT NOT NULL)');
    // Legacy ids are the keys to the original APK parts. Migrate metadata only.
    if (this.one("SELECT 1 FROM sqlite_master WHERE type='table' AND name='releases'")) {
      this.db.exec('INSERT INTO builds(id,slug,version,versionCode,notes,status,size,sha256,createdAt,publishedAt) SELECT id,?,version,versionCode,notes,status,size,sha256,createdAt,publishedAt FROM releases', DEFAULT_APP);
    }
  }

  one(sql, ...args) { return this.db.exec(sql, ...args).toArray()[0]; }
  active(slug) { return this.one("SELECT * FROM builds WHERE slug=? AND status='active'", slug); }
  app(slug) {
    const app = this.one('SELECT * FROM apps WHERE slug=?',slug);
    check(app,404,'找不到该应用');
    return app;
  }

  productForNewApp({productId, name, repo, platform}) {
    let product;
    if (productId !== undefined) {
      check(typeof productId === 'string' && productId.length === 36,400,'应用分组标识无效');
      product = this.one('SELECT productId,name FROM apps WHERE productId=? LIMIT 1',productId);
      check(product,404,'找不到要添加平台的应用');
      check(nameKey(product.name) === nameKey(name),409,'应用名称已变更，请刷新后重试');
    } else if (repo) {
      const matches = this.db.exec('SELECT DISTINCT productId,name FROM apps WHERE repo=? COLLATE NOCASE',repo)
        .toArray().filter(a=>nameKey(a.name) === nameKey(name));
      if (matches.length === 1) product = matches[0];
    }
    if (product) {
      if (!this.one('SELECT 1 FROM apps WHERE productId=? AND platform=?',product.productId,platform)) return product;
      // Old clients could create several independent apps for the same platform.
      check(productId === undefined,409,'此应用已添加该平台');
    }
    return {productId:crypto.randomUUID(),name};
  }

  saveApp(input, existing) {
    const {slug,platform} = input;
    const name = typeof input.name === 'string' ? input.name.trim() : '';
    check(input.packageName == null || typeof input.packageName === 'string',400,'包名格式有误');
    const packageName = input.packageName?.trim() || '';
    const repo = normalizeRepo(input.repo ?? '');
    check(input.autoSync === undefined || typeof input.autoSync === 'boolean',400,'自动拉取设置无效');
    const autoSync = Number(!!repo && (input.autoSync ?? (existing?.repo ? !!existing.autoSync : true)));
    check(name && name.length <= 48 && !/[\x00-\x1f]/.test(name),400,'请填写 1–48 字的应用名称');
    check(typeof slug === 'string' && /^[a-z][a-z0-9-]{0,38}[a-z0-9]$/.test(slug),400,'应用标识需为 2–40 位小写字母、数字或中划线，以字母开头且不能以中划线结尾');
    check(platforms.includes(platform),400,'不支持该应用平台');
    check(packageName.length <= 255 && (platform !== 'android' ||
      /^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$/.test(packageName)),400,'请填写有效的 Android 包名');
    if (existing) {
      check(slug === existing.slug && platform === existing.platform,409,'应用标识和平台不能修改');
      check(input.productId === undefined || input.productId === existing.productId,409,'不能更改所属应用');
      if (existing.packageName !== packageName) {
        check(slug !== DEFAULT_APP && !this.one('SELECT 1 FROM builds WHERE slug=? AND size>0',slug),409,'此应用已绑定安装包，不能修改包名');
      }
      const reset = existing.repo !== repo || existing.packageName !== packageName;
      this.ctx.storage.transactionSync(()=>{
        if (name !== existing.name) {
          const siblings = this.db.exec('SELECT slug FROM apps WHERE productId=? AND slug<>?',existing.productId,slug).toArray();
          for (const sibling of siblings) {
            this.db.exec('UPDATE apps SET name=?,uid=? WHERE slug=?',name,crypto.randomUUID(),sibling.slug);
          }
        }
        this.db.exec('UPDATE apps SET name=?,packageName=?,repo=?,uid=?,autoSync=?,syncResult=?,syncedKey=? WHERE slug=?',
          name,packageName,repo,crypto.randomUUID(),autoSync,reset ? null : existing.syncResult,reset ? null : existing.syncedKey,slug);
      });
    } else {
      check(!this.one('SELECT 1 FROM apps WHERE slug=?',slug),409,'应用标识已存在');
      const product = this.productForNewApp({productId:input.productId,name,repo,platform});
      this.db.exec('INSERT INTO apps(productId,slug,name,platform,packageName,repo,uid,autoSync) VALUES (?,?,?,?,?,?,?,?)',
        product.productId,slug,product.name,platform,packageName,repo,crypto.randomUUID(),autoSync);
    }
    return this.app(slug);
  }

  // Invoked by the Worker's scheduled handler over the internal DO binding only.
  async syncEnabledApps() {
    const rows = this.db.exec("SELECT slug FROM apps WHERE repo<>'' AND autoSync=1 ORDER BY rowid").toArray();
    for (const {slug} of rows) {
      const app = this.one('SELECT * FROM apps WHERE slug=?',slug);
      if (!app?.repo || !app.autoSync || this.syncing.has(slug)) continue;
      try { await this.pull(app); }
      catch { /* The error is visible on this app. Continue with the next repository. */ }
    }
  }

  lastBuild(slug) {
    return this.one('SELECT version,versionCode FROM builds WHERE slug=? ORDER BY versionCode DESC LIMIT 1',slug);
  }

  async pull(app, request) {
    const {slug} = app;
    check(app.repo,400,'请先关联 GitHub 仓库');
    check(!this.syncing.has(slug),409,'正在拉取此应用，请稍后刷新');
    this.syncing.add(slug);
    let candidate;
    const ensureCurrent = () => {
      if (request) check(this.loggedIn(request),401,'请重新登录');
      check(this.app(slug).uid === app.uid,409,'应用设置已变更，请刷新后重试');
    };
    const record = (status,message,release) => {
      const sync = {status,message,tag:candidate?.tag || '',checkedAt:new Date().toISOString()};
      const key = status === 'imported' || status === 'current' ? candidate.key : app.syncedKey;
      this.db.exec('UPDATE apps SET syncResult=?, syncedKey=? WHERE slug=? AND uid=?',JSON.stringify(sync),key,slug,app.uid);
      return {sync,release};
    };
    try {
      candidate = await latestCandidate(app);
      ensureCurrent();
      if (!candidate) return record('empty','暂无匹配的正式版本');
      const {version,versionCode,externalUrl,notes,asset} = candidate;
      const last = this.lastBuild(slug);
      const current = () => record('current','暂无新版本');
      // Do not resurrect a deliberately deleted draft on the next timer tick.
      if (!request && app.syncedKey === candidate.key) return current();
      if (versionCode && last && versionCode <= last.versionCode) return current();
      let release;
      if (asset) {
        const digest = asset.digest.slice(7).toLowerCase();
        if (this.one('SELECT 1 FROM builds WHERE slug=? AND sha256=?',slug,digest)) return current();
        const file = await downloadCandidate(app,candidate);
        release = await this.upload(app,null,request,file,candidate);
        if (!release) return current();
      } else {
        if (!versionCode && last && !newerVersion(version,last.version)) return current();
        release = this.createBuild(app,{version,versionCode:versionCode ?? (last?.versionCode ?? 0)+1,
          externalUrl,notes:notes || '更新至 '+version});
      }
      return record('imported','已导入 '+release.version+' 草稿',release);
    } catch (error) {
      const known = error instanceof GitHubError || error instanceof Problem;
      record('error', known ? error.message : '拉取失败，请稍后再试');
      throw error;
    } finally { this.syncing.delete(slug); }
  }

  createBuild(app, fields, id=crypto.randomUUID(), size=0, digest=null) {
    validateBuild(fields);
    const {slug} = app;
    const {version,versionCode,notes} = fields;
    const url = app.platform === 'android' ? null : externalLink(fields.externalUrl);
    check(!this.one('SELECT 1 FROM builds WHERE slug=? AND versionCode=?',slug,versionCode),409,'这个应用已有相同构建号');
    this.db.exec('INSERT INTO builds(id,slug,version,versionCode,notes,createdAt,externalUrl,size,sha256) VALUES (?,?,?,?,?,?,?,?,?)',
      id,slug,version,versionCode,notes.trim(),new Date().toISOString(),url,size,digest);
    return this.one('SELECT * FROM builds WHERE id=?',id);
  }

  loggedIn(request) {
    const hash = session(request);
    return !!(hash && this.env.ADMIN_KEY_HASH && this.one(
      'SELECT 1 FROM sessions WHERE hash=? AND expires>? AND keyId=?', hash, Date.now(), sha(this.env.ADMIN_KEY_HASH)
    ));
  }

  async login(request) {
    const {key} = await fields(request);
    const secret = this.env.ADMIN_KEY_HASH;
    check(/^[a-f0-9]{64}$/.test(secret), 503, '尚未配置管理员密钥');
    const ip = request.headers.get('CF-Connecting-IP') || 'local';
    const now = Date.now();
    const window = this.failedLogins.get(ip);
    check(!window || window.until <= now || window.count < 8, 429, '尝试过于频繁，请稍后重试');
    if (typeof key !== 'string' || !timingSafeEqual(Buffer.from(sha(key)), Buffer.from(secret))) {
      if (this.failedLogins.size >= 2048) this.failedLogins.delete(this.failedLogins.keys().next().value);
      const attempt = window?.until > now ? window : {until:now + 60000, count:0};
      attempt.count++;
      this.failedLogins.set(ip, attempt);
      throw new Problem(401, '管理员密钥不正确');
    }
    this.failedLogins.delete(ip);
    const token = randomBytes(32).toString('base64url');
    this.db.exec('DELETE FROM sessions WHERE expires<=? OR keyId!=?', now, sha(secret));
    this.db.exec('INSERT INTO sessions VALUES (?,?,?)', sha(token), now + TTL*1000, sha(secret));
    return json({ok:true}, 200, cookie(token));
  }

  async fetch(request) {
    try { return await this.route(request); }
    catch (e) {
      if (e instanceof GitHubError) return json({error:e.message}, e.status === 401 ? 403 : e.status || 502);
      if (e instanceof Problem) return json({error:e.message}, e.status);
      console.error('Release service error', e.name);
      return json({error:'操作失败，请稍后重试'}, 500);
    }
  }

  async route(request) {
    const {origin, pathname:path} = new URL(request.url);
    const {method, headers} = request;
    const publicRoute = /^\/api\/(android|apps\/([a-z0-9-]+))\/(latest|download\/([a-f0-9-]{36}))$/.exec(path);
    if (publicRoute) {
      const slug = publicRoute[2] || DEFAULT_APP;
      this.app(slug);
      if (publicRoute[3] === 'latest' && method === 'GET') {
        return json({release:describe(this.active(slug), origin, '/api/'+publicRoute[1])});
      }
      check(publicRoute[4] && ['HEAD','GET'].includes(method),405,'不支持该操作');
      const row = this.one('SELECT * FROM builds WHERE slug=? AND id=?',slug,publicRoute[4]);
      check(row?.size && (row.status === 'active' || this.loggedIn(request)), 404, '版本未公开或不存在');
      return this.download(row, request);
    }
    check(path.startsWith('/api/admin/'), 404, '未找到接口');
    if (method !== 'GET') {
      check(headers.get('Origin') === origin && headers.get('X-Requested-With') === 'SmallHabits',403,'请从管理页操作');
    }
    if (path === '/api/admin/login' && method === 'POST') return this.login(request);
    check(this.loggedIn(request), 401, '请重新登录');
    if (path === '/api/admin/logout' && method === 'POST') {
      this.db.exec('DELETE FROM sessions WHERE hash=?',session(request));
      return json({ok:true},200,cookie(''));
    }
    const isUpload = method === 'PUT' && /\/releases\/[a-f0-9-]{36}\/apk$/.test(path);
    const data = method === 'POST' || (method === 'PUT' && !isUpload) ? await fields(request) : null;
    if (data) check(this.loggedIn(request),401,'请重新登录');
    if (path === '/api/admin/apps') {
      if (method === 'GET') return json({apps:this.db.exec('SELECT * FROM apps ORDER BY rowid')
        .toArray().map(app=>appInfo(app,origin))});
      check(method === 'POST',405,'不支持该操作');
      return json({app:appInfo(this.saveApp(data),origin)},201);
    }

    const scoped = /^\/api\/admin\/apps\/([a-z0-9-]+)(\/.*)?$/.exec(path);
    const slug = scoped?.[1] || DEFAULT_APP;
    const resource = scoped ? scoped[2] || '' : path.slice('/api/admin'.length);
    const app = this.app(slug);
    // A different tab may have edited the repository or reused an empty app's slug.
    if (scoped && method !== 'GET') {
      check(headers.get('X-App-Revision') === app.uid,409,'应用设置已变更，请刷新后重试');
    }
    if (!resource) {
      if (method === 'PUT') return json({app:appInfo(this.saveApp(data,app),origin)});
      check(method === 'DELETE',405,'不支持该操作');
      check(slug !== DEFAULT_APP && !this.one('SELECT 1 FROM builds WHERE slug=?',slug),409,'默认应用或已有版本的应用不能删除');
      this.db.exec('DELETE FROM apps WHERE slug=?',slug);
      return json({ok:true});
    }

    if (method === 'POST' && scoped && resource === '/sync') {
      const {sync,release} = await this.pull(app,request);
      return json({app:appInfo(this.app(slug),origin),sync,release:describe(release,origin)});
    }
    if (method === 'POST' && scoped && (resource === '/github' || resource === '/import')) {
      check(app.repo,400,'请先关联 GitHub 仓库');
      if (resource === '/github') {
        if (data.viaBrowser === true) {
          check(!data.token,400,'公开查询不接受令牌');
          return json({repo:app.repo});
        }
        const releases = await listReleases(app.repo,data.token);
        check(this.loggedIn(request),401,'请重新登录');
        check(this.app(slug).uid === app.uid,409,'应用设置已变更，请刷新后重试');
        return json({releases});
      }
      check(app.platform === 'android' && data.repo === app.repo,409,'请核对仓库和应用平台后重试');
      check(!data.publicAsset || !data.token,400,'公开附件不接受令牌');
      const file = data.publicAsset
        ? await downloadPublicApk(app.repo,data.publicAsset)
        : await downloadApk(app.repo,data.token,data.releaseId,data.assetId);
      const release = await this.upload(app,null,request,file);
      return json({release:describe(release,origin)},201);
    }

    const prefix = scoped ? publicPath(slug) : '/api/android';
    if (resource === '/releases') {
      if (method === 'GET') return json({...(scoped && {app:appInfo(app,origin)}), releases:this.db.exec('SELECT * FROM builds WHERE slug=? ORDER BY versionCode DESC',slug)
        .toArray().map(r=>describe(r,origin,prefix))});
      check(method === 'POST',405,'不支持该操作');
      return json({release:describe(this.createBuild(app,data),origin,prefix)},201);
    }
    const match = /^\/releases\/([a-f0-9-]{36})(?:\/(apk|publish|withdraw))?$/.exec(resource);
    check(match,404,'未找到接口');
    const [,id,action] = match;
    const row = this.one('SELECT * FROM builds WHERE slug=? AND id=?',slug,id);
    check(row,404,'版本不存在');
    check(!this.uploading.has(id),409,'安装包正在上传，请稍后重试');
    if (!action && method === 'DELETE') {
      check(row.status === 'draft',409,'只能删除草稿');
      this.ctx.storage.transactionSync(() => {
        this.db.exec('DELETE FROM parts WHERE id=?',id);
        this.db.exec('DELETE FROM builds WHERE slug=? AND id=?',slug,id);
      });
      return json({ok:true});
    }
    if (action === 'apk' && method === 'PUT') {
      check(app.platform === 'android',400,'当前平台使用外部下载链接');
      check(row.status === 'draft' && !row.size,409,'已上传的构建不可覆盖，请新建草稿');
      check(headers.get('content-type') === 'application/octet-stream',415,'请上传 APK 文件');
      await this.upload(app,row,request,{body:request.body,size:Number(headers.get('content-length'))});
    } else if (method === 'POST' && ['publish','withdraw'].includes(action)) {
      const active = this.active(slug);
      check((active?.id ?? null) === data.currentId,409,'线上版本已变更，请刷新后重试');
      if (action === 'publish') {
        check(((row.size && row.sha256) || row.externalUrl) && row.status !== 'active',409,'该版本未就绪或已发布');
        this.ctx.storage.transactionSync(() => {
          this.db.exec("UPDATE builds SET status='archived' WHERE slug=? AND status='active'",slug);
          this.db.exec("UPDATE builds SET status='active',publishedAt=? WHERE slug=? AND id=?",new Date().toISOString(),slug,id);
        });
      } else {
        check(row.status === 'active',409,'只能撤回当前线上版本');
        this.db.exec("UPDATE builds SET status='archived' WHERE slug=? AND id=?",slug,id);
      }
    } else throw new Problem(405,'不支持该操作');
    return json({release:describe(this.one('SELECT * FROM builds WHERE slug=? AND id=?',slug,id),origin,prefix)});
  }

  async upload(app, row, request, file, candidate) {
    const {body,size} = file;
    check(body && Number.isInteger(size) && size > 0 && size <= MAX,413,'请选择不超过 64 MiB 的 APK');
    const id = row?.id || crypto.randomUUID();
    this.uploading.add(id);
    try {
      // An interrupted transfer may leave invisible parts. Never reuse them.
      this.db.exec('DELETE FROM parts WHERE id=?', id);
      const digest = createHash('sha256');
      const block = new Uint8Array(MB);
      let bytes = 0, position = 0, part = 0;
      for await (const chunk of body) {
        digest.update(chunk);
        bytes += chunk.length;
        check(bytes <= size,400,'文件长度不符');
        for (let offset=0; offset<chunk.length;) {
          const count = Math.min(MB-position,chunk.length-offset);
          block.set(chunk.subarray(offset,offset+count),position);
          position += count;
          offset += count;
          if (position === MB) {
            this.db.exec('INSERT INTO parts VALUES (?,?,?)',id,part++,block.buffer);
            position = 0;
          }
        }
      }
      check(bytes === size,400,'安装包上传中断');
      if (position) this.db.exec('INSERT INTO parts VALUES (?,?,?)',id,part,block.buffer.slice(0,position));
      const meta = await readApkManifest(size,(a,b)=>this.range(id,a,b))
        .catch(()=>{throw new Problem(422,'无法读取 APK，请检查安装包是否完整');});
      const current = this.app(app.slug);
      check(current.uid === app.uid && current.packageName === app.packageName && (row || current.repo === app.repo),
        409,'应用设置已变更，请刷新重试');
      check(meta.packageName === app.packageName,422,'安装包与当前应用包名不一致');
      check(request ? this.loggedIn(request) : candidate && current.autoSync,401,'登录已过期，请重新上传');
      const checksum = digest.digest('hex');
      check(!file.sha256 || checksum === file.sha256,422,'GitHub 安装包摘要不一致');
      if (candidate) {
        check((!candidate.version || candidate.version === meta.version) &&
          (!candidate.versionCode || candidate.versionCode === meta.versionCode),422,'GitHub 标签与 APK 版本不一致');
        if (meta.versionCode <= (this.lastBuild(app.slug)?.versionCode ?? 0)) {
          this.db.exec('DELETE FROM parts WHERE id=?',id);
          return null;
        }
      }
      if (!row) return this.createBuild(app,{...meta,notes:file.notes?.trim() || '更新至 '+meta.version},id,size,checksum);
      check(row.version === meta.version && row.versionCode === meta.versionCode,422,'版本或构建号与 APK 不一致');
      this.db.exec('UPDATE builds SET size=?, sha256=? WHERE slug=? AND id=?',size,checksum,app.slug,id);
    } catch (error) {
      this.db.exec('DELETE FROM parts WHERE id=?',id);
      throw error;
    } finally { this.uploading.delete(id); }
  }

  range(id,start,end) {
    const out = new Uint8Array(end-start);
    for (let pos=start;pos<end;) {
      const i = Math.floor(pos/MB);
      const chunk = new Uint8Array(this.one('SELECT data FROM parts WHERE id=? AND part=?',id,i).data);
      const slice = chunk.subarray(pos%MB, end-i*MB);
      if (!slice.length) throw new Error('Missing part');
      out.set(slice,pos-start);
      pos += slice.length;
    }
    return out;
  }

  download(row,request) {
    const {id,size,sha256} = row;
    let start = 0, end = size;
    const range = request.method === 'GET' && request.headers.get('Range');
    if (range) {
      const bytes = /^bytes=(\d*)-(\d*)$/.exec(range);
      if (bytes && (bytes[1] || bytes[2])) {
        start = bytes[1] ? Number(bytes[1]) : Math.max(0,size-Number(bytes[2]));
        if (bytes[1] && bytes[2]) end = Math.min(size,Number(bytes[2])+1);
      } else start = size;
      if (start >= end) return new Response(null,{status:416,headers:{...common,'Content-Range':'bytes */'+size}});
    }
    const headers = {
      ...common,
      'Content-Type':'application/vnd.android.package-archive',
      'Content-Disposition':'attachment; filename="' + (row.slug === DEFAULT_APP ? 'SmallHabits' : row.slug) + '-' + row.version + '-' + row.versionCode + '.apk"',
      'Accept-Ranges':'bytes', 'Content-Length':String(end-start), 'ETag':'"'+sha256+'"',
    };
    if (range) headers['Content-Range']='bytes '+start+'-'+(end-1)+'/'+size;
    if (request.method === 'HEAD') return new Response(null,{headers});
    const {readable,writable} = new FixedLengthStream(end-start);
    const writer = writable.getWriter();
    const send = async () => {
      for (let pos=start;pos<end;) {
        const stop = Math.min(end,(Math.floor(pos/MB)+1)*MB);
        await writer.write(this.range(id,pos,stop));
        pos = stop;
      }
      await writer.close();
    };
    this.ctx.waitUntil(send().catch(e=>writer.abort(e)));
    return new Response(readable,{status:range ? 206 : 200,headers});
  }
}
