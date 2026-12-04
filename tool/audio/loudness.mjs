// Loudness meter (ITU-R BS.1770-4 / EBU R128) and WAV/PCM helpers for the
// Chromatile audio tools (BUILD_PLAN §5, P5.4; SESSIONS S26).
//
// - K-weighting: the BS.1770 pre-filter (high shelf, +4 dB) and RLB high-pass,
//   designed for any sample rate with the libebur128 formulas.
// - Momentary loudness: 400 ms windows. Integrated loudness: 400 ms blocks with
//   75 % overlap, absolute gate −70 LUFS, relative gate −10 LU.
// - Every channel has weight 1 (mono and stereo), as in ffmpeg's ebur128 filter:
//   a full-scale 997 Hz sine in one channel reads −3.01 LUFS.
// - True peak: 4× oversampling with a windowed-sinc interpolator (BS.1770 Annex 2).
//
// CLI (from tool/):  node audio/loudness.mjs <file.wav|file.ogg> …
//   (.ogg is decoded with ffmpeg to 32-bit float first.)

import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const db = (x) => 20 * Math.log10(Math.max(x, 1e-12));

/** The two K-weighting biquads for sample rate `sr`: [[b0,b1,b2,a1,a2], …]. */
export function kWeightingCoefs(sr) {
  let f0 = 1681.974450955533, G = 3.999843853973347, Q = 0.7071752369554196;
  let K = Math.tan((Math.PI * f0) / sr);
  const Vh = 10 ** (G / 20), Vb = Vh ** 0.4996667741545416;
  let a0 = 1 + K / Q + K * K;
  const shelf = [(Vh + (Vb * K) / Q + K * K) / a0, (2 * (K * K - Vh)) / a0, (Vh - (Vb * K) / Q + K * K) / a0,
    (2 * (K * K - 1)) / a0, (1 - K / Q + K * K) / a0];
  f0 = 38.13547087602444; Q = 0.5003270373238773;
  K = Math.tan((Math.PI * f0) / sr);
  a0 = 1 + K / Q + K * K;
  const hp = [1, -2, 1, (2 * (K * K - 1)) / a0, (1 - K / Q + K * K) / a0];
  return [shelf, hp];
}

function biquad(x, c) {
  const y = new Float64Array(x.length);
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let i = 0; i < x.length; i++) {
    const v = x[i];
    const o = c[0] * v + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2;
    x2 = x1; x1 = v; y2 = y1; y1 = o;
    y[i] = o;
  }
  return y;
}

/** Squared K-weighted signal, summed over the channels (weights 1). */
function weightedPower(channels, sr) {
  const [shelf, hp] = kWeightingCoefs(sr);
  const n = channels[0].length;
  const p = new Float64Array(n);
  for (const ch of channels) {
    const k = biquad(biquad(ch, shelf), hp);
    for (let i = 0; i < n; i++) p[i] += k[i] * k[i];
  }
  return p;
}

const toLufs = (ms) => -0.691 + 10 * Math.log10(Math.max(ms, 1e-30));

function slidingMax(win, n, len, hop) {
  let best = 0;
  for (let s = 0; s < Math.max(n - len, 0) + hop; s += hop) best = Math.max(best, win(s, len));
  return best;
}

/** Momentary-max loudness only (cheap: no gating, no true peak), in LUFS. */
export function momentaryMax(channels, sr = 44100) {
  const n = channels[0].length;
  const p = weightedPower(channels, sr);
  const cum = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) cum[i + 1] = cum[i] + p[i];
  const m = Math.round(0.4 * sr);
  const win = (start, len) => (cum[Math.min(start + len, n)] - cum[Math.min(start, n)]) / len;
  return toLufs(slidingMax(win, n, m, Math.round(0.01 * sr)));
}

/**
 * Loudness of `channels` (array of Float64Array/Float32Array in [-1, 1]).
 * Returns { integrated, momentaryMax, shortTermMax, samplePeakDb, truePeakDb, duration }.
 * `momentaryMax` slides a 400 ms window in 10 ms steps over the sound followed
 * by silence, so a one-shot shorter than 400 ms still gets a reading.
 */
export function measure(channels, sr = 44100) {
  const n = channels[0].length;
  const p = weightedPower(channels, sr);
  // Prefix sums for any window mean.
  const cum = new Float64Array(n + 1);
  for (let i = 0; i < n; i++) cum[i + 1] = cum[i] + p[i];
  const win = (start, len) => (cum[Math.min(start + len, n)] - cum[Math.min(start, n)]) / len;

  const m = Math.round(0.4 * sr);
  const step = Math.round(0.1 * sr);
  // Integrated (gated) over 400 ms blocks, 75 % overlap.
  const blocks = [];
  for (let s = 0; s + m <= n; s += step) blocks.push(win(s, m));
  let integrated = -Infinity;
  const abs = blocks.filter((z) => toLufs(z) > -70);
  if (abs.length) {
    const rel = toLufs(abs.reduce((a, b) => a + b, 0) / abs.length) - 10;
    const gated = abs.filter((z) => toLufs(z) > rel);
    if (gated.length) integrated = toLufs(gated.reduce((a, b) => a + b, 0) / gated.length);
  }
  const mMax = slidingMax(win, n, m, Math.round(0.01 * sr));
  const st = Math.round(3 * sr);
  let sMax = 0;
  for (let s = 0; s < Math.max(n - st, 0) + step; s += step) sMax = Math.max(sMax, win(s, st));

  let peak = 0;
  for (const ch of channels) for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(ch[i]));
  return {
    duration: n / sr,
    integrated,
    momentaryMax: toLufs(mMax),
    shortTermMax: toLufs(sMax),
    samplePeakDb: db(peak),
    truePeakDb: db(truePeak(channels)),
  };
}

