import {build} from 'esbuild';
import {readFile, writeFile, mkdir} from 'node:fs/promises';
import {createServer} from 'node:http';
import {fileURLToPath} from 'node:url';
import path from 'node:path';

const root = path.dirname(fileURLToPath(import.meta.url));
const output = path.resolve(root, '../assets/glisse');
const bundle = await build({
  absWorkingDir: root, entryPoints: ['src/App.jsx'], outfile: 'ui.js',
  bundle: true, minify: true, write: false, loader: {'.webp':'dataurl', '.svg':'dataurl'}, format: 'iife', target: ['es2020'],
  define: {'process.env.NODE_ENV':'"production"'}, jsx:'automatic', legalComments:'inline'
});
const app = bundle.outputFiles.find(f => f.path.endsWith('.js')).text;
const styles = bundle.outputFiles.find(f => f.path.endsWith('.css')).text;
const domain = await readFile(path.join(root,'public/xingzhi-domain.js'),'utf8');
const font = await readFile(path.resolve(root,'../assets/fonts/XingzhiDisplay-Bold.ttf'),'base64');
const favicon = await readFile(path.join(root,'src/favicon.png'),'base64');
const notices = await Promise.all([
  ['Glisse','node_modules/glisse/LICENSE'], ['React','node_modules/react/LICENSE'],
  ['React DOM','node_modules/react-dom/LICENSE'], ['Scheduler','node_modules/scheduler/LICENSE'],
  ['Dialog polyfill','node_modules/dialog-polyfill/LICENSE'], ['Noto Serif SC','../assets/fonts/OFL.txt']
].map(async ([name,file]) => name + '\n' + await readFile(path.resolve(root,file),'utf8')));
const safe = s => s.replace(/<\/script/gi,'<\\/script');
const html = `<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover"><meta name="color-scheme" content="light dark"><meta name="theme-color" content="#f5f5f5"><link rel="icon" type="image/png" href="data:image/png;base64,${favicon}"><script>document.documentElement.dataset.theme=matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light"</script><title>行止 · 习惯记录</title><style>@font-face{font-family:XingzhiDisplay;src:url(data:font/ttf;base64,${font}) format("truetype");font-weight:700;font-display:swap}${styles}</style></head><body><script type="text/plain" id="third-party-notices">${safe(notices.join('\n\n'))}</script><div id="root"></div><script>${safe(domain)}</script><script>${safe(app)}</script></body></html>`;
await mkdir(output,{recursive:true});
await writeFile(path.join(output,'index.html'),html);
console.log(`Built assets/glisse/index.html (${Math.round(Buffer.byteLength(html)/1024)} KiB)`);
if(process.argv.includes('--serve')) {
  const port = Number(process.env.PORT || 4173);
  createServer((req,res)=>{
    if (req.url?.split('?')[0] !== '/' && req.url?.split('?')[0] !== '/index.html') {
      res.writeHead(404);res.end();return;
    }
    readFile(path.join(output,'index.html')).then(file=>{
      res.writeHead(200,{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'});
      res.end(file);
    }).catch(()=>{res.writeHead(500);res.end();});
  }).listen(port,'127.0.0.1',()=>console.log(`http://127.0.0.1:${port}/`));
}
