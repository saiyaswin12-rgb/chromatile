// Chromatile procedural audio synth (BUILD_PLAN §5, P5.1; SESSIONS S25).
//
// Every SFX is described by a JSON recipe in tool/audio/recipes/ and rendered
// here, deterministically (seeded noise, no clock, no Math.random), to
// assets/audio/sfx/<name>.wav: 44.1 kHz, 16-bit, mono (§0.6).
//
// Usage (from tool/):
//   node audio/synth.mjs                 render every recipe, write the report
//   node audio/synth.mjs --only fuse,place
//   node audio/synth.mjs --check         render in memory, compare with the files on disk
//   node audio/synth.mjs --spectro       also write spectrograms to build/audio/ (ffmpeg)
//
// Building blocks: sine/triangle/saw/square oscillators (polyBLEP), an FM pair,
// additive partial banks (glass, crystal, bell, marimba, celesta, tick), ADSR and
// percussive envelopes, white/pink noise, RBJ biquad filters with sweeps, a
// convolution reverb with a generated, darkening noise tail, and a WAV writer.

import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const SR = 44100;
const TAU = Math.PI * 2;
const LN1000 = Math.log(1000); // −60 dB

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..', '..');
const RECIPES = path.join(here, 'recipes');
const OUT = path.join(root, 'assets', 'audio', 'sfx');
const REPORT = path.join(root, 'docs', 'reports', 'P5_sfx_list.md');
const PREVIEW = path.join(root, 'docs', 'reports', 'P5_sfx_preview.html');

// ---------------------------------------------------------------- utilities

