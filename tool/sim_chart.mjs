// Histogram PNG for the rules simulation report (S06b step 3).
//   node tool/sim_chart.mjs <out.png> <label>=<summary.json> [...]
// Each summary is a tool/simulate.dart output with its `raw` per-game lists.
// Panels: placements per run, score per run, max chain depth, purity of
// cleared lines. Rendered as SVG and captured with Playwright Chromium.
import { readFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(resolve('tool/package.json'));
const { chromium } = require('playwright');

const [out, ...pairs] = process.argv.slice(2);
if (!out || pairs.length === 0) {
  console.error('usage: node tool/sim_chart.mjs out.png label=summary.json ...');
  process.exit(2);
}
const runs = pairs.map((p) => {
  const i = p.indexOf('=');
  return { label: p.slice(0, i), s: JSON.parse(readFileSync(p.slice(i + 1), 'utf8')) };
});

// Colorblind-safe series colors (Okabe–Ito).
const colors = ['#0072B2', '#E69F00', '#009E73', '#CC79A7'];
const W = 560, H = 300, M = { l: 56, r: 16, t: 34, b: 44 };

function hist(values, binWidth, maxBin) {
  const bins = new Array(maxBin + 1).fill(0);
  for (const v of values) bins[Math.min(Math.floor(v / binWidth), maxBin)]++;
  return bins.map((c) => c / values.length);
}

function panel(title, xLabel, series, tickLabel) {
  const n = series[0].bins.length;
  const ymax = Math.max(...series.flatMap((s) => s.bins)) * 1.1 || 1;
  const pw = W - M.l - M.r, ph = H - M.t - M.b;
  const bw = pw / n, gw = bw / series.length;
  let g = `<text x="${M.l}" y="20" font-size="15" font-weight="600">${title}</text>`;
  for (let k = 0; k <= 4; k++) {
    const y = M.t + ph - (ph * k) / 4;
    g += `<line x1="${M.l}" x2="${W - M.r}" y1="${y}" y2="${y}" stroke="#ddd"/>`;
    g += `<text x="${M.l - 6}" y="${y + 4}" font-size="11" text-anchor="end">${((ymax * k) / 4 * 100).toFixed(0)}%</text>`;
  }
  series.forEach((s, si) => {
    s.bins.forEach((v, i) => {
      const h = (v / ymax) * ph;
      g += `<rect x="${M.l + i * bw + si * gw + 0.5}" y="${M.t + ph - h}" width="${Math.max(gw - 1, 1)}" height="${h}" fill="${colors[si]}"/>`;
    });
  });
  const step = Math.ceil(n / 12);
  for (let i = 0; i < n; i += step) {
    g += `<text x="${M.l + i * bw + bw / 2}" y="${H - M.b + 16}" font-size="11" text-anchor="middle">${tickLabel(i, n)}</text>`;
  }
  g += `<text x="${M.l + pw / 2}" y="${H - 8}" font-size="12" text-anchor="middle">${xLabel}</text>`;
  return g;
}

const panels = [
  panel('Placements per run', 'placements (bins of 10; last bin 300+)',
    runs.map((r) => ({ bins: hist(r.s.raw.placements, 10, 30) })),
    (i, n) => (i === n - 1 ? '300+' : `${i * 10}`)),
  panel('Score per run', 'score (bins of 2,500; last bin 75k+)',
    runs.map((r) => ({ bins: hist(r.s.raw.score, 2500, 30) })),
    (i, n) => (i === n - 1 ? '75k+' : `${(i * 2.5).toFixed(0)}k`)),
  panel('Max Gem Burst chain depth per run', 'depth (0 = no burst; last bin 6+)',
    runs.map((r) => ({ bins: hist(r.s.raw.maxDepth, 1, 6) })),
    (i, n) => (i === n - 1 ? '6+' : `${i}`)),
  panel('Purity of cleared lines', 'purity p (8 = Prism line)',
    runs.map((r) => {
      const c = r.s.purityCounts;
      const total = c.reduce((a, b) => a + b, 0) || 1;
      return { bins: c.map((v) => v / total) };
    }),
    (i) => `${i}`),
];

const legend = runs.map((r, i) =>
  `<rect x="${16 + i * 270}" y="8" width="14" height="14" fill="${colors[i]}"/>` +
  `<text x="${36 + i * 270}" y="20" font-size="13">${r.label} (${r.s.games} games)</text>`).join('');

const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W * 2}" height="${H * 2 + 32}" font-family="Segoe UI, Arial, sans-serif" fill="#222">
<rect width="100%" height="100%" fill="#fff"/>${legend}
<g transform="translate(0,32)">${panels[0]}</g>
<g transform="translate(${W},32)">${panels[1]}</g>
<g transform="translate(0,${H + 32})">${panels[2]}</g>
<g transform="translate(${W},${H + 32})">${panels[3]}</g>
</svg>`;

mkdirSync(dirname(resolve(out)), { recursive: true });
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: W * 2, height: H * 2 + 32 } });
await page.setContent(`<html><body style="margin:0">${svg}</body></html>`);
await page.screenshot({ path: out });
await browser.close();
console.log(`Wrote ${out}`);