// 4× oversampling interpolator: 3 fractional phases (0.25, 0.5, 0.75), each a
// 48-tap windowed sinc (Blackman-Harris), as BS.1770 Annex 2 suggests 4×.
const TAPS = 48;
const PHASES = [0.25, 0.5, 0.75].map((frac) => {
  const h = new Float64Array(TAPS);
  for (let k = 0; k < TAPS; k++) {
    const t = k - TAPS / 2 + 1 - frac; // offset of input sample k from the output point
    const x = Math.PI * t;
    const sinc = t === 0 ? 1 : Math.sin(x) / x;
    const u = (k + 1 - frac) / TAPS; // window position in (0, 1)
    const w = 0.35875 - 0.48829 * Math.cos(2 * Math.PI * u) + 0.14128 * Math.cos(4 * Math.PI * u) - 0.01168 * Math.cos(6 * Math.PI * u);
    h[k] = sinc * w;
  }
  const s = h.reduce((a, b) => a + b, 0);
  return h.map((v) => v / s);
});

/** Maximum absolute value of the 4× oversampled signal (linear). */
export function truePeak(channels) {
  let peak = 0;
  for (const ch of channels) {
    const n = ch.length;
    for (let i = 0; i < n; i++) peak = Math.max(peak, Math.abs(ch[i]));
    for (const h of PHASES) {
      for (let i = 0; i < n; i++) {
        let acc = 0;
        const base = i - TAPS / 2 + 1;
        for (let k = 0; k < TAPS; k++) {
          const j = base + k;
          if (j >= 0 && j < n) acc += ch[j] * h[k];
        }
        if (acc > peak) peak = acc; else if (-acc > peak) peak = -acc;
      }
    }
  }
  return peak;
}

// ---------------------------------------------------------------- file I/O

/** Reads a 16-bit PCM WAV → { sr, channels: Float64Array[] }. */
export function readWav(file) {
  const b = fs.readFileSync(file);
  if (b.toString('ascii', 0, 4) !== 'RIFF' || b.toString('ascii', 8, 12) !== 'WAVE') throw new Error(`${file}: not a WAV`);
  let off = 12, fmt = null, data = null;
  while (off + 8 <= b.length) {
    const id = b.toString('ascii', off, off + 4), size = b.readUInt32LE(off + 4);
    if (id === 'fmt ') fmt = { ch: b.readUInt16LE(off + 10), sr: b.readUInt32LE(off + 12), bits: b.readUInt16LE(off + 22), format: b.readUInt16LE(off + 8) };
    if (id === 'data') data = { at: off + 8, size };
    off += 8 + size + (size & 1);
  }
  if (!fmt || !data) throw new Error(`${file}: no fmt/data`);
  const frames = data.size / (fmt.ch * (fmt.bits / 8));
  const channels = Array.from({ length: fmt.ch }, () => new Float64Array(frames));
  for (let i = 0; i < frames; i++) {
    for (let c = 0; c < fmt.ch; c++) {
      const at = data.at + (i * fmt.ch + c) * (fmt.bits / 8);
      channels[c][i] = fmt.bits === 16 ? b.readInt16LE(at) / 32768 : fmt.format === 3 ? b.readFloatLE(at) : NaN;
    }
  }
  return { sr: fmt.sr, channels };
}

/** Decodes any file ffmpeg reads (e.g. OGG Vorbis) → { sr, channels: Float32Array[] }. */
export function decode(file, { ch = 2, sr = 44100 } = {}) {
  const raw = execFileSync('ffmpeg', ['-v', 'error', '-i', file, '-f', 'f32le', '-acodec', 'pcm_f32le', '-ac', String(ch), '-ar', String(sr), '-'],
    { maxBuffer: 1 << 30 });
  const all = new Float32Array(raw.buffer, raw.byteOffset, raw.byteLength / 4);
  const frames = all.length / ch;
  const channels = Array.from({ length: ch }, () => new Float32Array(frames));
  for (let i = 0; i < frames; i++) for (let c = 0; c < ch; c++) channels[c][i] = all[i * ch + c];
  return { sr, channels };
}

/** Channel count and sample rate of a file, via ffprobe. */
export function probe(file) {
  const out = execFileSync('ffprobe', ['-v', 'error', '-select_streams', 'a:0', '-show_entries', 'stream=channels,sample_rate', '-of', 'json', file]);
  const s = JSON.parse(out).streams[0];
  return { ch: Number(s.channels), sr: Number(s.sample_rate) };
}

export function load(file) {
  if (file.toLowerCase().endsWith('.wav')) return readWav(file);
  return decode(file, probe(file));
}

const fmt = (v, d = 1) => (Number.isFinite(v) ? v.toFixed(d) : '—');

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  for (const f of process.argv.slice(2)) {
    const { sr, channels } = load(f);
    const m = measure(channels, sr);
    console.log(`${path.basename(f).padEnd(22)} ${fmt(m.duration, 2)} s  I ${fmt(m.integrated)} LUFS  Mmax ${fmt(m.momentaryMax)}  Smax ${fmt(m.shortTermMax)}  peak ${fmt(m.samplePeakDb)} dBFS  TP ${fmt(m.truePeakDb)} dBTP`);
  }
}
