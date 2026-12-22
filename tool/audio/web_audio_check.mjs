// Listens to the release web build (SESSIONS S27): opens it in Chromium, taps and
// drags like a player, and records every Web Audio source that starts and the level
// that reaches the output. Needs build/web (flutter build web --release
// --no-web-resources-cdn). Usage: cd tool; node audio/web_audio_check.mjs (~40 s)

import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const here = path.dirname(fileURLToPath(import.meta.url));
const PORT = 8791;
const server = spawn(process.execPath, [path.join(here, '..', 'serve_web.mjs'), String(PORT)], { stdio: 'ignore' });
const url = `http://127.0.0.1:${PORT}/`;
for (let i = 0; i < 50; i++) { try { await fetch(url); break; } catch { await new Promise((r) => setTimeout(r, 100)); } }

// Every AudioContext gets a meter in front of its output; every started source is logged.
const probe = () => {
  const log = (window.__audio = { starts: [], errors: [], ctx: null });
  const Real = window.AudioContext;
  window.AudioContext = class extends Real {
    constructor(...a) { super(...a); log.ctx = this; log.contexts = (log.contexts ?? 0) + 1; this.__m = super.createAnalyser(); this.__m.fftSize = 32768; this.__m.connect(super.destination); }
    get destination() { return this.__m ?? super.destination; }
    decodeAudioData(...a) { return super.decodeAudioData(...a).catch((e) => { log.errors.push(String(e)); throw e; }); }
  };
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...a) { log.starts.push({ t: +this.context.currentTime.toFixed(3), s: +this.buffer.duration.toFixed(2), loop: this.loop, offset: a[1] ?? 0 }); return start.apply(this, a); };
  window.__level = () => { const m = log.ctx?.__m; if (!m) return null; const b = new Float32Array(m.fftSize); m.getFloatTimeDomainData(b); let p = 0, e = 0; for (const v of b) { p = Math.max(p, Math.abs(v)); e += v * v; } return { state: log.ctx.state, peakDb: +(20 * Math.log10(p + 1e-9)).toFixed(1), rmsDb: +(10 * Math.log10(e / b.length + 1e-12)).toFixed(1) }; };
};

const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const results = [];
const check = (name, ok, info) => { results.push(ok); console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}  ${JSON.stringify(info)}`); };
async function open(query) {
  const page = await browser.newPage({ viewport: { width: 360, height: 800 }, deviceScaleFactor: 1 });
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => { if (/Audio:|Audio unavailable/.test(m.text())) errors.push(m.text()); });
  await page.addInitScript(probe);
  await page.goto(url + query);
  await page.waitForTimeout(9000);
  const starts = async () => page.evaluate(() => window.__audio.starts.length);
  return { page, errors, starts, level: () => page.evaluate(() => window.__level()), log: () => page.evaluate(() => ({ starts: window.__audio.starts, errors: window.__audio.errors, contexts: window.__audio.contexts })) };
}
try {
  const [game, board] = await Promise.all([open(''), open('?scene=sound_board')]);
  // The game: drag the left tray piece onto the board.
  {
    const { page } = game;
    await page.mouse.move(70, 700); await page.mouse.down(); await page.waitForTimeout(150); await page.mouse.up();
    await page.waitForTimeout(2500);
    const music = await game.level();
    check('the game loop plays after the first touch', music.state === 'running' && music.rmsDb > -50, music);
    const n = await game.starts();
    await page.mouse.move(70, 700); await page.mouse.down(); await page.waitForTimeout(200);
    await page.mouse.move(190, 420, { steps: 12 }); await page.waitForTimeout(1200); await page.mouse.up();
    await page.waitForTimeout(900);
    const log = await game.log();
    const after = log.starts.slice(n);
    check('picking up and dropping a piece sounds (pickup 0.34 s, then place 0.33–0.39 s)', after.length >= 2 && after[0].s === 0.34 && after[1].s <= 0.39, after.map((x) => x.s));
    check('one audio context, nothing failed to load', log.contexts === 1 && !log.errors.length && !game.errors.length, { contexts: log.contexts, errors: [...log.errors, ...game.errors] });
    check('the loop is the 96 s game loop', log.starts.some((x) => x.loop && x.s === 96), log.starts.filter((x) => x.loop));
    if (process.argv.includes('--shot')) await page.screenshot({ path: path.join(here, '..', '..', 'build', 'audio', 'web_check_game.png') });
  }
  // The Sound Board: game music on, danger on.
  {
    const { page } = board;
    const quiet = await board.level();
    await page.mouse.click(300, 137); await page.waitForTimeout(2600); // Game music
    const open = await board.level();
    await page.mouse.click(300, 181); await page.waitForTimeout(2200); // Danger filter
    const log = await board.log();
    const loops = log.starts.filter((x) => x.loop);
    check('Sound Board: the game loop starts', quiet.rmsDb < -100 && open.rmsDb > -50, { quiet, open });
    check('Sound Board: the danger twin starts where the loop is', loops.length === 2 && loops[1].offset > 0.2 && Math.abs(loops[1].offset - (loops[1].t - loops[0].t)) < 0.01, loops);
    if (process.argv.includes('--shot')) await page.screenshot({ path: path.join(here, '..', '..', 'build', 'audio', 'web_check_board.png') });
  }
} finally { await browser.close(); server.kill(); }
process.exit(results.length >= 6 && results.every(Boolean) ? 0 : 1);
