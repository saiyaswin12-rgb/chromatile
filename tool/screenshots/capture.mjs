// Scene capture pipeline (BUILD_PLAN §9.2, S07).
//
//   cd tool; npm run capture -- [--phase P2] [--scenes a,b_t120] [--build] [--port 8765]
//        [--strips scene:startMs:stepMs:count,…]   motion strips (§9.4)
//
// 1. Uses the web release build in build/web (or runs
//    `flutter build web --release --no-web-resources-cdn` with --build or
//    when there is none; the CDN flag bundles CanvasKit locally).
// 2. Serves it on a local port and, for each scene, opens
//    `/?scene=<id>&t=<ms>` (a name ending in `_t<ms>` sets t), waits for
//    `window.chromatileSceneReady`, and captures:
//      docs/screenshots/<phase>/<scene>.png        1080×2400 (360×800 @ DPR 3)
//      docs/screenshots/<phase>/<scene>_small.png  360×800 (DPR 1)
//      docs/screenshots/<phase>/<scene>_deut.png   deuteranopia simulation
// 3. Writes docs/screenshots/<phase>/contact_<phase>.png, a thumbnail grid of
//    every <scene>.png in that folder (the store-grid check, §9.3).
// Scene lists per phase live in tool/screenshots/scenes.json.
import { createServer } from 'node:http';
import { readFileSync, existsSync, mkdirSync, readdirSync, statSync } from 'node:fs';
import { join, extname, resolve, dirname } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..', '..');
const webDir = join(root, 'build', 'web');

// ── Arguments ───────────────────────────────────────────────────────────
const args = process.argv.slice(2);
const opt = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? args[i + 1] : fallback;
};
const phase = opt('phase', 'P2');
const port = Number(opt('port', '8765'));
const lists = JSON.parse(readFileSync(join(here, 'scenes.json'), 'utf8'));
const scenes = (opt('scenes', '') || (lists[phase] ?? []).join(','))
  .split(',').map((s) => s.trim()).filter(Boolean);
if (scenes.length === 0) {
  console.error(`No scenes for ${phase}; pass --scenes or add them to scenes.json`);
  process.exit(2);
}
const outDir = join(root, 'docs', 'screenshots', phase);
mkdirSync(outDir, { recursive: true });

// ── Build ───────────────────────────────────────────────────────────────
if (args.includes('--build') || !existsSync(join(webDir, 'index.html'))) {
  console.log('Building web release…');
  // One fixed command string: `flutter` is a .bat on Windows, which needs a
  // shell, and Node deprecates passing an argument array with shell: true.
  const r = spawnSync('flutter build web --release --no-web-resources-cdn', {
    cwd: root, stdio: 'inherit', shell: true,
  });
  if (r.status !== 0) process.exit(r.status ?? 1);
}

// ── Static server ───────────────────────────────────────────────────────
const mime = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.wasm': 'application/wasm', '.json': 'application/json', '.css': 'text/css',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml',
  '.ttf': 'font/ttf', '.otf': 'font/otf', '.woff2': 'font/woff2',
  '.ico': 'image/x-icon', '.frag': 'application/octet-stream',
};
const server = createServer((req, res) => {
  let path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (path.endsWith('/')) path += 'index.html';
  const file = join(webDir, path);
  if (!file.startsWith(webDir) || !existsSync(file) || statSync(file).isDirectory()) {
    res.writeHead(404); res.end('not found'); return;
  }
  res.writeHead(200, { 'Content-Type': mime[extname(file)] ?? 'application/octet-stream' });
  res.end(readFileSync(file));
});
await new Promise((ok) => server.listen(port, '127.0.0.1', ok));
const base = `http://127.0.0.1:${port}/`;

// ── Capture ─────────────────────────────────────────────────────────────
const browser = await chromium.launch({
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});

async function shoot(scene, dpr, file) {
  const m = /^(.*)_t(\d+)$/.exec(scene);
  const id = m ? m[1] : scene;
  const t = m ? m[2] : '0';
  const ctx = await browser.newContext({ viewport: { width: 360, height: 800 }, deviceScaleFactor: dpr });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  // Echo the app's own timing logs (e.g. "SkinAtlas baked …") once, from
  // the full-size capture.
  if (dpr === 3) {
    page.on('console', (m) => {
      if (/^(SkinAtlas|[A-Z]+_BENCH)/.test(m.text())) console.log(`  [${scene}] ${m.text()}`);
    });
  }
  await page.goto(`${base}?scene=${encodeURIComponent(id)}&t=${t}`);
  const handle = await page.waitForFunction(() => window.chromatileSceneReady, null, { timeout: 90_000 });
  const status = await handle.jsonValue();
  if (!String(status).startsWith('ok:')) throw new Error(`${scene}: ${status}`);
  await page.waitForTimeout(400); // let the last frame reach the canvas
  await page.screenshot({ path: file });
  await ctx.close();
  if (errors.length) console.warn(`  page errors in ${scene}:`, errors.join(' | '));
}

