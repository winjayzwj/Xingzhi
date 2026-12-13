import assert from 'node:assert/strict';
import test from 'node:test';
import { GitHubError, normalizeRepo, listReleases, downloadApk, downloadPublicApk } from '../src/github.mjs';

const repo = 'winjayzwj/Xingzhi';
const root = 'https://api.github.com/repos/' + repo + '/releases';
const token = 'example-read-token';
const asset = {id: 42, name: '小习惯.APK', size: 4, state: 'uploaded', digest: 'sha256:' + 'A'.repeat(64)};
const release = {id: 7, tag_name: 'v1', name: '测试版', body: '改进统计', draft: false,
  prerelease: true, assets: [asset, {id: 2, name: 'sources.zip', size: 100}]};
const redirect = url => new Response(null, {status: 302, headers: {Location: url}});
const resolve = value => Response.json(value);

// Record requests outside the mock so a failed assertion can't be mistaken for
// a network exception caught by the production code.
function responses(t, ...answers) {
  const calls = [];
  t.mock.method(globalThis, 'fetch', async (url, init) => {
    calls.push({url, headers: new Headers(init.headers), redirect: init.redirect, cache: init.cache, credentials: init.credentials});
    const res = answers.shift();
    if (res instanceof Response) return res;
    throw new Error('private.example/' + token);
  });
  return calls;
}
const safe = status => e => {
  assert(e instanceof GitHubError);
  assert.equal(e.status, status);
  assert.doesNotMatch(e.message, /example-read-token|private\.example|https?:\/\//);
  return true;
};

test('normalizes only bare GitHub coordinates or literal HTTPS GitHub repository URLs', () => {
  for (const value of [null, undefined, '', ' ']) assert.equal(normalizeRepo(value), '');
  for (const value of [repo, '  ' + repo + '  ', repo + '.git', 'https://github.com/' + repo,
    'HTTPS://GitHub.COM/' + repo + '.git/', repo + '/']) assert.equal(normalizeRepo(value), repo);
  assert.equal(normalizeRepo('abc-3/.github'), 'abc-3/.github');
  for (const value of [123, {}, 'owner', 'git@github.com:' + repo, 'http://github.com/' + repo,
    'https://github.com.private.example/' + repo, 'https://user@github.com/' + repo, 'https://github.com:443/' + repo,
    repo + '/releases', repo + '?token=secret', repo + '#', 'a/./b', 'a/..', 'a/..git', 'a/b%2fc', 'a/back\\slash',
    'https://github.com/a/%2e%2e/b', 'https://github.com/a/d/../b', 'a/b c', 'a/.git', 'a/b.git.git']) {
    assert.throws(() => normalizeRepo(value), safe(400));
  }
});

test('only explicit calls use the optional token, invalid inputs never trigger requests', async t => {
  const calls = responses(t, resolve([release]), resolve([release]));
  await assert.rejects(listReleases(' ', token), safe(400));
  await assert.rejects(listReleases(repo, 'token\r\nnew:bad'), safe(400));
  for (const bad of [0, -1, 1.1, Number.MAX_SAFE_INTEGER + 1, '../7', '7']) {
    await assert.rejects(downloadApk(repo, token, bad, 42), safe(400));
    await assert.rejects(downloadApk(repo, token, 7, bad), safe(400));
  }
  assert.equal(calls.length, 0);
  await listReleases(repo, token);
  await listReleases(repo);
  assert.equal(calls[0].headers.get('Authorization'), 'Bearer ' + token);
  assert(!calls[1].headers.has('Authorization'));
  assert(calls.every(call => call.redirect === 'manual' && call.cache === 'no-store'));
});

test('keeps 20 non-drafts including prereleases, strips external URLs and ignores Link targets', async t => {
  const first = [ {...release, draft:true}, {...release, body:'好'.repeat(1999) + '🐼',
    html_url:'https://private.example/', assets:[...release.assets,{...asset,state:'starter'}]} ];
  const rest = Array.from({length: 20}, (_, i) => ({...release,id:100 + i, tag_name:'v' + i, name:null}));
  const calls = responses(t, Response.json(first, {headers:{Link:'<https://private.example/>; rel="next"'}}), resolve(rest));
  const list = await listReleases(repo, token);
  assert.equal(list.length, 20);
  assert.deepEqual(list[0], {id:7, tag:'v1', name:release.name, notes:'好'.repeat(1999),
    url:'https://github.com/' + repo + '/releases/tag/v1', assets:[{id:42,name:asset.name,size:4}]});
  assert.equal(list.at(-1).id, 118);
  assert.equal(list[1].name, 'v0');
  assert.deepEqual(calls.map(c => c.url), [root+'?per_page=20&page=1',root+'?per_page=20&page=2']);
});

test('rechecks membership, ignores embedded URLs, never sends credentials to a signed CDN URL', async t => {
  const location = 'https://release-assets.githubusercontent.com/file.apk?signature=private';
  const calls = responses(t, resolve({...release,assets:[{...asset,url:'https://private.example'}]}),
    redirect(location), new Response('abcd'));
  const {body,notes,size,sha256} = await downloadApk(repo,token,7,42);
  assert.equal(await new Response(body).text(), 'abcd');
  assert.equal(notes, release.body);
  assert.equal(size, 4);
  assert.equal(sha256, 'a'.repeat(64));
  assert.deepEqual(calls.map(c => c.url), [root+'/7',root+'/assets/42',location]);
  assert.equal(calls[1].headers.get('accept'), 'application/octet-stream');
  assert.equal(calls[1].headers.get('authorization'), 'Bearer ' + token);
  assert(!calls[2].headers.has('authorization'));
  assert(calls.every(c => c.redirect === 'manual'));
});

test('direct download accepts missing digest and rejects mismatched declared or streamed size', async t => {
  const noDigest = {...release,assets:[{...asset,digest:null}]};
  responses(t,resolve(noDigest),new Response('data'),resolve(release),new Response('abcd',{headers:{'content-length':'5'}}),
    resolve(release),new Response('abc'),resolve(release),new Response('abcde'));
  const direct = await downloadApk(repo,'',7,42);
  assert.equal(direct.sha256,null);
  assert.equal(await new Response(direct.body).text(),'data');
  await assert.rejects(downloadApk(repo,token,7,42),safe(502));
  for (let i = 0; i < 2; i++) {
    const {body} = await downloadApk(repo,token,7,42);
    await assert.rejects(new Response(body).text(),safe(502));
  }
});

test('untrusted redirects never receive any request, including on the second hop', async t => {
  const blocked = ['http://objects.githubusercontent.com/apk','https://evil.githubusercontent.com/file',
    'https://release-assets.githubusercontent.com.private.example/file','https://objects.githubusercontent.com:444/a',
    'https://objects.githubusercontent.com@private.example/', 'https://bad@objects.githubusercontent.com/',
    'file:///etc/hosts', '//private.example/file', 'not-a-url'];
  const calls = responses(t,...blocked.flatMap(url => [resolve(release),redirect(url)]),
    resolve(release),redirect('https://objects.githubusercontent.com/file'),redirect('https://private.example/'));
  for (let i = 0; i < blocked.length + 1; i++) {
    await assert.rejects(downloadApk(repo, token, 7, 42),safe(502));
  }
  assert.equal(calls.length, 2 * blocked.length + 3);
  assert(calls.slice(0,-1).every(c => c.url.startsWith(root + '/')));
  assert(!calls.at(-1).headers.has('authorization'));
});

test('draft, foreign, non-APK, invalid digest, empty or oversized assets never start streaming', async t => {
  const cases = [[{draft:true},404],[{id:8},404],[{assets:[]},404],
    ...[[{id:43},404],[{name:'release.apk.zip'},404],[{state:'starter'},404],[{digest:'sha256:bad'},502],
      [{size:0},413],[{size:64*1024*1024+1},413]].map(([fields,status]) => [{assets:[{...asset,...fields}]},status])];
  const calls = responses(t,...cases.map(([row]) => resolve({...release,...row})));
  for (const [,status] of cases) await assert.rejects(downloadApk(repo,token,7,42),safe(status));
  assert(calls.every(c => c.url === root + '/7'));
});

test('no error leaks upstream URLs, response bodies, network details or a token', async t => {
  const statuses = [[401,403],[404,404],[429,429],[500,502]];
  responses(t,...statuses.map(([status]) => new Response('secret ' + token,{status})),
    redirect('https://private.example/'),new Response('malformed ' + token));
  for (const [,status] of [...statuses, [0,502], [0,502], [0,502]]) {
    await assert.rejects(listReleases(repo,token),safe(status));
  }
});

const publicAsset = {tag:'v1.0.0+测试', name:'小习惯 arm64.APK', size:4, digest:null, notes:' 更新体验 '};
const cdn = 'https://release-assets.githubusercontent.com/file.apk?signature=private';

test('anonymous APK uses the configured repository and two encoded segments, with no cookies or auth', async t => {
  const calls = responses(t,redirect(cdn),new Response('data'),redirect(cdn),new Response('data'));
  for (const digest of [null, asset.digest]) {
    const result = await downloadPublicApk('https://github.com/' + repo + '.git/',{...publicAsset,digest});
    assert.equal(result.sha256,digest ? 'a'.repeat(64) : null);
    assert.equal(result.notes,'更新体验');
    assert.equal(result.size,4);
    assert.equal(await new Response(result.body).text(),'data');
  }
  const url = 'https://github.com/' + repo + '/releases/download/' +
    encodeURIComponent(publicAsset.tag) + '/' + encodeURIComponent(publicAsset.name);
  assert.deepEqual(calls.map(c => c.url),[url,cdn,url,cdn]);
  for (const call of calls) {
    assert.equal(call.credentials,'omit');
    assert.equal(call.redirect,'manual');
    assert(!call.headers.has('authorization') && !call.headers.has('cookie'));
  }
});

test('anonymous selection rejects traversal, injected URLs or headers and malformed metadata before any fetch', async t => {
  const calls = responses(t);
  for (const bad of ['','https://private.example/org/repo','org/../repo']) {
    await assert.rejects(downloadPublicApk(bad,publicAsset),safe(400));
  }
  for (const value of [null, [], {}, 'foo']) await assert.rejects(downloadPublicApk(repo,value),safe(400));
  for (const segment of ['..','.', 'a/b','a\\b','x%2Fy','x%252Fy','%2e%2e','x?query','x#hash',
    'https://private.example','a\r\nb','x\0','a\u202Eb','\ud800','a'.repeat(257)]) {
    await assert.rejects(downloadPublicApk(repo,{...publicAsset,tag:segment}),safe(400));
    await assert.rejects(downloadPublicApk(repo,{...publicAsset,name:segment+'.apk'}),safe(400));
  }
  for (const fields of [{tag:null},{name:'bad.apk.zip'},{name:'bad.apk\n'},{name:2},{digest:'sha256:abc'},
    {notes:42},{notes:'x'.repeat(2001)},{digest:undefined},{token},{url:cdn},{headers:{Cookie:token}}]) {
    await assert.rejects(downloadPublicApk(repo,{...publicAsset,...fields}),safe(400));
  }
  for (const size of [0,-1,1.5,64*1024*1024+1,'4',null]) {
    await assert.rejects(downloadPublicApk(repo,{...publicAsset,size}),safe(413));
  }
  assert.equal(calls.length,0);
});

test('anonymous download rejects HTML, wrong sizes and untrusted or looping redirects at each hop', async t => {
  const blocked = redirect('https://private.example/file');
  const calls = responses(t,new Response('html'),blocked,redirect(cdn),
    redirect('https://release-assets.githubusercontent.com.private.example/file'),
    redirect(cdn),redirect(cdn),redirect(cdn),
    redirect(cdn),new Response('data',{headers:{'content-length':'3'}}),redirect(cdn),new Response('short'));
  for (let i = 0; i < 5; i++) await assert.rejects(downloadPublicApk(repo,publicAsset),safe(502));
  const {body} = await downloadPublicApk(repo,publicAsset);
  await assert.rejects(new Response(body).text(),safe(502));
  assert.equal(calls.length,11);
  assert(calls.every(c => c.url.startsWith('https://github.com/'+repo+'/releases/download/') || c.url === cdn));
});