/** mulberry32: small, fast, deterministic. */
export function rng(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const NOTE = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
/** "C5", "F#4", "Bb3" or a number (Hz) → Hz (A4 = 440). */
export function hz(v) {
  if (typeof v === 'number') return v;
  const m = /^([A-G])([#b]?)(-?\d)$/.exec(v);
  if (!m) throw new Error(`bad note ${v}`);
  const semi = NOTE[m[1]] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0);
  const midi = (Number(m[3]) + 1) * 12 + semi;
  return 440 * 2 ** ((midi - 69) / 12);
}

const PENTA = [0, 2, 4, 7, 9];
/** C major pentatonic notes (Hz) between lo and hi inclusive. */
function pentatonic(lo, hi) {
  const out = [];
  for (let midi = 24; midi < 120; midi++) {
    if (!PENTA.includes(midi % 12)) continue;
    const f = 440 * 2 ** ((midi - 69) / 12);
    if (f >= lo * 0.999 && f <= hi * 1.001) out.push(f);
  }
  return out;
}

const db = (x) => 20 * Math.log10(Math.max(x, 1e-12));

// ---------------------------------------------------------------- envelopes

/**
 * Envelope spec (all seconds):
 *  percussive: { a, h?, t60 }        attack, hold, then exponential decay to −60 dB in t60
 *  adsr:       { a, d, s, dur, r }   decay time and release are −60 dB times too
 */
function envLength(e) {
  if (e.s !== undefined) return (e.dur ?? 0.5) + (e.r ?? 0.3);
  return (e.a ?? 0.002) + (e.h ?? 0) + (e.t60 ?? 0.5);
}

function envAt(e, t) {
  if (t < 0) return 0;
  const a = e.a ?? 0.002;
  const atk = t < a ? 0.5 - 0.5 * Math.cos((Math.PI * t) / a) : 1;
  if (e.s !== undefined) {
    const d = e.d ?? 0.2, s = e.s, dur = e.dur ?? 0.5, r = e.r ?? 0.3;
    const sustainAt = (u) => (u < a ? atk : s + (1 - s) * Math.exp((-LN1000 * (u - a)) / d));
    if (t < dur) return t < a ? atk : sustainAt(t);
    return sustainAt(dur) * Math.exp((-LN1000 * (t - dur)) / r);
  }
  const h = e.h ?? 0;
  if (t < a + h) return atk;
  return Math.exp((-LN1000 * (t - a - h)) / (e.t60 ?? 0.5));
}

// ---------------------------------------------------------------- filters

function biquadCoefs(type, f, q, gainDb = 0) {
  const w0 = (TAU * Math.min(Math.max(f, 10), SR * 0.45)) / SR;
  const cs = Math.cos(w0), sn = Math.sin(w0), alpha = sn / (2 * q);
  let b0, b1, b2, a0, a1, a2;
  switch (type) {
    case 'lowpass': b0 = (1 - cs) / 2; b1 = 1 - cs; b2 = b0; a0 = 1 + alpha; a1 = -2 * cs; a2 = 1 - alpha; break;
    case 'highpass': b0 = (1 + cs) / 2; b1 = -(1 + cs); b2 = b0; a0 = 1 + alpha; a1 = -2 * cs; a2 = 1 - alpha; break;
    case 'bandpass': b0 = alpha; b1 = 0; b2 = -alpha; a0 = 1 + alpha; a1 = -2 * cs; a2 = 1 - alpha; break;
    case 'peak': {
      const A = 10 ** (gainDb / 40);
      b0 = 1 + alpha * A; b1 = -2 * cs; b2 = 1 - alpha * A; a0 = 1 + alpha / A; a1 = -2 * cs; a2 = 1 - alpha / A; break;
    }
    default: throw new Error(`filter ${type}`);
  }
  return [b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0];
}

/**
 * In place. spec: { type, freq, freqEnd?, sweep? (s), q?, gainDb?, at? (s, sweep start) }.
 * The cutoff glides exponentially from freq to freqEnd over sweep seconds.
 */
export function applyFilter(buf, spec, tune = 1) {
  const { type, q = 0.707, gainDb = 0 } = spec;
  const f0 = hz(spec.freq) * (spec.track ? tune : 1);
  const f1 = spec.freqEnd !== undefined ? hz(spec.freqEnd) * (spec.track ? tune : 1) : f0;
  const sweep = spec.sweep ?? 0, at = spec.at ?? 0;
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  let c = biquadCoefs(type, f0, q, gainDb);
  for (let i = 0; i < buf.length; i++) {
    if (f1 !== f0 && (i & 31) === 0) {
      const u = sweep > 0 ? Math.min(Math.max((i / SR - at) / sweep, 0), 1) : 1;
      c = biquadCoefs(type, f0 * (f1 / f0) ** u, q, gainDb);
    }
    const x = buf[i];
    const y = c[0] * x + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2;
    x2 = x1; x1 = x; y2 = y1; y1 = y;
    buf[i] = y;
  }
  return buf;
}

// ---------------------------------------------------------------- FFT & reverb

function fft(re, im, inverse) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const ang = (TAU / len) * (inverse ? 1 : -1);
    const half = len >> 1;
    const wr = new Float64Array(half), wi = new Float64Array(half);
    for (let k = 0; k < half; k++) { wr[k] = Math.cos(ang * k); wi[k] = Math.sin(ang * k); }
    for (let i = 0; i < n; i += len) {
      for (let k = 0; k < half; k++) {
        const a = i + k, b = a + half;
        const tr = re[b] * wr[k] - im[b] * wi[k];
        const ti = re[b] * wi[k] + im[b] * wr[k];
        re[b] = re[a] - tr; im[b] = im[a] - ti;
        re[a] += tr; im[a] += ti;
      }
    }
  }
  if (inverse) for (let i = 0; i < n; i++) { re[i] /= n; im[i] /= n; }
}

function convolve(x, h) {
  let n = 1;
  while (n < x.length + h.length) n <<= 1;
  const ar = new Float64Array(n), ai = new Float64Array(n);
  const br = new Float64Array(n), bi = new Float64Array(n);
  ar.set(x); br.set(h);
  fft(ar, ai, false); fft(br, bi, false);
  for (let i = 0; i < n; i++) {
    const r = ar[i] * br[i] - ai[i] * bi[i];
    ai[i] = ar[i] * bi[i] + ai[i] * br[i];
    ar[i] = r;
  }
  fft(ar, ai, true);
  return ar.subarray(0, x.length + h.length - 1);
}

