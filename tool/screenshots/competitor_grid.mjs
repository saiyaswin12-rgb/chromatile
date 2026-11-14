// Competitor grid (BUILD_PLAN S13 step 2): 19 ORIGINAL mock thumbnails of an
// 8×8 block puzzle in the three common store styles — 6 wood-tone, 6 bright
// flat candy, 7 dark neon glow (made as good-looking as possible: they are
// the real test) — drawn procedurally on a canvas (never real competitor
// art), with one Chromatile capture placed among them at store-grid size.
//
//   cd tool; node screenshots/competitor_grid.mjs [--ours <png>] [--out <png>] [--slot 12]
import { readFileSync, mkdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..', '..');
const args = process.argv.slice(2);
const opt = (n, d) => { const i = args.indexOf(`--${n}`); return i >= 0 ? args[i + 1] : d; };
const ours = resolve(root, opt('ours', 'docs/screenshots/P2/board_midgame_small.png'));
const out = resolve(root, opt('out', 'docs/screenshots/P2/competitor_grid.png'));
const slot = Number(opt('slot', '12'));
const oursB64 = readFileSync(ours).toString('base64');

const W = 180, H = 400, COLS = 5, GAP = 14;
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: COLS * (W + GAP) + GAP, height: 4 * (H + GAP) + GAP } });

