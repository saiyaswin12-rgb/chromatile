// Web frame-cost benchmark (S08 step 7, BUILD_PLAN §4.9, §0.7 rule 5).
//
//   flutter build web --profile --no-web-resources-cdn
//   cd tool; node screenshots/bench_web.mjs [--scene sky_bench] [--t ms] [--port 8766]
//
// Serves build/web, opens the live benchmark scene in a VISIBLE Chromium
// window with GPU rasterization (the headless capture browser renders on the
// CPU with SwiftShader, which says nothing about real frame cost), at
// 360×800 dp and DPR 3 (a 1080×2400 phone), and prints the scene's
// `<SCENE>_BENCH` console line (it appears after a 2 s warm-up + 10 s).
import { createServer } from 'node:http';
import { readFileSync, existsSync, statSync } from 'node:fs';
import { join, extname, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const here = dirname(fileURLToPath(import.meta.url));
const webDir = resolve(here, '..', '..', 'build', 'web');
const args = process.argv.slice(2);
const opt = (n, d) => { const i = args.indexOf(`--${n}`); return i >= 0 ? args[i + 1] : d; };
const scene = opt('scene', 'sky_bench');
const port = Number(opt('port', '8766'));

if (!existsSync(join(webDir, 'index.html'))) {
  console.error('No build/web: run flutter build web --profile --no-web-resources-cdn');
  process.exit(2);
}
const mime = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.ttf': 'font/ttf', '.png': 'image/png', '.css': 'text/css' };
const server = createServer((req, res) => {
  let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (p.endsWith('/')) p += 'index.html';
  const f = join(webDir, p);
  if (!f.startsWith(webDir) || !existsSync(f) || statSync(f).isDirectory()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': mime[extname(f)] ?? 'application/octet-stream' });
  res.end(readFileSync(f));
});
await new Promise((ok) => server.listen(port, '127.0.0.1', ok));

const browser = await chromium.launch({
  headless: false,
  args: ['--ignore-gpu-blocklist', '--enable-gpu-rasterization'],
});
const ctx = await browser.newContext({ viewport: { width: 360, height: 800 }, deviceScaleFactor: 3 });
const page = await ctx.newPage();
// The scene prints one `<PHASE>_BENCH …` line per phase; sky_bench ends with
// BASE_BENCH (its plain-gradient baseline).
const last = opt('last', 'BASE_BENCH');
const lines = [];
const line = new Promise((ok) => page.on('console', (m) => {
  const t = m.text();
  if (/^[A-Z]+_BENCH /.test(t)) lines.push(t);
  if (t.startsWith(last)) ok(lines.join('\n'));
}));
const gpu = await page.evaluate(() => {
  const gl = document.createElement('canvas').getContext('webgl');
  const ext = gl && gl.getExtension('WEBGL_debug_renderer_info');
  return ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'unknown';
});
console.log(`GPU: ${gpu}`);
await page.goto(`http://127.0.0.1:${port}/?scene=${scene}&t=${opt('t', '0')}`);
const result = await Promise.race([
  line,
  new Promise((_, no) => setTimeout(() => no(new Error(`no ${last} line within 90 s`)), 90_000)),
]);
console.log(result);
await browser.close();
server.close();