/**
 * A room tail: seeded noise × exponential decay (−60 dB at t60), through a
 * one-pole low-pass whose cutoff falls from `bright` to `dark` Hz, so the tail
 * darkens like a real wooden room; a few early reflections; unit energy.
 */
function makeIR({ t60 = 1.2, predelay = 0.01, bright = 9000, dark = 1800, seed = 7 }) {
  const r = rng(seed * 7919 + 13);
  const len = Math.ceil((predelay + t60) * SR);
  const ir = new Float64Array(len);
  const pre = Math.floor(predelay * SR);
  let lp = 0;
  for (let i = pre; i < len; i++) {
    const t = (i - pre) / SR;
    const u = Math.min(t / t60, 1);
    const fc = bright * (dark / bright) ** u;
    const k = 1 - Math.exp((-TAU * fc) / SR);
    lp += k * (r() * 2 - 1 - lp);
    const fadeIn = Math.min(t / 0.004, 1);
    ir[i] = lp * Math.exp((-LN1000 * t) / t60) * fadeIn;
  }
  for (const [ms, g] of [[7, 0.5], [13, -0.35], [19, 0.28], [29, -0.2], [41, 0.14]]) {
    const i = pre + Math.floor((ms / 1000) * SR);
    if (i < len) ir[i] += g;
  }
  let e = 0;
  for (let i = 0; i < len; i++) e += ir[i] * ir[i];
  const g = 1 / Math.sqrt(e);
  for (let i = 0; i < len; i++) ir[i] *= g;
  return ir;
}

// ---------------------------------------------------------------- partial presets

// [ratio, amplitude, t60 scale]. Inharmonic ratios give the "glass" (bowl / free bar),
// the bell uses the hum / prime / tierce / quint / nominal family.
export const PRESETS = {
  glass: [[1, 1, 1], [2.32, 0.42, 0.55], [4.25, 0.2, 0.32], [6.63, 0.09, 0.2], [9.38, 0.035, 0.12]],
  crystal: [[1, 1, 1], [2.76, 0.5, 0.6], [5.4, 0.3, 0.35], [8.93, 0.14, 0.2], [13.34, 0.05, 0.1]],
  bell: [[0.5, 0.55, 1.6], [1, 1, 1], [1.19, 0.42, 0.8], [1.5, 0.28, 0.6], [2, 0.34, 0.5], [2.5, 0.16, 0.35], [3, 0.11, 0.25], [4.2, 0.06, 0.15], [5.4, 0.035, 0.1]],
  marimba: [[1, 1, 1], [3.93, 0.3, 0.25], [9.2, 0.06, 0.08]],
  celesta: [[1, 1, 1], [2, 0.1, 0.5], [3, 0.05, 0.3], [4, 0.12, 0.2], [10.2, 0.025, 0.06]],
  tick: [[1, 1, 1], [2.4, 0.4, 0.5], [5.1, 0.15, 0.3]],
  sine: [[1, 1, 1]],
};

const MAX_PARTIAL_HZ = 15000; // nothing piercing (§5 "never harsh")

// ---------------------------------------------------------------- layers

/** Adds layer output into `out`. ctx: { tune, seed } */
function renderLayer(out, L, ctx, idx) {
  const r = rng(ctx.seed * 1000003 + idx * 7907 + 1);
  const start = Math.floor((L.start ?? 0) * SR);
  const amp = L.amp ?? 1;
  let buf;
  switch (L.type) {
    case 'partials': buf = partials(L, ctx, r); break;
    case 'osc': buf = osc(L, ctx, r); break;
    case 'fm': buf = fmPair(L, ctx, r); break;
    case 'noise': buf = noise(L, r); break;
    case 'notes': return notes(out, L, ctx, idx);
    case 'sparkle': return sparkle(out, L, ctx, r, idx);
    default: throw new Error(`layer ${L.type}`);
  }
  for (const f of [].concat(L.filter ?? [])) applyFilter(buf, f, ctx.tune);
  for (let i = 0; i < buf.length && start + i < out.length; i++) out[start + i] += buf[i] * amp;
}