const pngs = await page.evaluate(({ W, H }) => {
  // Seeded PRNG so the grid is the same every run.
  let s = 1234567;
  const rnd = () => { s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648; };
  const pick = (a) => a[Math.floor(rnd() * a.length)];

  function rr(g, x, y, w, h, r) {
    g.beginPath();
    g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r);
    g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath();
  }
  function fillPattern() {
    const grid = [];
    for (let r = 0; r < 8; r++) { grid.push([]); for (let c = 0; c < 8; c++) grid[r].push(rnd() < 0.42 ? Math.floor(rnd() * 5) : -1); }
    return grid;
  }
  function hud(g, text, bar) {
    g.fillStyle = bar; rr(g, 60, 34, 60, 16, 6); g.fill();
    g.fillStyle = text; g.font = 'bold 20px Arial'; g.textAlign = 'center'; g.fillText(String(1000 + Math.floor(rnd() * 9000)), 90, 82);
  }
  function tray(g, palette, cellFn) {
    for (let k = 0; k < 3; k++) {
      const cx = 32 + k * 58, cy = 330;
      const shape = pick([[[0,0],[1,0],[0,1]], [[0,0],[1,0],[2,0]], [[0,0],[1,0],[0,1],[1,1]], [[0,0],[0,1],[0,2],[1,2]]]);
      const col = Math.floor(rnd() * 5);
      for (const [dx, dy] of shape) cellFn(g, cx + dx * 13, cy + dy * 13, 12, palette[col], col);
    }
  }
  function board(g, x, y, size, grid, palette, cellFn, wellFn) {
    const pad = 6, gap = 2, cell = (size - 2 * pad - 7 * gap) / 8;
    for (let r = 0; r < 8; r++) for (let c = 0; c < 8; c++) {
      const cx = x + pad + c * (cell + gap), cy = y + pad + r * (cell + gap);
      wellFn && wellFn(g, cx, cy, cell);
      if (grid[r][c] >= 0) cellFn(g, cx, cy, cell, palette[grid[r][c]], grid[r][c]);
    }
  }

  const styles = [];
  // ── Wood-tone ───────────────────────────────────────────────────────────
  const woodPalettes = [
    ['#c0563b', '#d9a441', '#6f9a4a', '#4a7aa0', '#8a5aa0'],
    ['#b8643e', '#e0b25a', '#7aa05a', '#5a86a8', '#a0607a'],
  ];
  for (let i = 0; i < 6; i++) styles.push((g) => {
    const bg = g.createLinearGradient(0, 0, 0, H); bg.addColorStop(0, pick(['#e8d3b0', '#dcc39a', '#f0dfc2'])); bg.addColorStop(1, '#c9a77a');
    g.fillStyle = bg; g.fillRect(0, 0, W, H);
    hud(g, '#5a3b22', '#a77b4f');
    g.fillStyle = '#8a5d36'; rr(g, 12, 110, 156, 156, 8); g.fill();
    board(g, 12, 110, 156, fillPattern(), pick(woodPalettes), (g, x, y, s, col) => {
      g.fillStyle = col; rr(g, x, y, s, s, 2); g.fill();
      g.fillStyle = 'rgba(255,255,255,0.18)'; g.fillRect(x + 1, y + 1, s - 2, 3);
    }, (g, x, y, s) => { g.fillStyle = '#76502e'; rr(g, x, y, s, s, 2); g.fill(); });
    tray(g, pick(woodPalettes), (g, x, y, s, col) => { g.fillStyle = col; rr(g, x, y, s, s, 2); g.fill(); });
  });
  // ── Bright flat candy ───────────────────────────────────────────────────
  const candy = ['#ff4f8b', '#ffcc33', '#33d17a', '#3fa9ff', '#a66cff'];
  for (let i = 0; i < 6; i++) styles.push((g) => {
    const bg = g.createLinearGradient(0, 0, 0, H);
    const top = pick(['#5ec8ff', '#7ad7ff', '#ffffff', '#b8f0ff']);
    bg.addColorStop(0, top); bg.addColorStop(1, top === '#ffffff' ? '#e9f6ff' : '#2f8cff');
    g.fillStyle = bg; g.fillRect(0, 0, W, H);
    hud(g, top === '#ffffff' ? '#2f5bd6' : '#ffffff', 'rgba(255,255,255,0.6)');
    g.fillStyle = 'rgba(30,70,170,0.35)'; rr(g, 12, 110, 156, 156, 12); g.fill();
    board(g, 12, 110, 156, fillPattern(), candy, (g, x, y, s, col) => {
      g.fillStyle = col; rr(g, x, y, s, s, 4); g.fill();
      g.fillStyle = 'rgba(255,255,255,0.55)'; rr(g, x + 2, y + 2, s - 4, s * 0.35, 3); g.fill();
    }, (g, x, y, s) => { g.fillStyle = 'rgba(255,255,255,0.25)'; rr(g, x, y, s, s, 4); g.fill(); });
    tray(g, candy, (g, x, y, s, col) => { g.fillStyle = col; rr(g, x, y, s, s, 3); g.fill(); });
  });
  // ── Dark neon glow (the real test: as good-looking as possible) ────────
  const neonPalettes = [
    ['#ff5a7a', '#ffc04d', '#38f2a8', '#3fc1ff', '#b778ff'],
    ['#ff4fd8', '#ffe066', '#4dffb8', '#4da6ff', '#9b6bff'],
    ['#ff6b6b', '#ffb347', '#5cff9d', '#47d1ff', '#c38bff'],
  ];
  for (let i = 0; i < 7; i++) styles.push((g) => {
    const top = pick(['#2a1450', '#1b1240', '#14183f', '#251046']);
    const bg = g.createLinearGradient(0, 0, 0, H); bg.addColorStop(0, top); bg.addColorStop(1, '#07050f');
    g.fillStyle = bg; g.fillRect(0, 0, W, H);
    // Nebula blobs and particles.
    for (let k = 0; k < 3; k++) {
      const gx = rnd() * W, gy = rnd() * H, gr = 60 + rnd() * 80;
      const nb = g.createRadialGradient(gx, gy, 0, gx, gy, gr);
      nb.addColorStop(0, pick(['rgba(140,60,255,0.28)', 'rgba(60,120,255,0.22)', 'rgba(255,60,200,0.18)']));
      nb.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = nb; g.fillRect(0, 0, W, H);
    }
    for (let k = 0; k < 40; k++) { g.fillStyle = `rgba(255,255,255,${0.1 + rnd() * 0.5})`; g.beginPath(); g.arc(rnd() * W, rnd() * H, rnd() * 1.4, 0, 6.3); g.fill(); }
    hud(g, '#f2e9ff', 'rgba(180,140,255,0.35)');
    g.save(); g.shadowColor = 'rgba(150,90,255,0.7)'; g.shadowBlur = 18;
    g.fillStyle = 'rgba(20,12,45,0.92)'; rr(g, 12, 110, 156, 156, 14); g.fill(); g.restore();
    g.strokeStyle = 'rgba(190,150,255,0.55)'; g.lineWidth = 1.2; rr(g, 12, 110, 156, 156, 14); g.stroke();
    const pal = pick(neonPalettes);
    const neonCell = (g, x, y, s, col) => {
      g.save(); g.shadowColor = col; g.shadowBlur = 9;
      const gr = g.createLinearGradient(x, y, x, y + s); gr.addColorStop(0, '#ffffff'); gr.addColorStop(0.18, col); gr.addColorStop(1, col);
      g.fillStyle = gr; g.globalAlpha = 0.95; rr(g, x, y, s, s, 4); g.fill(); g.restore();
      g.fillStyle = 'rgba(255,255,255,0.45)'; rr(g, x + 2, y + 1.5, s - 4, s * 0.28, 3); g.fill();
    };
    board(g, 12, 110, 156, fillPattern(), pal, neonCell, (g, x, y, s) => { g.fillStyle = 'rgba(120,90,220,0.12)'; rr(g, x, y, s, s, 4); g.fill(); });
    tray(g, pal, neonCell);
  });

  const out = [];
  for (const draw of styles) {
    const c = document.createElement('canvas'); c.width = W; c.height = H;
    draw(c.getContext('2d'));
    out.push(c.toDataURL('image/png').split(',')[1]);
  }
  return out;
}, { W, H });

// Shuffle the mocks deterministically, then put ours in its slot.
const order = pngs.map((p, i) => ({ p, k: (i * 7919) % 101 })).sort((a, b) => a.k - b.k).map((x) => x.p);
order.splice(slot, 0, oursB64);
await page.setContent(`<html><body style="margin:0;background:#202024">
  <div style="display:grid;grid-template-columns:repeat(${COLS},${W}px);gap:${GAP}px;padding:${GAP}px">
  ${order.map((b) => `<img style="width:${W}px;height:${H}px;border-radius:14px;display:block" src="data:image/png;base64,${b}">`).join('')}
  </div></body></html>`);
mkdirSync(dirname(out), { recursive: true });
await page.screenshot({ path: out, fullPage: true });
await browser.close();
console.log(`Wrote ${out} (Chromatile at slot ${slot}, row ${Math.floor(slot / COLS) + 1}, column ${(slot % COLS) + 1})`);