// Deuteranopia simulation (Machado, Oliveira & Fernandes 2009, severity 1.0),
// applied in linear RGB on a canvas.
async function deuteranopia(src, dst) {
  const ctx = await browser.newContext();
  const page = await ctx.newPage();
  const data = readFileSync(src).toString('base64');
  const out = await page.evaluate(async (b64) => {
    const img = new Image();
    img.src = `data:image/png;base64,${b64}`;
    await img.decode();
    const c = document.createElement('canvas');
    c.width = img.width; c.height = img.height;
    const g = c.getContext('2d');
    g.drawImage(img, 0, 0);
    const d = g.getImageData(0, 0, c.width, c.height);
    const M = [0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413, -0.011820, 0.042940, 0.968881];
    const lin = new Float32Array(256);
    for (let i = 0; i < 256; i++) { const v = i / 255; lin[i] = v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }
    const enc = (v) => { v = Math.min(1, Math.max(0, v)); return Math.round(255 * (v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055)); };
    const p = d.data;
    for (let i = 0; i < p.length; i += 4) {
      const r = lin[p[i]], gg = lin[p[i + 1]], b = lin[p[i + 2]];
      p[i] = enc(M[0] * r + M[1] * gg + M[2] * b);
      p[i + 1] = enc(M[3] * r + M[4] * gg + M[5] * b);
      p[i + 2] = enc(M[6] * r + M[7] * gg + M[8] * b);
    }
    g.putImageData(d, 0, 0);
    return c.toDataURL('image/png').split(',')[1];
  }, data);
  const { writeFileSync } = await import('node:fs');
  writeFileSync(dst, Buffer.from(out, 'base64'));
  await ctx.close();
}

// Thumbnail grid of every <scene>.png in the phase folder.
async function contactSheet() {
  const files = readdirSync(outDir)
    .filter((f) => f.endsWith('.png') && !/_small\.png$|_deut\.png$|^contact_|^competitor_grid/.test(f))
    .sort();
  const thumbs = files.map((f) => ({ name: f.replace(/\.png$/, ''), b64: readFileSync(join(outDir, f)).toString('base64') }));
  const cols = Math.min(6, thumbs.length);
  const w = 180, h = 400, pad = 16, label = 22;
  const width = cols * (w + pad) + pad;
  const height = Math.ceil(thumbs.length / cols) * (h + label + pad) + pad;
  const ctx = await browser.newContext({ viewport: { width, height } });
  const page = await ctx.newPage();
  const cells = thumbs.map((t) => `<figure><img src="data:image/png;base64,${t.b64}"><figcaption>${t.name}</figcaption></figure>`).join('');
  await page.setContent(`<html><body style="margin:0;background:#1d1d24;font:12px Segoe UI,Arial;color:#ddd">
    <div style="display:grid;grid-template-columns:repeat(${cols},${w}px);gap:${pad}px;padding:${pad}px">${cells}</div>
    <style>figure{margin:0}img{width:${w}px;height:${h}px;display:block;border-radius:10px}figcaption{height:${label}px;line-height:${label}px;text-align:center}</style>
  </body></html>`);
  await page.screenshot({ path: join(outDir, `contact_${phase}.png`), fullPage: true });
  await ctx.close();
  return files.length;
}

// Motion strip (§9.4): `count` frames of `scene` at t = start, start+step, …
// captured at 360×800 (DPR 1), laid out 6 per row at half size, saved to
// docs/screenshots/<phase>/strips/<scene>_strip.png.
async function strip(spec) {
  const [scene, start, step, count] = spec.split(':');
  const n = Number(count);
  const frames = [];
  for (let i = 0; i < n; i++) {
    const t = Number(start) + i * Number(step);
    const ctx = await browser.newContext({ viewport: { width: 360, height: 800 }, deviceScaleFactor: 1 });
    const page = await ctx.newPage();
    await page.goto(`${base}?scene=${encodeURIComponent(scene)}&t=${t}`);
    const h = await page.waitForFunction(() => window.chromatileSceneReady, null, { timeout: 90_000 });
    if (!String(await h.jsonValue()).startsWith('ok:')) throw new Error(`${scene} strip frame ${i}`);
    await page.waitForTimeout(250);
    frames.push({ t, b64: (await page.screenshot()).toString('base64') });
    await ctx.close();
  }
  const cols = 6, w = 180, hgt = 400, label = 18;
  const ctx = await browser.newContext({ viewport: { width: cols * w, height: Math.ceil(n / cols) * (hgt + label) } });
  const page = await ctx.newPage();
  await page.setContent(`<html><body style="margin:0;background:#1d1d24;font:11px Segoe UI,Arial;color:#ddd">
    <div style="display:grid;grid-template-columns:repeat(${cols},${w}px)">${frames.map((f) =>
      `<figure style="margin:0"><img style="width:${w}px;height:${hgt}px;display:block" src="data:image/png;base64,${f.b64}">
       <figcaption style="height:${label}px;text-align:center">t = ${f.t} ms</figcaption></figure>`).join('')}</div></body></html>`);
  const dir = join(outDir, 'strips');
  mkdirSync(dir, { recursive: true });
  await page.screenshot({ path: join(dir, `${scene}_strip.png`), fullPage: true });
  await ctx.close();
}

let failed = 0;
for (const scene of scenes) {
  try {
    const big = join(outDir, `${scene}.png`);
    await shoot(scene, 3, big);
    await shoot(scene, 1, join(outDir, `${scene}_small.png`));
    await deuteranopia(big, join(outDir, `${scene}_deut.png`));
    console.log(`✓ ${scene}`);
  } catch (e) {
    failed++;
    console.error(`✗ ${scene}: ${e.message}`);
  }
}
for (const spec of (opt('strips', '') || '').split(',').filter(Boolean)) {
  try {
    await strip(spec);
    console.log(`✓ strip ${spec}`);
  } catch (e) {
    failed++;
    console.error(`✗ strip ${spec}: ${e.message}`);
  }
}
const n = await contactSheet();
console.log(`Contact sheet: contact_${phase}.png (${n} scenes) in ${outDir}`);
await browser.close();
server.close();
process.exit(failed ? 1 : 0);