function layerLength(L) {
  switch (L.type) {
    case 'notes': return Math.max(...L.seq.map(([t]) => t)) + layerLength({ ...L.inst, type: L.inst.type ?? 'partials' });
    case 'sparkle': return (L.spread ?? 0.5) + Math.max(...[].concat(L.t60 ?? 0.3)) + 0.05;
    case 'partials': return (L.a ?? 0.002) + (L.t60 ?? 0.8) * Math.max(...(L.partials ?? PRESETS[L.preset ?? 'glass']).map((p) => p[2]));
    default: return envLength(L.env ?? { t60: L.t60 ?? 0.5 });
  }
}

const layerEnd = (L) => (L.start ?? 0) + layerLength(L);

/** Pitch bend multiplier: approaches 2^(bend/12) over bendTime (smooth). */
function bendAt(L, t) {
  if (!L.bend) return 1;
  const u = Math.min(t / (L.bendTime ?? 0.1), 1);
  const s = u * u * (3 - 2 * u);
  return 2 ** ((L.bend * s) / 12);
}

function partials(L, ctx, r) {
  const f = hz(L.freq) * ctx.tune;
  const list = L.partials ?? PRESETS[L.preset ?? 'glass'];
  const len = Math.ceil(layerLength(L) * SR) + 1;
  const buf = new Float64Array(len);
  const a = L.a ?? 0.002, t60 = L.t60 ?? 0.8, detune = L.detune ?? 0;
  const bright = L.bright ?? 1; // scales every partial above the first by ratio^(bright-1)
  for (const [ratio, pa, ts] of list) {
    const fp = f * ratio;
    if (fp > MAX_PARTIAL_HZ) continue;
    const gain = pa * (ratio > 1 ? ratio ** (bright - 1) : 1);
    const pt60 = t60 * ts;
    const k = Math.exp(-LN1000 / (pt60 * SR));
    const pair = detune > 0 ? [-detune / 2, detune / 2] : [0];
    for (const dHz of pair) {
      let ph = r() * TAU, g = 1;
      const voice = gain / pair.length;
      for (let i = 0; i < len; i++) {
        const t = i / SR;
        const atk = t < a ? 0.5 - 0.5 * Math.cos((Math.PI * t) / a) : 1;
        buf[i] += Math.sin(ph) * voice * g * atk;
        ph += (TAU * (fp + dHz) * bendAt(L, t)) / SR;
        if (t >= a) g *= k;
      }
    }
  }
  if (L.strike) {
    // Mallet / tap transient: a short band-passed noise click near the 3rd harmonic.
    const n = Math.ceil(0.03 * SR);
    const s = new Float64Array(n);
    for (let i = 0; i < n; i++) s[i] = (r() * 2 - 1) * envAt({ a: 0.0004, t60: L.strikeT60 ?? 0.012 }, i / SR);
    applyFilter(s, { type: 'bandpass', freq: Math.min(f * 3, 7000), q: 1.1 });
    for (let i = 0; i < n && i < len; i++) buf[i] += s[i] * L.strike * 3;
  }
  return buf;
}

function oscSample(wave, ph, dt) {
  // ph in [0, 1)
  const blep = (t) => {
    if (t < dt) { t /= dt; return t + t - t * t - 1; }
    if (t > 1 - dt) { t = (t - 1) / dt; return t * t + t + t + 1; }
    return 0;
  };
  switch (wave) {
    case 'sine': return Math.sin(TAU * ph);
    case 'triangle': return 1 - 4 * Math.abs(ph - 0.5);
    case 'saw': return 2 * ph - 1 - blep(ph);
    case 'square': return (ph < 0.5 ? 1 : -1) + blep(ph) - blep((ph + 0.5) % 1);
    default: throw new Error(`wave ${wave}`);
  }
}

