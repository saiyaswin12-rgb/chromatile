// Reference-set drift check (S24 step 4; BUILD_PLAN §9, S13 look lock).
//
//   cd tool; node screenshots/compare.mjs --ref ../docs/screenshots/reference --cur ../docs/screenshots/P4_ref [--out ../docs/screenshots/P4/drift]
//
// For every <scene>.png present in both folders: the mean absolute
// difference per channel (0–255), the share of pixels whose largest channel
// difference exceeds 24 levels, and a triptych (reference | current |
// difference ×4) at 1/3 size in --out. Prints a markdown table.
import { readFileSync, readdirSync, existsSync, mkdirSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { chromium } from 'playwright';

const args = process.argv.slice(2);
const opt = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? args[i + 1] : fallback;
};
const refDir = resolve(opt('ref', '../docs/screenshots/reference'));
const curDir = resolve(opt('cur', '../docs/screenshots/P4_ref'));
const outDir = resolve(opt('out', join(curDir, 'drift')));
mkdirSync(outDir, { recursive: true });

const names = readdirSync(refDir)
  .filter((f) => f.endsWith('.png') && !f.startsWith('contact_') && existsSync(join(curDir, f)));

const browser = await chromium.launch();
const page = await browser.newPage();
console.log('| Scene | Mean abs diff (0–255) | Pixels > 24 levels | Triptych |');
console.log('|---|---|---|---|');
for (const f of names) {
  const a = readFileSync(join(refDir, f)).toString('base64');
  const b = readFileSync(join(curDir, f)).toString('base64');
  const r = await page.evaluate(async ([a, b]) => {
    const load = async (s) => { const i = new Image(); i.src = `data:image/png;base64,${s}`; await i.decode(); return i; };
    const [ia, ib] = await Promise.all([load(a), load(b)]);
    if (ia.width !== ib.width || ia.height !== ib.height) return { error: `size ${ia.width}×${ia.height} vs ${ib.width}×${ib.height}` };
    const w = ia.width, h = ia.height;
    const px = (img) => { const c = new OffscreenCanvas(w, h); const g = c.getContext('2d'); g.drawImage(img, 0, 0); return g.getImageData(0, 0, w, h).data; };
    const pa = px(ia), pb = px(ib);
    const diff = new ImageData(w, h);
    let sum = 0, over = 0;
    for (let i = 0; i < pa.length; i += 4) {
      const dr = Math.abs(pa[i] - pb[i]), dg = Math.abs(pa[i + 1] - pb[i + 1]), db = Math.abs(pa[i + 2] - pb[i + 2]);
      sum += dr + dg + db;
      const m = Math.max(dr, dg, db);
      if (m > 24) over++;
      diff.data[i] = Math.min(255, dr * 4); diff.data[i + 1] = Math.min(255, dg * 4); diff.data[i + 2] = Math.min(255, db * 4); diff.data[i + 3] = 255;
    }
    const s = 3, tw = Math.round(w / s), th = Math.round(h / s);
    const out = new OffscreenCanvas(tw * 3 + 8, th);
    const g = out.getContext('2d');
    g.fillStyle = '#1d1d24'; g.fillRect(0, 0, out.width, out.height);
    g.drawImage(ia, 0, 0, tw, th);
    g.drawImage(ib, tw + 4, 0, tw, th);
    const dc = new OffscreenCanvas(w, h); dc.getContext('2d').putImageData(diff, 0, 0);
    g.drawImage(dc, 2 * tw + 8, 0, tw, th);
    const blob = await out.convertToBlob({ type: 'image/png' });
    const buf = new Uint8Array(await blob.arrayBuffer());
    let bin = ''; for (let i = 0; i < buf.length; i += 0x8000) bin += String.fromCharCode(...buf.subarray(i, i + 0x8000));
    return { mean: sum / (w * h * 3), over: over / (w * h), png: btoa(bin) };
  }, [a, b]);
  if (r.error) { console.log(`| ${f} | ${r.error} | | |`); continue; }
  const out = join(outDir, f.replace('.png', '_drift.png'));
  writeFileSync(out, Buffer.from(r.png, 'base64'));
  console.log(`| ${f.replace('.png', '')} | ${r.mean.toFixed(2)} | ${(100 * r.over).toFixed(2)}% | ${f.replace('.png', '_drift.png')} |`);
}
await browser.close();
