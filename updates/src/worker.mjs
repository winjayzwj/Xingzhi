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
      'Content-Security-Policy': "default-src 'none'; img-src 'self'; script-src 'self'; style-src 'self'; connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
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

function describe(row, origin) {
  if (!row) return null;
  return {...row, downloadUrl:row.size ? origin + '/api/android/download/' + row.id : null};
}

export class ReleaseStore extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.db = ctx.storage.sql;
    this.uploading = new Set();
    this.failedLogins = new Map();
    this.db.exec("CREATE TABLE IF NOT EXISTS releases (id TEXT PRIMARY KEY, version TEXT NOT NULL, versionCode INTEGER NOT NULL UNIQUE, notes TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'draft', size INTEGER NOT NULL DEFAULT 0, sha256 TEXT, createdAt TEXT NOT NULL, publishedAt TEXT)");
    this.db.exec("CREATE UNIQUE INDEX IF NOT EXISTS active_release ON releases(status) WHERE status='active'");
    this.db.exec('CREATE TABLE IF NOT EXISTS parts (id TEXT NOT NULL, part INTEGER NOT NULL, data BLOB NOT NULL, PRIMARY KEY(id,part)) WITHOUT ROWID');
    this.db.exec('CREATE TABLE IF NOT EXISTS sessions (hash TEXT PRIMARY KEY, expires INTEGER NOT NULL, keyId TEXT NOT NULL)');
  }

  one(sql, ...args) { return this.db.exec(sql, ...args).toArray()[0]; }
  active() { return this.one("SELECT * FROM releases WHERE status='active'"); }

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
      if (e instanceof Problem) return json({error:e.message}, e.status);
      console.error('Release service error', e.name, e.message);
      return json({error:'操作失败，请稍后重试'}, 500);
    }
  }

  async route(request) {
    const {origin, pathname:path} = new URL(request.url);
    const {method, headers} = request;
    if (path === '/api/android/latest' && method === 'GET') {
      return json({release:describe(this.active(), origin)});
    }
    const file = /^\/api\/android\/download\/([a-f0-9-]{36})$/.exec(path);
    if (file && ['HEAD','GET'].includes(method)) {
      const row = this.one('SELECT * FROM releases WHERE id=?', file[1]);
      check(row?.size && (row.status === 'active' || this.loggedIn(request)), 404, '版本未公开或不存在');
      return this.download(row, request);
    }
    check(path.startsWith('/api/admin/'), 404, '未找到接口');
    if (method !== 'GET') {
      check(headers.get('Origin') === origin && headers.get('X-Requested-With') === 'SmallHabits', 403, '请从管理页操作');
    }
    if (path === '/api/admin/login' && method === 'POST') return this.login(request);
    check(this.loggedIn(request), 401, '请重新登录');
    if (path === '/api/admin/logout' && method === 'POST') {
      this.db.exec('DELETE FROM sessions WHERE hash=?', session(request));
      return json({ok:true}, 200, cookie(''));
    }
    if (path === '/api/admin/releases') {
      if (method === 'GET') return json({releases:this.db.exec('SELECT * FROM releases ORDER BY versionCode DESC')
        .toArray().map(r => describe(r, origin))});
      if (method === 'POST') {
        const {version,versionCode,notes} = await fields(request);
        check(this.loggedIn(request),401,"请重新登录");
        check(typeof version === 'string' && version.length <= 32 && /^\d+\.\d+\.\d+$/.test(version), 400, '请填写三段式版本号');
        check(Number.isInteger(versionCode) && versionCode >= 1 && versionCode <= 2100000000, 400, '构建号超出范围');
        check(typeof notes === 'string' && notes.trim() && notes.length <= 2000, 400, '请填写不超过 2000 字的更新说明');
        check(!this.one('SELECT 1 FROM releases WHERE versionCode=?',versionCode), 409, '构建号已存在');
        const id = crypto.randomUUID();
        this.db.exec('INSERT INTO releases(id,version,versionCode,notes,createdAt) VALUES (?,?,?,?,?)',
          id,version,versionCode,notes.trim(),new Date().toISOString());
        return json({release:describe(this.one('SELECT * FROM releases WHERE id=?',id),origin)},201);
      }
    }
    const match = /^\/api\/admin\/releases\/([a-f0-9-]{36})(?:\/(apk|publish|withdraw))?$/.exec(path);
    check(match, 404, '未找到接口');
    const [,id,action] = match;
    const change = method === 'POST' ? await fields(request) : null;
    if (change) check(this.loggedIn(request),401,"请重新登录");
    const row = this.one('SELECT * FROM releases WHERE id=?', id);
    check(row, 404, '版本不存在');
    check(!this.uploading.has(id), 409, '安装包正在上传，请稍后重试');
    if (!action && method === 'DELETE') {
      check(row.status === 'draft', 409, '只能删除草稿');
      this.ctx.storage.transactionSync(() => {
        this.db.exec('DELETE FROM parts WHERE id=?', id);
        this.db.exec('DELETE FROM releases WHERE id=?', id);
      });
      return json({ok:true});
    }
    if (action === 'apk' && method === 'PUT') {
      check(row.status === 'draft' && !row.size,409,'已上传的构建不可覆盖，请新建草稿');
      await this.upload(row,request);
    } else if (change && ['publish','withdraw'].includes(action)) {
      // No await between the compare and the transaction in this single writer.
      const active = this.active();
      check((active?.id ?? null) === change.currentId, 409, '线上版本已变更，请刷新后重试');
      if (action === 'publish') {
        check(row.size && row.sha256 && row.status !== 'active',409,'请选择已上传安装包的非线上版本');
        this.ctx.storage.transactionSync(() => {
          this.db.exec("UPDATE releases SET status='archived' WHERE status='active'");
          this.db.exec("UPDATE releases SET status='active', publishedAt=? WHERE id=?", new Date().toISOString(),id);
        });
      } else {
        check(row.status === 'active',409,'只能撤回当前线上版本');
        this.db.exec("UPDATE releases SET status='archived' WHERE id=?",id);
      }
    } else throw new Problem(405,'不支持该操作');
    return json({release:describe(this.one('SELECT * FROM releases WHERE id=?',id),origin)});
  }

  async upload(row, request) {
    check(request.headers.get('content-type') === 'application/octet-stream',415,'请上传 APK 文件');
    const size = Number(request.headers.get('content-length'));
    check(request.body && Number.isInteger(size) && size > 0 && size <= MAX,413,'请选择不超过 64 MiB 的 APK');
    const {id} = row;
    this.uploading.add(id);
    try {
      // An interrupted transfer may leave invisible parts. Never reuse them.
      this.db.exec('DELETE FROM parts WHERE id=?', id);
      const digest = createHash('sha256');
      const block = new Uint8Array(MB);
      let bytes = 0, position = 0, part = 0;
      for await (const chunk of request.body) {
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
      check(meta.packageName === 'com.winjay.xingzhi',422,'安装包不属于小习惯');
      check(row.version === meta.version && row.versionCode === meta.versionCode,422,'版本或构建号与 APK 不一致');
      check(this.loggedIn(request),401,'登录已过期，请重新上传');
      this.db.exec('UPDATE releases SET size=?, sha256=? WHERE id=?',size,digest.digest('hex'),id);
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
      'Content-Disposition':'attachment; filename="SmallHabits-' + row.version + '-' + row.versionCode + '.apk"',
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