/** { wave, freq, freqEnd?, glide? (s), env, unison?, spread? (cents) } */
function osc(L, ctx, r) {
  const env = L.env ?? { t60: 0.5 };
  const len = Math.ceil(envLength(env) * SR) + 1;
  const buf = new Float64Array(len);
  const f0 = hz(L.freq) * ctx.tune;
  const f1 = L.freqEnd !== undefined ? hz(L.freqEnd) * ctx.tune : f0;
  const glide = L.glide ?? 0.1;
  const n = L.unison ?? 1, spread = L.spread ?? 0;
  for (let v = 0; v < n; v++) {
    const cents = n > 1 ? spread * (v / (n - 1) - 0.5) * 2 : 0;
    const m = 2 ** (cents / 1200);
    let ph = n > 1 ? r() : 0;
    for (let i = 0; i < len; i++) {
      const t = i / SR;
      const f = (f1 === f0 ? f0 : f0 * (f1 / f0) ** Math.min(t / glide, 1)) * m;
      const dt = f / SR;
      buf[i] += (oscSample(L.wave ?? 'sine', ph, dt) * envAt(env, t)) / n;
      ph += dt;
      if (ph >= 1) ph -= 1;
    }
  }
  return buf;
}

/** FM pair: a sine carrier phase-modulated by a sine at freq × ratio; the index decays. */
function fmPair(L, ctx) {
  const env = L.env ?? { t60: 0.8 };
  const len = Math.ceil(envLength(env) * SR) + 1;
  const buf = new Float64Array(len);
  const fc = hz(L.freq) * ctx.tune, fm = fc * (L.ratio ?? 2);
  const index = L.index ?? 2, it60 = L.indexT60 ?? 0.3, floor = L.indexFloor ?? 0;
  let pc = 0, pm = 0;
  for (let i = 0; i < len; i++) {
    const t = i / SR;
    const I = floor + (index - floor) * Math.exp((-LN1000 * t) / it60);
    buf[i] = Math.sin(pc + I * Math.sin(pm)) * envAt(env, t);
    pc += (TAU * fc * bendAt(L, t)) / SR;
    pm += (TAU * fm * bendAt(L, t)) / SR;
  }
  return buf;
}

/** { color: white|pink, env } (filters via `filter`). */
function noise(L, r) {
  const env = L.env ?? { t60: 0.2 };
  const len = Math.ceil(envLength(env) * SR) + 1;
  const buf = new Float64Array(len);
  let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
  for (let i = 0; i < len; i++) {
    const w = r() * 2 - 1;
    let s = w;
    if (L.color === 'pink') {
      // Paul Kellet's refined pink filter.
      b0 = 0.99886 * b0 + w * 0.0555179; b1 = 0.99332 * b1 + w * 0.0750759;
      b2 = 0.969 * b2 + w * 0.153852; b3 = 0.8665 * b3 + w * 0.3104856;
      b4 = 0.55 * b4 + w * 0.5329522; b5 = -0.7616 * b5 - w * 0.016898;
      s = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.11;
      b6 = w * 0.115926;
    }
    buf[i] = s * envAt(env, i / SR);
  }
  return buf;
}

/** A melody / chord: { inst: <partials|fm|osc layer without freq>, seq: [[t, note, vel?], …] } */
function notes(out, L, ctx, idx) {
  L.seq.forEach(([t, n, vel = 1], k) => {
    const layer = { type: 'partials', ...L.inst, freq: n, start: (L.start ?? 0) + t, amp: (L.amp ?? 1) * (L.inst.amp ?? 1) * vel };
    if (L.filter && !layer.filter) layer.filter = L.filter;
    renderLayer(out, layer, ctx, idx * 131 + k + 17);
  });
}

