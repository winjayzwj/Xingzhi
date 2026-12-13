import assert from 'node:assert/strict';
import { createHash, randomBytes } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import test from 'node:test';
import { Miniflare, convertV4MiniflareOptions } from 'miniflare';
import { axml, zip } from './fixture.mjs';
import { readApkManifest } from '../src/apk.mjs';

const origin = 'https://xiaoxiguan.example.org';
const hash = b => createHash('sha256').update(b).digest('hex');
const apkPath = new URL('../../build/app/outputs/flutter-apk/app-release.apk', import.meta.url);
const key = randomBytes(32).toString('hex');
async function client(t) {
  const mf = new Miniflare(convertV4MiniflareOptions({
    modules:true, scriptPath:'dist/worker.mjs',
    compatibilityDate:'2026-06-01', compatibilityFlags:['nodejs_compat'],
    bindings:{ ADMIN_KEY_HASH:hash(key) },
    durableObjects:{RELEASES:{className:'ReleaseStore',useSQLite:true}},
  }));
  t.after(() => mf.dispose());
  let cookie;
  const send = async (url,method='GET',value,admin=true,extras={})=>{
    const headers = {origin, 'X-Requested-With':'SmallHabits',...extras};
    if (cookie && admin) headers.cookie=cookie;
    const raw = Buffer.isBuffer(value);
    const body = raw ? value : JSON.stringify(value);
    if (body) headers['Content-Type']=raw?'application/octet-stream':'application/json';
    const r = await mf.dispatchFetch(new URL(url,origin).href,{method,headers,body});
    if (r.headers.has('set-cookie') && !cookie) cookie=r.headers.get('set-cookie').split(';')[0];
    return r;
  };
  const admin = async (path,method,value,status=200,extra) => {
    const r = await send('/api/admin/'+path,method,value,true,extra);
    const obj = await r.json();
    assert.equal(r.status,status,JSON.stringify(obj));
    return obj;
  };
  const latest = async()=> (await (await send('/api/android/latest','GET',undefined,false)).json()).release;
  return {send,admin,latest};
}

test('admin requires a scoped session, same-origin mutations and logout revocation',async t=>{
  const {admin,latest,send} = await client(t);
  assert.equal(await latest(),null);
  await admin('releases','GET',undefined,401);
  await admin('login','POST',{key:'bad'},401);
  await admin('login','POST',{key},403,{origin:'https://other.example.org'});
  await admin('login','POST',{key},403,{'X-Requested-With':''});
  const login=await send('/api/admin/login','POST',{key});
  assert.equal(login.status,200);
  assert.match(login.headers.get('set-cookie'),/HttpOnly; Secure; SameSite=Strict;/);
  assert.deepEqual((await admin('releases')).releases,[]);
  await admin('logout','POST',{});
  await admin('releases','GET',undefined,401);
});

test('only an uploaded version goes public, stale writes fail, restore and withdrawal are atomic',async t=>{
  const {admin,latest,send} = await client(t);
  await admin('login','POST',{key});
  const info = {version:'1.0.0',versionCode:1,notes:'安全地展示 <html> & 备注'};
  const create=async (versionCode)=> (await admin('releases','POST',{...info,versionCode},201)).release;
  await admin('releases','POST',{...info,versionCode:0},400);
  const a = await create(1), b = await create(2), c = await create(3);
  const p = r=>'releases/'+r.id;
  await admin('releases','POST',info,409);
  await admin(p(a)+'/publish','POST',{currentId:null},409);
  for (const invalid of [Buffer.from('bad'),zip(axml({pkg:'org.other.app'})),zip(axml({code:2})),zip(axml({name:'1.2.3'}))])
    await admin(p(a)+'/apk','PUT',invalid,422);
  const file = zip(axml());
  const row=(await admin(p(a)+'/apk','PUT',file)).release;
  assert.equal(row.sha256,hash(file));
  assert.equal(row.size,file.length);
  await admin(p(a)+'/apk','PUT',file,409);
  assert.equal((await send(row.downloadUrl,'GET',undefined,false)).status,404);
  assert.equal(await latest(),null);
  await admin(p(a)+'/publish','POST',{currentId:null});
  assert.equal((await latest()).id,a.id);
  await admin(p(a),'DELETE',undefined,409);
  await admin(p(b)+'/apk','PUT',zip(axml({code:2})));
  await admin(p(b)+'/publish','POST',{currentId:null},409);
  await admin(p(b)+'/publish','POST',{currentId:a.id});
  assert.equal((await latest()).id,b.id);
  assert.equal((await send(row.downloadUrl,'HEAD',undefined,false)).status,404);
  await admin(p(a)+'/publish','POST',{currentId:b.id});
  const head=await send(row.downloadUrl,'HEAD',undefined,false);
  assert.equal(head.status,200);
  assert.equal(head.headers.get('etag'),'"'+row.sha256+'"');
  assert.equal(+head.headers.get('content-length'),file.length);
  const bytes=await send(row.downloadUrl,'GET',undefined,false);
  assert.equal(hash(Buffer.from(await bytes.arrayBuffer())),hash(file));
  await admin(p(a)+'/withdraw','POST',{currentId:a.id});
  assert.equal(await latest(),null);
  await admin(p(c),'DELETE');
  assert.equal((await admin('releases')).releases.length,2);
});

test('release build survives streaming, full reads and range resumption across SQLite pages',
  {skip:!existsSync(apkPath)},async t=>{
  const {admin,send}=await client(t);
  const file = await readFile(apkPath);
  const {version,versionCode}=await readApkManifest(file.length,(a,b)=>file.subarray(a,b));
  await admin('login','POST',{key});
  const {release}=await admin('releases','POST',{version,versionCode,notes:'内部验证'},201);
  const {release:row}=await admin('releases/'+release.id+'/apk','PUT',file);
  assert.equal(row.sha256,hash(file));
  const full = await send(row.downloadUrl);
  assert.equal(hash(Buffer.from(await full.arrayBuffer())),hash(file));
  for(const [start,end] of [[0,1],[1048575,1048581],[file.length-32,file.length]]) {
    const r = await send(row.downloadUrl,'GET',undefined,true,{Range:'bytes='+start+'-'+(end-1)});
    assert.equal(r.status,206);
    assert.deepEqual(Buffer.from(await r.arrayBuffer()),file.subarray(start,end));
  }
  assert.equal((await send(row.downloadUrl,'GET',undefined,true,{Range:'bytes=33-1'})).status,416);
});
