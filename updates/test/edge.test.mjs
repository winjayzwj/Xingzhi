import assert from 'node:assert/strict';
import test from 'node:test';
import edge from '../edge/_worker.js';

const origin = 'https://xingzhi-releases-winjayzwj.pages.dev';
const id = '54392239-d43d-40ec-b60d-171ca4ec9f2c';
const routes = ['/api/apps/reader-android', '/api/android'];
const untrusted = {
  Cookie: '__Host-xh-session=demo', Authorization: 'Bearer demo',
  'X-Requested-With': 'SmallHabits', 'X-App-Revision': 'demo',
  Origin: 'https://other.example', 'X-Forwarded-Host': 'other.example',
  'X-API-Key': 'demo', 'Proxy-Authorization': 'Bearer demo',
};

test('public latest requests use the canonical origin without client credentials', async () => {
  for (const base of routes) {
    const path = base + '/latest';
    // A synthetic incoming URL exercises userinfo even though browsers reject it.
    const incoming = {url: 'https://user:pass@other.example:8443' + path,
      method: 'GET', headers: new Headers(untrusted)};
    const result = Response.json({release:null});
    const response = await edge.fetch(incoming, {CENTER:{fetch(request) {
      assert.equal(request.url, origin + path);
      assert.equal(request.method, 'GET');
      assert.deepEqual([...request.headers], []);
      return result;
    }}});
    assert.equal(response, result);
  }
});

test('APK HEAD and ranged GET preserve download metadata and forward only Range', async () => {
  for (const base of routes) {
    const path = base + '/download/' + id;
    for (const method of ['GET', 'HEAD']) {
      const range = method === 'GET';
      const headers = {...untrusted, ...(range && {Range:'bytes=2-4'})};
      const incoming = new Request('https://other.example' + path, {method, headers});
      const result = new Response(range ? 'apk' : null, {
        status:range ? 206 : 200,
        headers:{ETag:'"abc"', 'Content-Length':range ? '3' : '7',
          ...(range && {'Content-Range':'bytes 2-4/7'})},
      });
      const response = await edge.fetch(incoming, {CENTER:{fetch(request) {
        assert.equal(request.url, origin + path);
        assert.equal(request.method, method);
        assert.deepEqual([...request.headers], range ? [['range','bytes=2-4']] : []);
        return result;
      }}});
      assert.equal(response, result);
      assert.equal(await response.text(), range ? 'apk' : '');
    }
  }
});

test('admin, mutations, query credentials, traversal and unknown paths never reach CENTER', async () => {
  const env = {CENTER:{fetch() { assert.fail('unexpected request to release store'); }}};
  const blocked = ['/', '/api/admin/login', '/api/admin/apps', '/api/admin/releases',
    '/api/apps/reader-android/releases', '/api/apps/reader-android/latest?token=demo',
    '/api/android/download/' + id + '?x=1', '/api/android/latest/',
    '/api/apps/reader-android/../../admin/apps', '/api/apps/%2e%2e/admin/login',
    '/api/apps/%2fadmin/latest', '/api/android/download/..%2fadmin',
    '/api/apps/Reader/latest', '/api/apps/reader-/latest', '/api/android/download/invalid',
    '/api/android/download/' + id + '/publish', '/api/android/latest?redirect=https://other.example'];
  const cases = blocked.flatMap(path => [['GET',path], ['HEAD',path]]);
  for (const method of ['POST','PUT','PATCH','DELETE','OPTIONS']) {
    for (const base of routes) cases.push([method,base + '/latest'], [method,base + '/download/' + id]);
  }
  for (const [method,path] of cases) {
    const response = await edge.fetch(new Request(origin + path, {method, headers:untrusted}), env);
    assert.equal(response.status, 404, method + ' ' + path);
    assert.equal(response.headers.get('Cache-Control'), 'no-store');
    assert.equal(response.body, null);
  }
});