/**
 * Seeded grains of tiny glass pings: { count, start, spread, curve, lo, hi,
 * scale: 'pentatonic'|'any', t60: [min, max], amp, fade, preset }.
 * Grain times are start + spread × u^curve (curve > 1 crowds them at the start).
 */
function sparkle(out, L, ctx, r, idx) {
  const lo = hz(L.lo ?? 'C7'), hi = hz(L.hi ?? 'C8');
  const pool = L.scale === 'any' ? null : pentatonic(lo, hi);
  const t60s = [].concat(L.t60 ?? [0.15, 0.4]);
  const tmin = t60s[0], tmax = t60s[t60s.length - 1];
  const count = L.count ?? 10, spread = L.spread ?? 0.5, curve = L.curve ?? 1;
  const times = [];
  for (let k = 0; k < count; k++) times.push(spread * r() ** curve);
  times.sort((x, y) => x - y);
  times.forEach((t, k) => {
    const f = pool ? pool[Math.floor(r() * pool.length)] : lo * (hi / lo) ** r();
    const pos = spread > 0 ? t / spread : 0;
    const vel = (0.55 + 0.45 * r()) * (L.fade ? 1 - L.fade * pos : 1);
    // Sparkles follow the recipe pitch only when `track` is true (partials() applies
    // ctx.tune, so an untracked grain divides it out).
    const layer = {
      type: 'partials', preset: L.preset ?? 'glass', freq: L.track ? f : f / ctx.tune,
      start: (L.start ?? 0) + t, t60: tmin + (tmax - tmin) * r(), a: L.a ?? 0.001,
      amp: (L.amp ?? 0.2) * vel, bright: L.bright ?? 0.8,
    };
    renderLayer(out, layer, ctx, idx * 977 + k + 3);
  });
}

// ---------------------------------------------------------------- recipe

/** Expands a recipe file into one render job per output (variants). */
export function jobs(recipe) {
  const base = { ...recipe };
  delete base.variants;
  if (!recipe.variants) return [base];
  return recipe.variants.map((v) => ({ ...base, ...v, name: v.name, description: v.description ?? base.description }));
}

/** Renders one job to Float64 samples in [-1, 1] (peak-normalized). */
export function render(job) {
  const tune = 2 ** ((job.pitch ?? 0) / 12);
  const ctx = { tune, seed: job.seed ?? 1 };
  const rv = job.reverb;
  const dry = Math.max(...job.layers.map(layerEnd));
  const total = job.length ?? dry + (rv ? (rv.predelay ?? 0.01) + (rv.t60 ?? 1.2) : 0) + 0.05;
  let out = new Float64Array(Math.ceil(total * SR));
  job.layers.forEach((L, i) => renderLayer(out, L, ctx, i));

  if (rv) {
    const wet = convolve(out, makeIR({ ...rv, seed: rv.seed ?? ctx.seed }));
    const mix = rv.mix ?? 0.25;
    const dryGain = rv.dry ?? 1;
    for (let i = 0; i < out.length; i++) out[i] = out[i] * dryGain + wet[i] * mix;
  }
  for (const f of [].concat(job.filters ?? [])) applyFilter(out, f, tune);
  applyFilter(out, { type: 'highpass', freq: 25, q: 0.707 }); // DC and rumble

  // Trim the tail below −70 dB (relative to the peak), then fade the last 12 ms.
  let peak = 0;
  for (const x of out) peak = Math.max(peak, Math.abs(x));
  const floor = peak * 10 ** (-70 / 20);
  let end = out.length - 1;
  while (end > 0 && Math.abs(out[end]) < floor) end--;
  const fade = Math.floor(0.012 * SR);
  end = Math.min(out.length, end + fade);
  out = out.slice(0, end);
  for (let i = 0; i < fade && i < out.length; i++) {
    out[out.length - 1 - i] *= 0.5 - 0.5 * Math.cos((Math.PI * i) / fade);
  }
  const fadeIn = Math.floor(0.0005 * SR);
  for (let i = 0; i < fadeIn && i < out.length; i++) out[i] *= i / fadeIn;

  // Peak-normalize (S26 adds the loudness pass).
  peak = 0;
  for (const x of out) peak = Math.max(peak, Math.abs(x));
  const g = 10 ** ((job.peakDb ?? -1) / 20) / peak;
  for (let i = 0; i < out.length; i++) out[i] *= g;
  return out;
}

