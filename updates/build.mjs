import {build} from 'esbuild';
import {readFile, readdir} from 'node:fs/promises';
import {extname} from 'node:path';

// Bundle only the admin UI. Never expose the working directory or APKs.
const mime = {'.css':'text/css', '.js':'text/javascript', '.html':'text/html', '.png':'image/png', '.webp':'image/webp'};
const files = {};
for (const file of await readdir('public')) {
  const type = mime[extname(file)];
  if (!type) continue;
  const bytes = await readFile('public/' + file);
  const binary = type.startsWith('image/');
  files[file === 'index.html' ? '/' : '/' + file] = [
    binary ? type : type + '; charset=utf-8', bytes.toString(binary ? 'base64' : 'utf8')
  ];
}
await build({
  entryPoints: ['src/worker.mjs'],
  bundle: true, minify: true, format: 'esm', platform: 'neutral',
  external: ['cloudflare:*','node:*'], target: 'es2022', charset: 'utf8',
  define: { ADMIN_ASSETS: JSON.stringify(files) },
  outfile: 'dist/worker.mjs'
});
