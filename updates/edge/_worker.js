// Read-only public distribution. Do not pass cookies, tokens or a client host
// to the release store. The public response derives its URL from this origin.
const origin = 'https://xingzhi-releases-winjayzwj.pages.dev';
const route = /^\/api\/(?:android|apps\/[a-z][a-z0-9-]{0,38}[a-z0-9])\/(?:latest|download\/[a-f0-9-]{36})$/;

export default {
  fetch(request, env) {
    const {pathname, search} = new URL(request.url);
    if (!['GET', 'HEAD'].includes(request.method) || !route.test(pathname) || search) {
      return new Response(null, {status: 404, headers: {'Cache-Control':'no-store'}});
    }
    const headers = new Headers();
    const range = request.headers.get('Range');
    if (range) headers.set('Range', range);
    return env.CENTER.fetch(new Request(origin + pathname, {method:request.method, headers}));
  },
};