/** 16-bit PCM mono WAV with seeded TPDF dither (deterministic). */
export function wav(samples, seed = 1) {
  const r = rng(seed * 31 + 5);
  const n = samples.length;
  const b = Buffer.alloc(44 + n * 2);
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * 2, 4); b.write('WAVE', 8);
  b.write('fmt ', 12); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34);
  b.write('data', 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const v = Math.round(samples[i] * 32767 + (r() - r()));
    b.writeInt16LE(Math.max(-32768, Math.min(32767, v)), 44 + i * 2);
  }
  return b;
}

/** Duration, peak, RMS, crest, spectral centroid and share of energy above 8 kHz. */
export function analyze(samples) {
  let peak = 0, sum = 0;
  for (const x of samples) { peak = Math.max(peak, Math.abs(x)); sum += x * x; }
  // RMS over the loudest 100 ms window (short SFX would read as quiet over their tail).
  const w = Math.floor(0.1 * SR);
  let acc = 0, best = 0;
  for (let i = 0; i < samples.length; i++) {
    acc += samples[i] ** 2;
    if (i >= w) acc -= samples[i - w] ** 2;
    best = Math.max(best, acc);
  }
  const rms100 = Math.sqrt(best / Math.min(w, samples.length));
  let n = 1;
  while (n < samples.length) n <<= 1;
  const re = new Float64Array(n), im = new Float64Array(n);
  re.set(samples);
  fft(re, im, false);
  let num = 0, den = 0, high = 0;
  for (let k = 1; k < n / 2; k++) {
    const p = re[k] ** 2 + im[k] ** 2, f = (k * SR) / n;
    num += f * p; den += p;
    if (f > 8000) high += p;
  }
  return {
    duration: samples.length / SR,
    peakDb: db(peak),
    rms100Db: db(rms100),
    centroid: num / den,
    above8k: high / den,
    startAbs: Math.abs(samples[0]),
    endAbs: Math.abs(samples[samples.length - 1]),
  };
}

// ---------------------------------------------------------------- CLI

function loadRecipes() {
  return fs.readdirSync(RECIPES).filter((f) => f.endsWith('.json')).sort().map((f) => {
    const r = JSON.parse(fs.readFileSync(path.join(RECIPES, f), 'utf8'));
    r._file = f;
    return r;
  });
}

const ORDER = ['pickup', 'place', 'invalid', 'clear1', 'clear2', 'clear3', 'clear4', 'prism', 'fuse', 'burst', 'meter',
  'prismArrive', 'pristine', 'newBest', 'gameOver', 'uiTap', 'uiBack', 'purchase', 'chime'];

