import assert from 'node:assert/strict';
import { createHash, randomBytes } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { existsSync, readFileSync } from 'node:fs';
import test from 'node:test';
import { Miniflare, convertV4MiniflareOptions } from 'miniflare';
import { axml, zip } from './fixture.mjs';
import { readApkManifest } from '../src/apk.mjs';

const origin = 'https://xiaoxiguan.example.org';
const hash = b => createHash('sha256').update(b).digest('hex');
const apkPath = new URL('../../build/app/outputs/flutter-apk/app-release.apk', import.meta.url);
const key = randomBytes(32).toString('hex');
function options({scriptPath='dist/worker.mjs',outboundService}={}) {
  return convertV4MiniflareOptions({
    modules:true, script:readFileSync(scriptPath,'utf8'), cf:false,
    outboundService,
    compatibilityDate:'2026-06-01', compatibilityFlags:['nodejs_compat'],
    bindings:{ ADMIN_KEY_HASH:hash(key) },
    durableObjects:{RELEASES:{className:'ReleaseStore',useSQLite:true}},
  });
}
async function client(t, config) {
  const mf = new Miniflare(options(config));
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
  const revisions = new Map();
  const admin = async (path,method='GET',value,status=200,extra) => {
    const slug = /^apps\/([^/]+)/.exec(path)?.[1];
    const headers = slug && method!=='GET' && revisions.has(slug)
      ? {'X-App-Revision':revisions.get(slug),...extra} : extra;
    const r = await send('/api/admin/'+path,method,value,true,headers);
    const obj = await r.json();
    assert.equal(r.status,status,JSON.stringify(obj));
    if (r.ok) {
      for (const app of obj.apps ?? (obj.app ? [obj.app] : [])) {
        assert.ok(app.revision,app.slug+' needs an app revision');
        revisions.set(app.slug,app.revision);
      }
      if (method==='DELETE' && path==='apps/'+slug) revisions.delete(slug);
    }
    return obj;
  };
  const latest = async slug=>{
    const response=await send(slug ? '/api/apps/'+slug+'/latest' : '/api/android/latest','GET',undefined,false);
    assert.equal(response.status,200);
    return (await response.json()).release;
  };
  const scheduled = async () => {
    const result = await (await mf.getWorker()).scheduled({cron:'17 * * * *'});
    assert.equal(result.outcome,'ok');
  };
  return {send,admin,latest,scheduled,upgrade:()=>mf.setOptions(options())};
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

const initial = {version:'1.0.0',versionCode:1,notes:'首个版本'};
const reader = {slug:'reader',name:'阅读',platform:'android',packageName:'com.example.reader',repo:'demo/Reader'};
const defaultApp = 'xiaoxiguan';
const scoped = slug => 'apps/' + slug + '/releases';

async function expectFile(response, expected) {
  assert.equal(response.status,200);
  assert.equal(response.headers.get('etag'),'"'+hash(expected)+'"');
  assert.equal(Number(response.headers.get('content-length')),expected.length);
  assert.deepEqual(Buffer.from(await response.arrayBuffer()),expected);
}

test('apps keep repo settings, enforce immutable identities and only allow safe deletion',async t=>{
  const {admin,send} = await client(t);
  await admin('apps','GET',undefined,401);
  await admin('login','POST',{key});
  const base = (await admin('apps')).apps.find(a=>a.slug===defaultApp);
  assert.equal(base.packageName,'com.winjay.xingzhi');
  await admin('apps/'+defaultApp,'DELETE',undefined,409);
  await admin('apps/'+defaultApp,'PUT',{...base,packageName:reader.packageName},409);
  for (const invalid of [
    {slug:'9test'}, {slug:'../example'}, {slug:'Abc'}, {slug:'a'}, {slug:'s'.repeat(41)},
    {name:''}, {name:{trim:1}}, {platform:'unknown'}, {packageName:''}, {packageName:{trim:1}},
    {repo:'https://other.example/owner/repo'},
  ]) await admin('apps','POST',{...reader,...invalid},400);
  const {app} = await admin('apps','POST',{...reader,repo:'https://github.com/'+reader.repo},201);
  assert.equal(app.repo,reader.repo);
  assert.equal(app.latestUrl,origin+'/api/apps/reader/latest');
  await admin('apps','POST',reader,409);
  await admin('apps/reader','PUT',{...reader,platform:'ios'},409);
  await admin('apps/reader','PUT',{...reader,slug:'new-slug'},409);
  const edited = {...reader,name:'小读',packageName:'com.example.books',repo:'acme/Book'};
  await admin('apps/reader','PUT',edited);
  const saved=(await admin('apps')).apps.find(a=>a.slug==='reader');
  for (const [k,v] of Object.entries(edited)) assert.equal(saved[k],v,k);
  await admin('apps/reader','DELETE');
  await admin(scoped('reader'),'GET',undefined,404);
  assert.equal((await send(app.latestUrl,'GET',undefined,false)).status,404);
  assert.deepEqual((await admin('apps')).apps.map(a=>a.slug),[defaultApp]);
});

test('upgrading groups only unambiguous platforms and preserves existing endpoints, revisions and sync history',async t=>{
  const {admin,send,latest,upgrade}=await client(t,{scriptPath:'test/ungrouped.mjs'});
  const rows=[
    ['yg-mac','YG-VPN','macos','demo/YG-VPN'],
    ['yg-win','yg-vpn','windows','Demo/yg-vpn'],
    ['other','YG-VPN','linux','demo/other'],
    ['other-name','Other','ios','demo/YG-VPN'],
    ['local-mac','本地','macos',''],
    ['local-win','本地','windows',''],
    ['fork-a','阅读','ios','demo/Reader'],
    ['fork-b','阅读','ios','demo/Reader'],
    ['fork-c','阅读','linux','demo/Reader'],
  ];
  assert.equal((await send('/seed','POST',rows)).status,200);
  await upgrade();
  await admin('login','POST',{key});
  const {apps}=await admin('apps');
  assert.deepEqual(apps.map(a=>a.slug),rows.map(row=>row[0]));
  assert.equal(apps[0].productId,apps[1].productId);
  assert.equal(apps[1].name,apps[0].name);
  assert.equal(new Set(apps.map(a=>a.productId)).size,rows.length-1);
  for (const app of apps) {
    assert.match(app.productId,/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/);
    assert.equal(app.revision,'uid-'+app.slug);
    assert.equal(app.latestUrl,origin+'/api/apps/'+app.slug+'/latest');
    assert.equal(app.sync.status,'current');
  }
  assert.equal((await latest('yg-mac')).id,'active-id');
  assert.equal(await latest('yg-win'),null);
  await upgrade();
  assert.deepEqual((await admin('apps')).apps,apps);
});

test('implicit grouping requires one product match while explicit joins validate identity and platform',async t=>{
  const {admin}=await client(t);
  await admin('login','POST',{key});
  const add=async (data,status=201)=>(await admin('apps','POST',data,status)).app;
  const {productId}=await add(reader);
  const desktop={name:reader.name,slug:'desktop',platform:'macos',repo:'DEMO/reader'};
  assert.equal((await add(desktop)).productId,productId);
  const ios={name:reader.name,slug:'phone',platform:'ios',repo:'demo/iOS',productId};
  await add({...ios,productId:null},400);
  await add({...ios,productId:crypto.randomUUID()},404);
  await add({...ios,name:'旧名称'},409);
  assert.equal((await add(ios)).productId,productId);
  await add({...ios,slug:'repeat'},409);
  const fork=await add({...reader,slug:'fork'});
  assert.notEqual(fork.productId,productId);
  const linux=await add({...desktop,slug:'linux',platform:'linux'});
  assert(![productId,fork.productId].includes(linux.productId));
  await admin('apps/reader','PUT',{...reader,productId:fork.productId},409);
  await admin('apps/phone','DELETE');
  const local=await add({...ios,repo:''});
  assert.equal(local.productId,productId);
  assert.equal(local.autoSync,false);
  await admin('apps/fork','DELETE');
  await add({...ios,slug:'obsolete',productId:fork.productId},404);
});

test('concurrent joins and renames cannot duplicate a platform or overwrite a sibling with stale settings',async t=>{
  const {admin,send}=await client(t);
  await admin('login','POST',{key});
  const {app:base}=await admin('apps','POST',reader,201);
  const ios={platform:'ios',name:reader.name,repo:'demo/iOS',productId:base.productId};
  const joins=await Promise.all(['phone-a','phone-b'].map(slug=>send('/api/admin/apps','POST',{...ios,slug})));
  assert.deepEqual(joins.map(r=>r.status).sort(),[201,409]);
  const {app:phone}=await joins.find(r=>r.ok).json();
  const results=await Promise.all([base,phone].map(app=>send('/api/admin/apps/'+app.slug,'PUT',
    {...app,name:'renamed-'+app.slug},true,{'X-App-Revision':app.revision})));
  assert.deepEqual(results.map(r=>r.status).sort(),[200,409]);
  const {app:winner}=await results.find(r=>r.ok).json();
  const apps=(await admin('apps')).apps.filter(a=>a.productId===base.productId);
  assert.equal(apps.length,2);
  assert.notEqual(apps[0].revision,apps[1].revision);
  for (const [i,old] of [base,phone].entries()) {
    assert.notEqual(apps[i].revision,old.revision);
    assert.deepEqual(apps[i],{...old,name:winner.name,revision:apps[i].revision});
    await admin('apps/'+old.slug,'DELETE',undefined,409,{'X-App-Revision':old.revision});
  }
  await admin('apps/reader','PUT',{...apps[0],repo:'demo/Mobile',autoSync:false});
  assert.deepEqual((await admin(scoped(phone.slug))).app,apps[1]);
  await admin('apps/reader','DELETE');
  assert.deepEqual((await admin(scoped(phone.slug))).app,apps[1]);
});

test('scoped writes and GitHub reads reject stale pages after recreating an app or changing its repo',async t=>{
  const requests=[];
  const {admin,send,latest} = await client(t,{outboundService:async request=>{
    requests.push(request.url);
    return Response.json([]);
  }});
  await admin('login','POST',{key});
  const path='apps/reader', builds=scoped('reader');
  const original=(await admin('apps','POST',reader,201)).app;
  assert.equal((await send('/api/admin/'+builds,'POST',initial)).status,409);
  await admin(path,'DELETE');
  const recreated=(await admin('apps','POST',reader,201)).app;
  assert.notEqual(recreated.revision,original.revision);
  const stale = [original,recreated].map(app=>({'X-App-Revision':app.revision}));
  const checkStale = async (headers,repo)=>{
    await admin(path+'/github','POST',{token:'local-test'},409,headers);
    await admin(path+'/import','POST',{repo,releaseId:1,assetId:2},409,headers);
    await admin(path,'PUT',reader,409,headers);
    await admin(path,'DELETE',undefined,409,headers);
    await admin(builds,'POST',initial,409,headers);
  };
  await checkStale(stale[0],recreated.repo);
  const edited=(await admin(path,'PUT',{...reader,repo:'demo/Books'})).app;
  assert.notEqual(edited.revision,recreated.revision);
  await checkStale(stale[1],edited.repo);
  assert.deepEqual(requests,[]);
  assert.deepEqual(await admin(builds),{app:edited,releases:[]});
  const {release} = await admin(builds,'POST',initial,201);
  const draft=builds+'/'+release.id, apk=zip(axml({pkg:reader.packageName}));
  for (const headers of stale) {
    await admin(draft+'/apk','PUT',apk,409,headers);
    await admin(draft,'DELETE',undefined,409,headers);
  }
  await admin(draft+'/apk','PUT',apk);
  for (const headers of stale) await admin(draft+'/publish','POST',{currentId:null},409,headers);
  assert.equal(await latest('reader'),null);
  await admin(draft+'/publish','POST',{currentId:null});
  for (const headers of stale) await admin(draft+'/withdraw','POST',{currentId:release.id},409,headers);
  assert.equal((await latest('reader')).id,release.id);
});

test('Android apps isolate identical build numbers, uploads, permissions and active releases',async t=>{
  const {admin,send,latest} = await client(t);
  await admin('login','POST',{key});
  await admin('apps','POST',reader,201);
  const a = scoped(defaultApp), b = scoped('reader');
  await admin(a);
  const first = (await admin('releases','POST',initial,201)).release;
  const second = (await admin(b,'POST',initial,201)).release;
  const x = a+'/'+first.id, y = b+'/'+second.id;
  const xApk = zip(axml()), yApk = zip(axml({pkg:reader.packageName}));
  await admin(a,'POST',initial,409);
  await admin(b,'POST',initial,409);
  await admin('apps/reader','DELETE',undefined,409);
  for (const [path,file] of [[x,yApk],[y,xApk]]) {
    await admin(path+'/apk','PUT',file,422);
  }
  await admin(b+'/'+first.id+'/apk','PUT',yApk,404);
  await admin('releases/'+second.id,'DELETE',undefined,404);
  const original=(await admin(x+'/apk','PUT',xApk)).release;
  const custom=(await admin(y+'/apk','PUT',yApk)).release;
  assert.equal(original.downloadUrl,origin+'/api/apps/'+defaultApp+'/download/'+first.id);
  assert.equal(custom.downloadUrl,origin+'/api/apps/reader/download/'+second.id);
  await admin('apps/reader','PUT',{...reader,packageName:'com.example.altered'},409);
  await admin('apps/reader','PUT',{...reader,repo:'acme/Books',name:'新阅读'});
  assert.equal(await latest('reader'),null);
  await admin(x+'/publish','POST',{currentId:null});
  await admin(y+'/publish','POST',{currentId:null});
  assert.equal((await latest()).id,first.id);
  assert.equal((await latest(defaultApp)).id,first.id);
  assert.equal((await latest('reader')).id,second.id);
  for (const path of ['/api/android/download/'+second.id,'/api/apps/reader/download/'+first.id]) {
    for (const loggedIn of [false,true]) {
      assert.equal((await send(path,'GET',undefined,loggedIn)).status,404);
    }
  }
  await admin(a+'/'+second.id+'/withdraw','POST',{currentId:first.id},404);
  await admin(b+'/'+first.id+'/publish','POST',{currentId:second.id},404);
  await admin(y+'/withdraw','POST',{currentId:first.id},409);
  const response = await send(custom.downloadUrl,'GET',undefined,false);
  assert.equal(response.headers.get('content-disposition'),
    `attachment; filename="reader-${initial.version}-${initial.versionCode}.apk"`);
  await expectFile(response,yApk);
  await admin(y+'/withdraw','POST',{currentId:second.id});
  assert.equal(await latest('reader'),null);
  assert.equal((await send(custom.downloadUrl,'GET',undefined,false)).status,404);
  await expectFile(await send(original.downloadUrl,'GET',undefined,false),xApk);
  assert.deepEqual((await admin(a)).releases.map(r=>r.id),[first.id]);
  assert.deepEqual((await admin(b)).releases.map(r=>r.id),[second.id]);
  await admin(y+'/publish','POST',{currentId:null});
  await admin(x+'/withdraw','POST',{currentId:first.id});
  assert.equal(await latest(),null);
  assert.equal((await latest('reader')).id,second.id);
});

test('GitHub imports only the selected APK as a private draft and rejects stale, duplicate or corrupt imports',async t=>{
  const apk = zip(axml({pkg:reader.packageName,code:7,name:'1.2.3'}));
  const bad = zip(axml({pkg:reader.packageName,code:8,name:'1.2.4'}));
  const upstream = {id:42,draft:false,tag_name:'v1.2.3',body:' 改进阅读体验 ',assets:[
    {id:10,name:'other.apk',size:bad.length,digest:'sha256:'+hash(apk)},
    {id:11,name:'arm64.apk',size:apk.length,digest:'sha256:'+hash(apk)},
  ]};
  const token='local-mock-token', calls=[];
  const base='https://api.github.com/repos/'+reader.repo+'/releases';
  const cdn='https://release-assets.githubusercontent.com/test/arm64.apk';
  const {admin,latest,send} = await client(t,{outboundService:async request=>{
    calls.push([request.url,request.headers.get('authorization')]);
    switch (request.url) {
      case base+'?per_page=20&page=1': return Response.json([upstream]);
      case base+'/42': return Response.json(upstream);
      case base+'/assets/10': return new Response(bad);
      case base+'/assets/11': return Response.redirect(cdn,302);
      case cdn: return new Response(apk);
      default: return new Response(null,{status:404});
    }
  }});
  await admin('login','POST',{key});
  await admin('apps','POST',reader,201);
  const [row]=(await admin('apps/reader/github','POST',{token})).releases;
  assert.deepEqual(row.assets.map(a=>a.name),['other.apk','arm64.apk']);
  const selected = {repo:reader.repo,token,releaseId:row.id,assetId:row.assets[1].id};
  const path='apps/reader/import';
  await admin('apps/reader','PUT',{...reader,repo:'demo/Books'});
  await admin(path,'POST',selected,409);
  assert.equal(calls.length,1);
  await admin('apps/reader','PUT',reader);
  const {release}=await admin(path,'POST',selected,201);
  assert.deepEqual(calls.slice(1),[
    [base+'/42','Bearer '+token],[base+'/assets/11','Bearer '+token],[cdn,null],
  ]);
  assert.equal(release.version,'1.2.3');
  assert.equal(release.versionCode,7);
  assert.equal(release.notes,upstream.body.trim());
  assert.equal(release.sha256,hash(apk));
  assert.equal(release.size,apk.length);
  assert.equal(release.status,'draft');
  assert.equal(await latest('reader'),null);
  assert.equal((await send(release.downloadUrl,'GET',undefined,false)).status,404);
  await admin(path,'POST',selected,409);
  await admin(path,'POST',{...selected,assetId:row.assets[0].id},422);
  assert.deepEqual((await admin(scoped('reader'))).releases,[release]);
  await expectFile(await send(release.downloadUrl),apk);
});

test('public GitHub selections skip Worker API calls and import only the configured repo asset',async t=>{
  const apk=zip(axml({pkg:reader.packageName,code:7,name:'1.2.3'}));
  const download='https://github.com/demo/Reader/releases/download/v1.2.3/app.apk';
  const cdn='https://release-assets.githubusercontent.com/test/app.apk';
  const requests=[];
  const {admin,latest,send}=await client(t,{outboundService:async request=>{
    requests.push([request.url,request.headers.get('authorization')]);
    if (request.url===download) return Response.redirect(cdn,302);
    if (request.url===cdn) return new Response(apk);
    return new Response(null,{status:404});
  }});
  await admin('login','POST',{key});
  await admin('apps','POST',reader,201);
  const result=await admin('apps/reader/github','POST',{viaBrowser:true});
  assert.deepEqual(result,{repo:reader.repo});
  assert.deepEqual(requests,[]);

  const publicAsset={tag:'v1.2.3',name:'app.apk',size:apk.length,digest:'sha256:'+hash(apk),notes:'阅读体验优化'};
  const selected={repo:result.repo,releaseId:42,assetId:11,publicAsset};
  const path='apps/reader/import';
  await admin(path,'POST',{...selected,token:'local-test'},400);
  await admin(path,'POST',{...selected,repo:'demo/Other'},409);
  assert.deepEqual(requests,[]);
  await admin(path,'POST',{...selected,publicAsset:{...publicAsset,digest:'sha256:'+'0'.repeat(64)}},422);
  assert.deepEqual((await admin(scoped('reader'))).releases,[]);
  requests.length=0;
  const {release}=await admin(path,'POST',selected,201);
  assert.deepEqual(requests,[[download,null],[cdn,null]]);
  assert.equal(release.status,'draft');
  assert.equal(release.version,'1.2.3');
  assert.equal(release.versionCode,7);
  assert.equal(release.notes,publicAsset.notes);
  assert.equal(release.sha256,hash(apk));
  assert.equal(await latest('reader'),null);
  await expectFile(await send(release.downloadUrl),apk);
});

const releaseApi = repo=>'https://api.github.com/repos/'+repo+'/releases';
const syncPath = 'apps/reader/sync';
const readerApk = fields => zip(axml({pkg:reader.packageName,name:'1.2.3',code:7,...fields}));
function githubRow(tag, file, id=42) {
  return {
    id,tag_name:tag,draft:false,prerelease:false,body:' 改进阅读体验 ',
    assets:file ? [{id:id+1,name:'app-arm64.apk',size:file.length,state:'uploaded',digest:'sha256:'+hash(file)}] : [],
  };
}

test('pulls require a session and current revision and never overwrite or publish a draft', async t=>{
  const apk = readerApk();
  const base = releaseApi(reader.repo), calls=[];
  const candidate = githubRow('android-v1.2.3-7',apk);
  let rows=[{...candidate,draft:true},{...candidate,prerelease:true}];
  const {admin,send,latest}=await client(t,{outboundService:async req=>{
    calls.push([req.url,req.headers.get('authorization')]);
    if (req.url===base+'?per_page=20&page=1') return Response.json(rows);
    if (req.url===base+'/assets/43') return new Response(apk);
    return new Response(null,{status:404});
  }});
  await admin(syncPath,'POST',{},401);
  await admin('login','POST',{key});
  const {app}=await admin('apps','POST',reader,201);
  assert.equal(app.autoSync,true);
  assert.equal(app.sync,null);
  await admin(syncPath,'POST',{},409,{'X-App-Revision':'expired'});
  await admin(syncPath,'POST',{},403,{origin:'https://other.example.org'});
  assert.equal(calls.length,0);
  const builds=scoped(reader.slug);
  const active=(await admin(builds,'POST',initial,201)).release;
  await admin(builds+'/'+active.id+'/apk','PUT',readerApk({code:1,name:initial.version}));
  await admin(builds+'/'+active.id+'/publish','POST',{currentId:null});
  assert.equal((await admin(syncPath,'POST',{})).sync.status,'empty');
  rows.push(candidate);
  const {sync,app:updated,release}=await admin(syncPath,'POST',{});
  assert.equal(sync.status,'imported');
  assert.equal(sync.tag,candidate.tag_name);
  assert.ok(Number.isFinite(Date.parse(sync.checkedAt)));
  assert.ok(sync.message);
  assert.deepEqual(updated.sync,sync);
  assert.equal(release.status,'draft');
  assert.equal(release.version,'1.2.3');
  assert.equal(release.versionCode,7);
  assert.equal(release.sha256,hash(apk));
  assert.equal(release.notes,candidate.body.trim());
  assert.equal((await send(release.downloadUrl,'GET',undefined,false)).status,404);
  await expectFile(await send(release.downloadUrl),apk);
  assert.equal((await admin(syncPath,'POST',{})).sync.status,'current');
  rows=[githubRow('android-v1.2.2-6',readerApk({name:'1.2.2',code:6}),80)];
  assert.equal((await admin(syncPath,'POST',{})).sync.status,'current');
  assert.equal(calls.filter(([url])=>url.includes('/assets/')).length,1);
  assert(calls.every(([,header])=>header===null));
  assert.deepEqual((await admin(builds)).releases.map(r=>r.id),[release.id,active.id]);
  assert.equal((await latest(reader.slug)).id,active.id);
  assert.equal(await latest(),null);
  await admin('apps/reader','PUT',{...reader,repo:'demo/Books'});
  assert.equal((await admin(builds)).app.sync,null);
  assert.equal((await latest(reader.slug)).id,active.id);
});

test('concurrent pulls are rejected and changing repos invalidates the pending download',async t=>{
  const started=Promise.withResolvers(), resume=Promise.withResolvers();
  const apk=readerApk();
  const {admin,latest}=await client(t,{outboundService:async req=>{
    if (req.url.includes('/assets/')) {
      started.resolve();
      await resume.promise;
      return new Response(apk);
    }
    return Response.json([githubRow('v1.2.3',apk)]);
  }});
  await admin('login','POST',{key});
  await admin('apps','POST',reader,201);
  const pending=admin(syncPath,'POST',{},409);
  await started.promise;
  try {
    await admin(syncPath,'POST',{},409);
    await admin('apps/reader','PUT',{...reader,repo:'demo/Updated'});
  } finally {
    resume.resolve();
  }
  await pending;
  const {app,releases}=await admin(scoped(reader.slug));
  assert.equal(app.sync,null);
  assert.deepEqual(releases,[]);
  assert.equal(await latest(reader.slug),null);
});

test('automatic checks do not restore a deleted draft, an explicit pull can restore it',async t=>{
  const apk=readerApk();
  const {admin,scheduled}=await client(t,{outboundService:async req=>{
    if (!req.url.startsWith(releaseApi(reader.repo))) return Response.json([]);
    if (req.url.includes('/assets/')) return new Response(apk);
    return Response.json([githubRow('v1.2.3',apk)]);
  }});
  await admin('login','POST',{key});
  await admin('apps','POST',reader,201);
  await scheduled();
  const builds=scoped(reader.slug);
  const {releases:[draft]}=await admin(builds);
  assert.equal(draft.status,'draft');
  await admin(builds+'/'+draft.id,'DELETE');
  await scheduled();
  assert.deepEqual((await admin(builds)).releases,[]);
  assert.equal((await admin(syncPath,'POST',{})).sync.status,'imported');
});

test('Android pull rejects mismatched package, version, build or digest, then retries cleanly',async t=>{
  const base=releaseApi(reader.repo);
  let file,remote;
  const {admin,latest}=await client(t,{outboundService:async req=>{
    if (req.url===base+'?per_page=20&page=1') return Response.json([remote]);
    if (req.url===base+'/assets/43') return new Response(file);
    return new Response(null,{status:404});
  }});
  await admin('login','POST',{key});
  await admin('apps','POST',reader,201);
  for (const mismatch of [{pkg:'com.other.app'},{name:'1.2.4'},{code:8},null]) {
    file=readerApk(mismatch);
    remote=githubRow('android-v1.2.3-7',file);
    if (!mismatch) remote.assets[0].digest='sha256:'+'0'.repeat(64);
    const result=await admin(syncPath,'POST',{},422);
    assert.ok(result.error);
    const state=await admin(scoped(reader.slug));
    assert.deepEqual(state.releases,[]);
    assert.equal(state.app.sync.status,'error');
    assert.equal(await latest(reader.slug),null);
  }
  remote=githubRow('android-v1.2.3-7',file);
  assert.equal((await admin(syncPath,'POST',{})).sync.status,'imported');
});

test('cron pulls each enabled repository independently and assigns a missing external build number once',async t=>{
  const repo='demo/ReaderDesktop', calls=[];
  const {admin,latest,scheduled}=await client(t,{outboundService:async req=>{
    calls.push(req.url);
    if (req.url.startsWith(releaseApi('winjayzwj/Xingzhi')+'?')) return new Response(null,{status:429});
    if (req.url.startsWith(releaseApi(repo)+'?')) return Response.json([
      githubRow('android-v1.0.4-5'),githubRow('v1.1.0'),
    ]);
    return Response.json([]);
  }});
  await admin('login','POST',{key});
  const desktop={platform:'windows',slug:'desktop',name:'阅读桌面版',repo};
  const builds=scoped(desktop.slug);
  await admin('apps','POST',desktop,201);
  await admin(builds,'POST',{...initial,versionCode:17,externalUrl:'https://example.org/release'},201);
  const paused=(await admin('apps','POST',{...reader,autoSync:false},201)).app;
  const local=(await admin('apps','POST',{...desktop,slug:'local',repo:''},201)).app;
  assert.equal(paused.autoSync,false);
  assert.equal(local.autoSync,false);
  await scheduled();
  const all=(await admin('apps')).apps;
  assert.equal(all.find(a=>a.slug===defaultApp).sync.status,'error');
  assert.equal(all.find(a=>a.slug===desktop.slug).sync.status,'imported');
  assert.deepEqual(calls.sort(),[
    'https://github.com/winjayzwj/Xingzhi/releases',
    ...['winjayzwj/Xingzhi',repo].map(r=>releaseApi(r)+'?per_page=20&page=1'),
  ].sort());
  const [draft]=(await admin(builds)).releases;
  assert.equal(draft.status,'draft');
  assert.equal(draft.version,'1.1.0');
  assert.equal(draft.versionCode,18);
  assert.equal(draft.downloadUrl,'https://github.com/'+repo+'/releases/tag/v1.1.0');
  assert.equal(await latest(desktop.slug),null);
  assert.equal((await admin('apps/desktop/sync','POST',{})).sync.status,'current');
  assert.deepEqual((await admin(builds)).releases.map(r=>r.versionCode),[18,17]);
  assert.equal((await admin(syncPath,'POST',{})).sync.status,'empty');
  assert(calls.at(-1).startsWith(releaseApi(reader.repo)+'?'));
  await admin('apps/local/sync','POST',{},400);
});

test('platforms in one product sync, publish and retain their own active versions across renames',async t=>{
  const product={name:'YG-VPN',repo:'demo/YG-VPN'};
  const {admin,scheduled,latest}=await client(t,{outboundService:async req=>Response.json(
    req.url.startsWith(releaseApi(product.repo)+'?')
      ? [githubRow('macos-v1.0.14'),githubRow('windows-v1.0.13',null,44)] : []
  )});
  await admin('login','POST',{key});
  const endpoints=['macos','windows'];
  for (const platform of endpoints) await admin('apps','POST',{...product,slug:'yg-'+platform,platform},201);
  await scheduled();
  const mac=(await admin(scoped('yg-macos'))).app;
  const win=(await admin(scoped('yg-windows'))).app;
  assert.equal(mac.productId,win.productId);
  for (const app of [mac,win]) {
    const path=scoped(app.slug);
    const {releases:[draft]}=await admin(path);
    assert.equal(app.sync.status,'imported');
    assert.equal(draft.version,app===mac?'1.0.14':'1.0.13');
    assert.equal(draft.versionCode,1);
    assert.equal(await latest(app.slug),null);
    await admin(path+'/'+draft.id+'/publish','POST',{currentId:null});
    await admin('apps/'+app.slug,'DELETE',undefined,409);
  }
  await admin('apps/'+mac.slug,'PUT',{...mac,name:'新版',repo:'demo/Another',autoSync:false});
  assert.deepEqual((await admin(scoped(win.slug))).app.sync,win.sync);
  assert.equal((await latest(mac.slug)).version,'1.0.14');
  assert.equal((await latest(win.slug)).version,'1.0.13');
});

test('scheduled Android pulls work without an admin cookie and cannot reuse a previous repository',async t=>{
  const apk=readerApk(), calls=[];
  const {admin,send,latest,scheduled}=await client(t,{outboundService:async req=>{
    calls.push(req.url);
    const repo=releaseApi('demo/Books');
    if (req.url===repo+'?per_page=20&page=1') return Response.json([githubRow('v1.2.3',apk)]);
    if (req.url===repo+'/assets/43') return new Response(apk);
    return Response.json([]);
  }});
  await admin('login','POST',{key});
  const {app}=await admin('apps','POST',reader,201);
  await admin('apps/reader','PUT',{...reader,repo:'demo/Books'});
  await admin(syncPath,'POST',{},409,{'X-App-Revision':app.revision});
  await scheduled();
  assert(!calls.some(url=>url.startsWith(releaseApi(reader.repo))));
  assert.equal(calls.filter(url=>url.endsWith('/assets/43')).length,1);
  const {app:current,releases}=await admin(scoped(reader.slug));
  assert.equal(current.sync.status,'imported');
  assert.equal(releases.length,1);
  assert.equal(releases[0].status,'draft');
  assert.equal(releases[0].versionCode,7);
  assert.equal(releases[0].sha256,hash(apk));
  assert.equal(await latest(reader.slug),null);
  await admin('logout','POST',{});
  await admin(syncPath,'POST',{},401);
  assert.equal((await send('/api/apps/reader/sync','POST',{},false)).status,404);
});

test('external distributions publish only HTTPS links without APKs',async t=>{
  const {admin,latest,send} = await client(t);
  await admin('login','POST',{key});
  const platforms = ['ios','macos','windows','linux','web','other'];
  for (const platform of platforms) {
    const slug = 'reader-'+platform, path=scoped(slug);
    await admin('apps','POST',{slug,name:'阅读 '+platform,platform},201);
    if (platform==='ios') {
      for (const externalUrl of [undefined,'javascript:alert(1)','http://example.org','/relative','//example.org']) {
        await admin(path,'POST',{...initial,externalUrl},400);
      }
    }
    const externalUrl = 'https://downloads.example.org/'+platform+'/1.0.0';
    const {release} = await admin(path,'POST',{...initial,externalUrl},201);
    assert.equal(release.size,0);
    assert.equal(release.downloadUrl,externalUrl);
    await admin(path+'/'+release.id+'/apk','PUT',zip(axml()),400);
    assert.equal(await latest(slug),null);
    await admin(path+'/'+release.id+'/publish','POST',{currentId:null});
    assert.equal((await latest(slug)).downloadUrl,externalUrl);
    assert.equal((await send('/api/apps/'+slug+'/download/'+release.id,'GET',undefined,false)).status,404);
  }
  assert.equal(await latest(),null);
});

// V1_WORKER must point to a previously built, standalone single-app bundle.
// Replace only the script, keeping Miniflare's running namespace and SQLite.
test('upgrade preserves single-app drafts, bytes, release IDs and legacy Android routes',
  {skip:!process.env.V1_WORKER && 'Set V1_WORKER to the v1 worker bundle'},async t=>{
  const {admin,send,latest,upgrade} = await client(t,{scriptPath:process.env.V1_WORKER});
  await admin('login','POST',{key});
  await admin('apps','GET',undefined,404);
  const draft=(await admin('releases','POST',initial,201)).release;
  const file=zip(axml());
  const before=(await admin('releases/'+draft.id+'/apk','PUT',file)).release;
  await upgrade();
  const path = scoped(defaultApp);
  await admin(path);
  const [after] = (await admin('releases')).releases;
  for (const k of ['id','version','versionCode','notes','status','createdAt','size','sha256','downloadUrl']) {
    assert.equal(after[k],before[k],k);
  }
  assert.equal(await latest(),null);
  assert.equal((await send(before.downloadUrl,'GET',undefined,false)).status,404);
  await expectFile(await send(before.downloadUrl),file);
  await admin('apps','POST',reader,201);
  await admin(scoped('reader'),'POST',initial,201);
  await admin(path+'/'+draft.id+'/publish','POST',{currentId:null});
  await upgrade();
  assert.equal((await latest()).downloadUrl,before.downloadUrl);
  assert.equal((await latest(defaultApp)).id,draft.id);
  assert.equal((await admin('releases')).releases.length,1);
  assert.equal((await admin(scoped('reader'))).releases.length,1);
  await expectFile(await send(before.downloadUrl,'GET',undefined,false),file);
});