function main() {
  const args = process.argv.slice(2);
  const only = args.includes('--only') ? args[args.indexOf('--only') + 1].split(',') : null;
  const check = args.includes('--check');
  const spectro = args.includes('--spectro');
  const recipes = loadRecipes().sort((a, b) => ORDER.indexOf(a.name) - ORDER.indexOf(b.name));
  fs.mkdirSync(OUT, { recursive: true });
  const rows = [];
  let mismatches = 0;
  for (const recipe of recipes) {
    for (const job of jobs(recipe)) {
      if (only && !only.includes(job.name) && !only.includes(recipe.name)) continue;
      const t0 = performance.now();
      const s = render(job);
      const bytes = wav(s, job.seed ?? 1);
      const file = path.join(OUT, `${job.name}.wav`);
      const sha = createHash('sha256').update(bytes).digest('hex');
      if (check) {
        const disk = fs.existsSync(file) ? createHash('sha256').update(fs.readFileSync(file)).digest('hex') : 'missing';
        const ok = disk === sha;
        if (!ok) mismatches++;
        console.log(`${ok ? 'ok  ' : 'DIFF'} ${job.name}.wav ${sha.slice(0, 12)}${ok ? '' : ` (disk ${disk.slice(0, 12)})`}`);
        continue;
      }
      fs.writeFileSync(file, bytes);
      const a = analyze(s);
      rows.push({ recipe, job, a, sha, bytes: bytes.length });
      console.log(`${job.name.padEnd(12)} ${a.duration.toFixed(2)} s  peak ${a.peakDb.toFixed(1)} dBFS  rms100 ${a.rms100Db.toFixed(1)}  centroid ${Math.round(a.centroid)} Hz  >8k ${(a.above8k * 100).toFixed(1)}%  (${Math.round(performance.now() - t0)} ms)`);
      if (spectro) {
        const dir = path.join(root, 'build', 'audio', 'spectro');
        fs.mkdirSync(dir, { recursive: true });
        execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', file, '-lavfi',
          'showspectrumpic=s=640x240:legend=1:scale=log:fscale=lin:stop=16000', path.join(dir, `${job.name}.png`)]);
      }
    }
  }
  if (check) {
    console.log(mismatches ? `${mismatches} file(s) differ from their recipe` : 'all files match their recipes');
    process.exit(mismatches ? 1 : 0);
  }
  if (!only) writeReport(rows);
}

function writeReport(rows) {
  const lines = [
    '# P5 — SFX list (S25)',
    '',
    'Generated by `tool/audio/synth.mjs` from `tool/audio/recipes/*.json` (do not edit by hand: `cd tool; npm run synth`).',
    'All files: WAV, 44.1 kHz, 16-bit, mono, peak-normalized to −1 dBFS (the loudness pass is S26). Reproducible:',
    '`cd tool; node audio/synth.mjs --check` re-renders every file in memory and compares the bytes.',
    'Listen: open `docs/reports/P5_sfx_preview.html` in a browser.',
    '',
    '- **RMS 100 ms**: the loudest 100 ms window (a rough loudness for short sounds).',
    '- **Centroid / > 8 kHz**: the spectral centroid and the share of energy above 8 kHz; a harshness check (§5 "never harsh").',
    '',
    '| File | Recipe | Duration (s) | Peak (dBFS) | RMS 100 ms (dBFS) | Centroid (Hz) | > 8 kHz | What it is |',
    '|---|---|---|---|---|---|---|---|',
  ];
  for (const { recipe, job, a } of rows) {
    lines.push(`| \`${job.name}.wav\` | \`${recipe._file}\` | ${a.duration.toFixed(2)} | ${a.peakDb.toFixed(1)} | ${a.rms100Db.toFixed(1)} | ${Math.round(a.centroid)} | ${(a.above8k * 100).toFixed(1)}% | ${job.description ?? ''} |`);
  }
  const total = rows.reduce((s, r) => s + r.bytes, 0);
  lines.push('', `${rows.length} files, ${(total / 1024 / 1024).toFixed(2)} MB in total.`, '');
  fs.writeFileSync(REPORT, lines.join('\n'));

  const items = rows.map(({ job, a }) => `<tr><td><code>${job.name}</code></td><td>${a.duration.toFixed(2)} s</td><td><audio controls preload="none" src="../../assets/audio/sfx/${job.name}.wav"></audio></td><td>${job.description ?? ''}</td></tr>`);
  fs.writeFileSync(PREVIEW, `<!doctype html>
<meta charset="utf-8"><title>Chromatile SFX preview (S25)</title>
<style>body{font:15px system-ui;background:#141018;color:#eee;margin:24px}td{padding:6px 10px;border-bottom:1px solid #333}code{color:#ffd27a}</style>
<h1>Chromatile SFX preview</h1>
<p>Generated by <code>tool/audio/synth.mjs</code>. Open this file from the project folder so the relative paths resolve.</p>
<table>${items.join('\n')}</table>
`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
