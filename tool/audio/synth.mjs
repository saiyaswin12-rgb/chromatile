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
import { execFileSync, spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { decode, measure, momentaryMax, readWav, truePeak } from './loudness.mjs';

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

  // Peak-normalize; `normalizeSfx` then sets the loudness (S26).
  peak = 0;
  for (const x of out) peak = Math.max(peak, Math.abs(x));
  const g = 10 ** ((job.peakDb ?? -1) / 20) / peak;
  for (let i = 0; i < out.length; i++) out[i] *= g;
  return out;
}

// ---------------------------------------------------------------- loudness (S26, P5.4)

/** §5: SFX at −12 LUFS (momentary max, 400 ms), peak-safe; music at −16 LUFS integrated. */
export const SFX_LUFS = -12;
export const MUSIC_LUFS = -16;
/** Peak-safe ceiling (true peak, 4× oversampled) for every file. */
export const CEILING_DBTP = -1;
/** Most gain reduction the SFX limiter may apply to reach the target (dB). */
export const SFX_MAX_GR_DB = 6;

/**
 * Lookahead peak limiter (offline): the gain needed at each sample is spread
 * over a 1.5 ms ramp before it (a sliding minimum, then a moving average of the
 * same length, so the gain is never above what any sample needs) and recovers
 * with a 40 ms release. Returns { y, grDb } (grDb = the deepest reduction).
 */
export function limit(x, ceiling, { lookahead = 0.0015, release = 0.04 } = {}) {
  const n = x.length, L = Math.max(1, Math.round(lookahead * SR));
  const need = new Float64Array(n);
  let any = false;
  for (let i = 0; i < n; i++) {
    const a = Math.abs(x[i]);
    need[i] = a > ceiling ? ceiling / a : 1;
    if (need[i] < 1) any = true;
  }
  if (!any) return { y: Float64Array.from(x), grDb: 0 };
  // h[i] = min(need[i .. i+L-1]) with a monotonic deque.
  const h = new Float64Array(n);
  const dq = new Int32Array(n);
  let head = 0, tail = 0;
  for (let j = n - 1; j >= 0; j--) {
    while (tail > head && need[dq[tail - 1]] >= need[j]) tail--;
    dq[tail++] = j;
    while (dq[head] > j + L - 1) head++;
    h[j] = need[dq[head]];
  }
  const rc = 1 - Math.exp(-1 / (release * SR));
  const e = new Float64Array(n);
  let prev = 1;
  for (let i = 0; i < n; i++) {
    prev = Math.min(h[i], prev + (1 - prev) * rc);
    e[i] = prev;
  }
  const y = new Float64Array(n);
  let acc = L, minG = 1; // the window starts full of gain 1 (before sample 0)
  for (let i = 0; i < n; i++) {
    acc += e[i] - (i >= L ? e[i - L] : 1);
    const g = acc / L;
    y[i] = x[i] * g;
    minG = Math.min(minG, g);
  }
  return { y, grDb: -db(minG) };
}

/**
 * Variants of one recipe (the 3 `place` taps, the 10 combo chimes) share one
 * level: if any of them is peak-bound, all are set to the quietest level any of
 * them reaches, so a random variation or the next note of the combo melody never
 * jumps in loudness. Returns one normalizeSfx result per job.
 */
function levelFamily(all, rendered) {
  const first = rendered.map((x, i) => normalizeSfx(x, all[i]));
  if (all.length < 2 || !first.some((n) => n.bound)) return first;
  const family = Math.floor(Math.min(...first.map((n) => n.lufs)) * 10) / 10;
  return rendered.map((x, i) => ({ ...normalizeSfx(x, { ...all[i], lufs: family }), family, bound: true }));
}

/**
 * Sets an SFX to SFX_LUFS (momentary max) without passing CEILING_DBTP: the
 * loudest gain whose limited result stays at or under the target and needs at
 * most SFX_MAX_GR_DB of limiting. A sound that can't reach the target within
 * that limit stays "peak-bound" (quieter), which the loudness report lists.
 */
export function normalizeSfx(x, job = {}) {
  const target = job.lufs ?? SFX_LUFS;
  const maxGr = job.maxGrDb ?? SFX_MAX_GR_DB;
  let ceilDb = CEILING_DBTP - 0.3; // sample-peak ceiling; true peak is checked below
  for (let attempt = 0; attempt < 6; attempt++) {
    const ceil = 10 ** (ceilDb / 20);
    const at = (gDb) => {
      const k = 10 ** (gDb / 20);
      const { y, grDb } = limit(x.map((v) => v * k), ceil);
      return { y, grDb, m: momentaryMax([y], SR) };
    };
    const m0 = momentaryMax([x], SR);
    let lo = target - m0 - 40, hi = target - m0 + maxGr + 1;
    let best = at(lo);
    for (let it = 0; it < 28; it++) {
      const mid = (lo + hi) / 2;
      const r = at(mid);
      if (r.grDb <= maxGr + 1e-6 && r.m <= target + 1e-6) { lo = mid; best = r; } else hi = mid;
    }
    const tp = db(truePeak([best.y]));
    if (tp <= CEILING_DBTP + 1e-9) {
      const bound = best.m < target - 0.1;
      return { samples: best.y, gainDb: lo, grDb: best.grDb, lufs: best.m, truePeakDb: tp, bound };
    }
    ceilDb -= tp - CEILING_DBTP + 0.05;
  }
  throw new Error(`${job.name}: could not meet the true-peak ceiling`);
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

// ---------------------------------------------------------------- music (S26, P5.1)
//
// A generative ambient composer. A loop recipe (tool/audio/music/*.json) fixes
// the tempo, bar count, chord progression (pad voicing + bass) and instrument
// settings; everything else is chosen by seeded rules: celesta phrases (a
// pentatonic random walk that starts and ends on chord tones, with motif
// repeats), a soft marimba arpeggio pulse, sparse high glass pings, humanized
// timing and velocity, and pan. The loop is rendered with its tails (note
// releases, reverb) past the end and then folded back onto the start, so the
// end flows into the beginning exactly like a repeat: the boundary is an
// overlap-add crossfade and the result is sample-periodic (no seam).

const MUSIC_RECIPES = path.join(here, 'music');
const MUSIC_OUT = path.join(root, 'assets', 'audio', 'music');
const MUSIC_BUILD = path.join(root, 'build', 'audio', 'music');
const LOUDNESS_REPORT = path.join(root, 'docs', 'reports', 'P5_loudness.md');

const midiOf = (f) => Math.round(69 + 12 * Math.log2(f / 440));
const fromMidi = (m) => 440 * 2 ** ((m - 69) / 12);
/** Equal-power pan: p in [−1, 1] → [left, right] gains. */
const panGains = (p) => [Math.cos(((p + 1) * Math.PI) / 4), Math.sin(((p + 1) * Math.PI) / 4)];

/** Renders one layer to its own buffer (start 0). */
function renderMono(L, ctx, idx) {
  const out = new Float64Array(Math.ceil(layerLength(L) * SR) + 2);
  renderLayer(out, { ...L, start: 0 }, ctx, idx);
  return out;
}

/** Low-pass whose cutoff follows fc(t) (Hz), updated every 32 samples. In place. */
function lowpassMod(buf, fc, q = 0.707) {
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0, c = null;
  for (let i = 0; i < buf.length; i++) {
    if ((i & 31) === 0) c = biquadCoefs('lowpass', fc(i / SR), q);
    const x = buf[i];
    const y = c[0] * x + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2;
    x2 = x1; x1 = x; y2 = y1; y1 = y;
    buf[i] = y;
  }
  return buf;
}

/**
 * Overlap-add FFT convolution for long signals (blocks of `block` samples), so
 * a 2-minute loop never needs one giant FFT.
 */
function convolveLong(x, h, block = 1 << 17) {
  let n = 1;
  while (n < block + h.length - 1) n <<= 1;
  const hr = new Float64Array(n), hi = new Float64Array(n);
  hr.set(h);
  fft(hr, hi, false);
  const out = new Float64Array(x.length + h.length - 1);
  const re = new Float64Array(n), im = new Float64Array(n);
  for (let s = 0; s < x.length; s += block) {
    re.fill(0); im.fill(0);
    re.set(x.subarray(s, Math.min(s + block, x.length)));
    fft(re, im, false);
    for (let k = 0; k < n; k++) {
      const r = re[k] * hr[k] - im[k] * hi[k];
      im[k] = re[k] * hi[k] + im[k] * hr[k];
      re[k] = r;
    }
    fft(re, im, true);
    const m = Math.min(n, out.length - s);
    for (let k = 0; k < m; k++) out[s + k] += re[k];
  }
  return out;
}

/**
 * One pad note: detuned triangle/saw voices spread across the stereo field, a
 * slow swell (attack/release are seconds; release is a −60 dB time), a gentle
 * breathing tremolo and a low-pass that drifts slowly. Returns [left, right].
 */
function padNote(f, dur, P, r) {
  const env = { a: P.attack ?? 2, d: 1, s: 1, dur, r: P.release ?? 3 };
  const len = Math.ceil(envLength(env) * SR) + 1;
  const out = [new Float64Array(len), new Float64Array(len)];
  const nv = P.voices ?? 4, spread = P.detune ?? 8, sawMix = P.saw ?? 0.25, width = P.width ?? 0.7;
  const lfoRate = 0.05 + 0.07 * r(), lfoPh = r() * TAU, depth = P.breath ?? 0.15;
  for (let v = 0; v < nv; v++) {
    const cents = nv > 1 ? spread * (v / (nv - 1) - 0.5) * 2 : 0;
    const fv = f * 2 ** ((cents + (r() - 0.5) * 2) / 1200);
    const dt = fv / SR;
    const [gl, gr] = panGains(nv > 1 ? width * (v / (nv - 1) - 0.5) * 2 : 0);
    let ph = r();
    for (let i = 0; i < len; i++) {
      const t = i / SR;
      const s = (1 - sawMix) * oscSample('triangle', ph, dt) + sawMix * oscSample('saw', ph, dt);
      const a = envAt(env, t) * (1 - depth * (0.5 - 0.5 * Math.cos(TAU * lfoRate * t + lfoPh))) / nv;
      out[0][i] += s * a * gl;
      out[1][i] += s * a * gr;
      ph += dt;
      if (ph >= 1) ph -= 1;
    }
  }
  const fc0 = P.cutoff ?? 1100, mod = P.cutoffMod ?? 0.3, cRate = 0.03 + 0.04 * r(), cPh = r() * TAU;
  for (const ch of out) lowpassMod(ch, (t) => fc0 * (1 + mod * Math.sin(TAU * cRate * t + cPh)), 0.6);
  return out;
}

/** The pentatonic scale (C D E G A) as MIDI numbers between two notes. */
function scaleMidi(lo, hi) {
  const out = [];
  for (let m = midiOf(hz(lo)); m <= midiOf(hz(hi)); m++) if (PENTA.includes(((m % 12) + 12) % 12)) out.push(m);
  return out;
}

/** Composes the note list of a loop. Pure and seeded. */
export function compose(spec) {
  const r = rng(spec.seed * 2654435761 + 11);
  const beat = 60 / spec.bpm, bpb = spec.beatsPerBar ?? 4, bar = beat * bpb;
  const bars = spec.bars, cb = spec.chordBars;
  const chords = spec.progression;
  const chordAt = (b) => chords[Math.floor(b / cb) % chords.length];
  const pcs = (ch) => new Set(ch.pad.map((n) => midiOf(hz(n)) % 12));
  const jitter = (ms) => (r() - 0.5) * 2 * (ms / 1000);
  // Density arc: sparse at the loop boundary (calm seam), fuller in the middle.
  const density = (b) => (spec.arc ?? 0.5) * Math.sin((Math.PI * (b + 0.5)) / bars) + (1 - (spec.arc ?? 0.5));
  const ev = { pad: [], bass: [], celesta: [], marimba: [], glass: [] };

  // Chords overlap at the change: the next one starts swelling `lead` before its
  // bar line and the previous one holds `hold` past it (a slow swell under a fast
  // exponential release would otherwise leave a dip at every change).
  const P = spec.pad, B = spec.bass ?? {};
  const lead = P.lead ?? 0.4 * (P.attack ?? 2), hold = P.hold ?? 0.3 * (P.attack ?? 2);
  const bLead = B.lead ?? 0.4 * (B.attack ?? 1.2), bHold = B.hold ?? 0.3 * (B.attack ?? 1.2);
  for (let k = 0; k * cb < bars; k++) {
    const ch = chords[k % chords.length], t = k * cb * bar, dur = cb * bar;
    ch.pad.forEach((n, i) => ev.pad.push({ t: t - lead + i * 0.04, f: hz(n), dur: dur + lead + hold }));
    if (ch.bass) ev.bass.push({ t: t - bLead, f: hz(ch.bass), dur: dur + bLead + bHold });
  }

  // Celesta: phrases of `phraseBars`, a walk on the pentatonic scale.
  const C = spec.celesta;
  if (C) {
    const scale = scaleMidi(C.lo, C.hi);
    const slots = (C.phraseBars * bpb) / C.grid;
    const motifs = [];
    let idx = Math.floor(scale.length / 2);
    for (let p = 0; p * C.phraseBars < bars; p++) {
      const b0 = p * C.phraseBars, t0 = b0 * bar;
      const ch = chordAt(b0), tones = pcs(ch);
      const nearestTone = (i) => {
        for (let d = 0; d < scale.length; d++) {
          for (const j of [i - d, i + d]) if (j >= 0 && j < scale.length && tones.has(scale[j] % 12)) return j;
        }
        return i;
      };
      if (r() > (C.play ?? 0.65) * density(b0 + C.phraseBars / 2)) { motifs.push(null); continue; }
      let shape;
      const prev = motifs[p - 2];
      if (prev && r() < (C.repeat ?? 0.5)) {
        shape = prev; // motif repeat (re-fitted to the new chord below)
      } else {
        const k = C.notesMin + Math.floor(r() * (C.notesMax - C.notesMin + 1));
        const pos = new Set();
        while (pos.size < k) pos.add(Math.floor(r() ** 1.25 * slots * 0.8));
        const steps = [0];
        for (let i = 1; i < k; i++) {
          const u = r();
          steps.push(u < 0.12 ? -2 : u < 0.45 ? -1 : u < 0.55 ? 0 : u < 0.88 ? 1 : 2);
        }
        shape = { pos: [...pos].sort((a, b) => a - b), steps, vel: steps.map(() => 0.6 + 0.3 * r()) };
      }
      motifs.push(shape);
      idx = nearestTone(Math.min(Math.max(idx + Math.round((r() - 0.5) * 4), 1), scale.length - 2));
      shape.pos.forEach((s, i) => {
        idx += shape.steps[i];
        if (idx < 0) idx = 1; if (idx >= scale.length) idx = scale.length - 2;
        const last = i === shape.pos.length - 1;
        if (last) idx = nearestTone(idx);
        const accent = i === 0 ? 0.1 : 0;
        ev.celesta.push({
          t: t0 + s * C.grid * beat + jitter(C.jitterMs ?? 10), f: fromMidi(scale[idx]),
          vel: Math.min(1, shape.vel[i] + accent), ring: last ? 1.35 : 1, pan: (r() - 0.5) * 2 * (C.pan ?? 0.4),
        });
      });
    }
  }

  // Marimba: a soft arpeggio of chord tones on the grid, notes dropped at random.
  const M = spec.marimba;
  if (M) {
    for (let b = 0; b < bars; b++) {
      const ch = chordAt(b);
      const scale = scaleMidi(M.lo, M.hi);
      const tones = scale.filter((m) => pcs(ch).has(m % 12));
      const up = r() < 0.5;
      const per = bpb / M.grid;
      for (let s = 0; s < per; s++) {
        const onBeat = (s * M.grid) % 1 === 0;
        const p = (s === 0 ? 1 : onBeat ? M.playOn : M.playOff) * density(b);
        if (r() > p) continue;
        const i = up ? s % tones.length : tones.length - 1 - (s % tones.length);
        ev.marimba.push({
          t: b * bar + s * M.grid * beat + jitter(M.jitterMs ?? 8), f: fromMidi(tones[i]),
          vel: (s === 0 ? 0.9 : onBeat ? 0.7 : 0.5) * (0.85 + 0.15 * r()), pan: (r() - 0.5) * 2 * (M.pan ?? 0.3),
        });
      }
    }
  }

  // The marimba gives way to the celesta: no hit within 60 ms of a celesta note
  // (two mallets on one instant read as a clack and make the loudest peaks).
  ev.marimba = ev.marimba.filter((m) => !ev.celesta.some((c) => Math.abs(c.t - m.t) < 0.06));

  // Glass pings: rare high chord tones, like light catching the glass.
  const G = spec.glass;
  if (G) {
    const scale = scaleMidi(G.lo, G.hi);
    for (let b = 0; b < bars; b++) {
      if (r() > G.perBar * density(b)) continue;
      const tones = scale.filter((m) => pcs(chordAt(b)).has(m % 12));
      ev.glass.push({
        t: b * bar + Math.floor(r() * bpb * 2) * beat * 0.5 + jitter(12),
        f: fromMidi(tones[Math.floor(r() * tones.length)]), vel: 0.6 + 0.4 * r(), pan: (r() - 0.5) * 1.4,
      });
    }
  }
  const loopSamples = Math.round(bars * bar * SR);
  return { ev, loopSamples, bar, beat };
}

/** Renders a loop recipe → { channels: [L, R], loopSamples, notes } (exactly periodic, unnormalized). */
export function renderMusic(spec) {
  const { ev, loopSamples } = compose(spec);
  const ctx = { tune: 1, seed: spec.seed };
  const rv = spec.reverb;
  // Room for the longest note that starts just before the wrap, plus its release and the hall.
  const longest = Math.max(...Object.values(ev).flat().map((e) => e.dur ?? 0), 0);
  const tail = longest + (spec.pad?.release ?? 3) + (rv.t60 ?? 3) + (rv.predelay ?? 0.02) + 4;
  const len = loopSamples + Math.ceil(tail * SR);
  const dry = [new Float64Array(len), new Float64Array(len)];
  const send = [new Float64Array(len), new Float64Array(len)];
  const energy = {};
  const add = (key, buf2, at, inst, gain, pan = 0) => {
    const [gl, gr] = panGains(pan);
    let start = Math.floor(at * SR);
    if (start < 0) start += loopSamples; // a note humanized to before 0 belongs to the previous repeat
    const sendG = inst.send ?? 0.5, dryG = inst.dry ?? 1;
    let acc = 0;
    // A mono source is panned (centre = unity in both channels); a stereo one keeps its image.
    for (let c = 0; c < 2; c++) {
      const b = buf2.length === 1 ? buf2[0] : buf2[c];
      const g = buf2.length === 1 ? gain * (c === 0 ? gl : gr) * Math.SQRT2 : gain;
      for (let i = 0; i < b.length; i++) {
        const j = start + i;
        if (j < 0 || j >= len) throw new Error(`${spec.name}: note outside the render buffer`);
        dry[c][j] += b[i] * g * dryG;
        send[c][j] += b[i] * g * sendG;
        acc += (b[i] * g) ** 2;
      }
    }
    energy[key] = (energy[key] ?? 0) + acc;
  };
  let idx = 0;
  const pr = rng(spec.seed * 7 + 3);
  for (const e of ev.pad) add('pad', padNote(e.f, e.dur, spec.pad, pr), e.t, spec.pad, spec.pad.amp);
  for (const e of ev.bass) {
    const B = spec.bass;
    const layer = { type: 'osc', wave: 'sine', freq: e.f, env: { a: B.attack ?? 1.2, d: 1, s: 1, dur: e.dur, r: B.release ?? 2.5 } };
    const sub = renderMono(layer, ctx, idx++);
    const oct = renderMono({ ...layer, freq: e.f * 2 }, ctx, idx++);
    for (let i = 0; i < sub.length; i++) sub[i] += oct[i] * (B.octave ?? 0.3);
    add('bass', [sub], e.t, B, B.amp, 0);
  }
  const inst = (key, I, preset, e) => {
    const layer = {
      type: 'partials', preset, freq: e.f, t60: I.t60 * (e.ring ?? 1), a: I.a ?? 0.002, strike: I.strike ?? 0,
      detune: I.detune ?? 0, bright: I.bright ?? 1, filter: I.lowpass ? { type: 'lowpass', freq: I.lowpass, q: 0.707 } : undefined,
    };
    add(key, [renderMono(layer, ctx, idx++)], e.t, I, I.amp * e.vel, e.pan);
  };
  for (const e of ev.celesta) inst('celesta', spec.celesta, 'celesta', e);
  for (const e of ev.marimba) inst('marimba', spec.marimba, 'marimba', e);
  for (const e of ev.glass) inst('glass', spec.glass, 'glass', e);

  // Stereo reverb: one generated hall tail per channel (decorrelated seeds).
  const out = dry.map((d, c) => {
    const wet = convolveLong(send[c], makeIR({ ...rv, seed: (rv.seed ?? spec.seed) + c * 101 }));
    const o = new Float64Array(len);
    for (let i = 0; i < len; i++) o[i] = d[i] + wet[i] * (rv.mix ?? 0.3);
    for (const f of [].concat(spec.filters ?? [])) applyFilter(o, f);
    applyFilter(o, { type: 'highpass', freq: 30, q: 0.707 });
    return o;
  });
  // Fold the tails back onto the start: the loop becomes exactly periodic.
  const channels = out.map((o) => {
    const loop = new Float64Array(loopSamples);
    for (let i = 0; i < o.length; i++) loop[i % loopSamples] += o[i];
    return loop;
  });
  const notes = Object.fromEntries(Object.entries(ev).map(([k, v]) => [k, v.length]));
  // Dry energy per instrument relative to the pad (dB): a balance check without rendering stems.
  const balance = Object.fromEntries(Object.entries(energy).map(([k, v]) => [k, Number((10 * Math.log10(v / energy.pad)).toFixed(1))]));
  return { channels, loopSamples, notes, balance };
}

/** 32-bit float stereo WAV (the encoder's input; build/ only). */
function wavFloat(channels) {
  const n = channels[0].length, ch = channels.length;
  const b = Buffer.alloc(44 + n * ch * 4);
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * ch * 4, 4); b.write('WAVE', 8);
  b.write('fmt ', 12); b.writeUInt32LE(16, 16); b.writeUInt16LE(3, 20); b.writeUInt16LE(ch, 22);
  b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * ch * 4, 28); b.writeUInt16LE(ch * 4, 32); b.writeUInt16LE(32, 34);
  b.write('data', 36); b.writeUInt32LE(n * ch * 4, 40);
  for (let i = 0; i < n; i++) for (let c = 0; c < ch; c++) b.writeFloatLE(channels[c][i], 44 + (i * ch + c) * 4);
  return b;
}

/** OGG Vorbis (q5, §0.6) via ffmpeg, bit-exact (fixed stream serial, no version tags). */
function encodeOgg(wavFile, oggFile, quality = 5) {
  execFileSync('ffmpeg', ['-y', '-v', 'error', '-i', wavFile, '-map_metadata', '-1', '-c:a', 'libvorbis', '-q:a', String(quality),
    '-fflags', '+bitexact', '-flags:a', '+bitexact', oggFile]);
}

/** Where |x[0] − x[N−1]| (the step a looping player plays) ranks among the loop's |x[i] − x[i−1]|. */
function wrapStepRank(x) {
  const n = x.length;
  const d1 = new Float64Array(n);
  for (let i = 1; i < n; i++) d1[i] = Math.abs(x[i] - x[i - 1]);
  const step = Math.abs(x[0] - x[n - 1]);
  d1[0] = step;
  let below = 0;
  for (let i = 1; i < n; i++) if (d1[i] < step) below++;
  return { stepDb: 20 * Math.log10(Math.max(step, 1e-12)), rank: below / (n - 1) };
}

/**
 * Loop seam check (S26 step 3). A looping player goes x[N−1] → x[0], so:
 *  (a) the decoded length is exactly the loop length (sample-accurate end);
 *  (b) the master is periodic: its wrap step is within its own sample-to-sample
 *      range (rank ≤ 99.9 %);
 *  (c) the decoded wrap step is within the decoded loop's range too (≤ 99.9 %);
 *  (d) the coding error (decoded − master), band-passed to 1–8 kHz where a click
 *      would be heard, has no more energy in the 5 ms windows at the wrap than
 *      the 99th percentile of its 5 ms windows over the loop: the encoder adds
 *      nothing at the wrap that it doesn't add everywhere.
 */
export function seamCheck(channels, loopSamples, master) {
  const n = channels[0].length;
  const res = { length: n, expected: loopSamples, lengthOk: n === loopSamples, channels: [] };
  channels.forEach((x, c) => {
    const ch = { decoded: wrapStepRank(x) };
    if (master && master[c].length === n) {
      const m = master[c];
      ch.master = wrapStepRank(m);
      // Coding error, rotated so the wrap sits mid-buffer, then band-passed.
      const s0 = Math.floor(n / 2);
      const e = new Float64Array(n);
      for (let i = 0; i < n; i++) { const k = (i + s0) % n; e[i] = x[k] - m[k]; }
      applyFilter(e, { type: 'highpass', freq: 1000, q: 0.707 });
      applyFilter(e, { type: 'highpass', freq: 1000, q: 0.707 });
      applyFilter(e, { type: 'lowpass', freq: 8000, q: 0.707 });
      const w = Math.round(0.005 * SR), settle = Math.round(0.5 * SR), wrap = n - s0;
      const winE = (s) => { let acc = 0; for (let i = s; i < s + w; i++) acc += e[i] ** 2; return acc; };
      const all = [];
      for (let s = settle; s + w <= n; s += w) all.push(winE(s));
      all.sort((a, b) => a - b);
      const p99 = all[Math.floor(all.length * 0.99)];
      const atWrap = Math.max(winE(wrap - w), winE(wrap - Math.floor(w / 2)), winE(wrap));
      ch.errWrapVsP99Db = 10 * Math.log10(atWrap / p99);
      ch.errWrapDb = 10 * Math.log10(atWrap / w);
      ch.errP99Db = 10 * Math.log10(p99 / w);
    }
    res.channels.push(ch);
  });
  res.ok = res.lengthOk && res.channels.every((c) => c.decoded.rank <= 0.999
    && (c.master === undefined || (c.master.rank <= 0.999 && c.errWrapVsP99Db <= 0)));
  return res;
}

function loadMusic() {
  if (!fs.existsSync(MUSIC_RECIPES)) return [];
  return fs.readdirSync(MUSIC_RECIPES).filter((f) => f.endsWith('.json')).sort().map((f) => {
    const r = JSON.parse(fs.readFileSync(path.join(MUSIC_RECIPES, f), 'utf8'));
    r._file = f;
    return r;
  });
}

/**
 * Candidate wrap points: the quietest moments (1–8 kHz energy over ±23 ms, both
 * channels) in the last `bars` bars of the cycle, at least 100 ms apart. Lossy
 * coding noise follows the local level, so a quiet wrap keeps the two ends'
 * independent coding errors smallest. Returns sample offsets, quietest first.
 */
function quietWrapCandidates(channels, loopSamples, barSamples, bars = 2, count = 6) {
  const lo = loopSamples - Math.round(bars * barSamples);
  const pad = Math.round(0.2 * SR);
  const band = channels.map((x) => {
    const seg = Float64Array.from(x.subarray(lo - pad));
    applyFilter(seg, { type: 'highpass', freq: 1000, q: 0.707 });
    applyFilter(seg, { type: 'lowpass', freq: 8000, q: 0.707 });
    return seg;
  });
  const half = 1024, hop = 256, scored = [];
  for (let s = lo + half; s < loopSamples - half; s += hop) {
    let e = 0;
    for (const b of band) for (let i = s - half; i < s + half; i++) e += b[i - lo + pad] ** 2;
    scored.push([e, s]);
  }
  scored.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  const out = [];
  for (const [, s] of scored) {
    if (out.every((o) => Math.abs(o - s) > 0.1 * SR)) out.push(s);
    if (out.length === count) break;
  }
  return out;
}

const rotate = (x, off) => { const n = x.length, o = new Float64Array(n); for (let i = 0; i < n; i++) o[i] = x[(i + off) % n]; return o; };

/**
 * Renders, normalizes, picks the wrap point, encodes and checks one loop.
 * Returns its report row. The file starts `lead` seconds before bar 1 (a short
 * lead-in from the last chord); the cycle is unchanged.
 */
function buildMusic(spec, { check = false } = {}) {
  const t0 = performance.now();
  const { channels, loopSamples, notes, balance } = renderMusic(spec);
  const barSamples = (60 / spec.bpm) * (spec.beatsPerBar ?? 4) * SR;
  const lufs = measure(channels, SR).integrated;
  let gainDb = (spec.lufs ?? MUSIC_LUFS) - lufs;
  fs.mkdirSync(MUSIC_BUILD, { recursive: true });
  const target = check ? path.join(MUSIC_BUILD, `${spec.name}.check.ogg`) : path.join(MUSIC_OUT, `${spec.name}.ogg`);
  fs.mkdirSync(path.dirname(target), { recursive: true });
  const wavFile = path.join(MUSIC_BUILD, `${spec.name}.master.wav`);
  const tryFile = path.join(MUSIC_BUILD, `${spec.name}.try.ogg`);
  let best = null;
  for (let attempt = 0; attempt < 4; attempt++) {
    const g = 10 ** (gainDb / 20);
    best = null;
    for (const off of quietWrapCandidates(channels, loopSamples, barSamples)) {
      const master = channels.map((ch) => rotate(ch, off).map((v) => v * g));
      fs.writeFileSync(wavFile, wavFloat(master));
      encodeOgg(wavFile, tryFile);
      const decoded = decode(tryFile, { ch: 2, sr: SR }).channels;
      const seam = seamCheck(decoded, loopSamples, master);
      const err = Math.max(...seam.channels.map((c) => c.errWrapVsP99Db));
      if (!best || (seam.ok && !best.seam.ok) || (seam.ok === best.seam.ok && err < best.err)) {
        best = { off, master, decoded, seam, err };
        fs.copyFileSync(tryFile, target);
      }
      if (seam.ok) break;
    }
    const tp = 20 * Math.log10(truePeak(best.decoded));
    if (tp <= CEILING_DBTP) break;
    gainDb -= tp - CEILING_DBTP + 0.1; // not expected for these pads; kept peak-safe anyway
  }
  fs.rmSync(tryFile, { force: true });
  fs.writeFileSync(wavFile, wavFloat(best.master));
  const m = measure(best.decoded, SR);
  const lead = (loopSamples - best.off) / SR;
  console.log(`${spec.name.padEnd(12)} ${(loopSamples / SR).toFixed(2)} s  ${spec.bpm} BPM × ${spec.bars} bars  lead-in ${lead.toFixed(2)} s  I ${m.integrated.toFixed(1)} LUFS  TP ${m.truePeakDb.toFixed(1)} dBTP  seam ${best.seam.ok ? 'ok' : 'FAIL'}  notes ${JSON.stringify(notes)}  balance dB ${JSON.stringify(balance)}  (${Math.round(performance.now() - t0)} ms)`);
  return { spec, m, seam: best.seam, loopSamples, notes, balance, lead, master: best.master, file: target, bytes: fs.statSync(target).size };
}

/**
 * The danger-state twin of a loop (S27, §4.5 "the music filters down"): the
 * finished master through a 24 dB/octave low-pass, encoded like the loop. The
 * filter runs over the cycle twice and the second pass is kept, so the result is
 * as periodic as the master and sample-aligned with it (the AudioService
 * crossfades between the two at the same position). Not re-normalized: it is
 * meant to sound like the same music behind a door.
 *
 * Its seam check is absolute: with almost no music above 1 kHz, "no worse than
 * the file's own codec error up there" asks for silence. Instead the error at the
 * wrap must stay 10 dB under what the full loop's codec error reaches anyway (its
 * p99). Quality 8 gets there at a third of the full loop's size.
 */
function encodeLow(spec, full, file) {
  const low = spec.low, n = full[0].length;
  const master = full.map((x) => {
    const two = new Float64Array(2 * n);
    two.set(x, 0); two.set(x, n);
    applyFilter(two, { type: 'lowpass', freq: low.lowpass, q: 0.5412 });
    applyFilter(two, { type: 'lowpass', freq: low.lowpass, q: 1.3066 });
    return two.slice(n);
  });
  const wavFile = path.join(MUSIC_BUILD, `${low.name}.master.wav`);
  fs.writeFileSync(wavFile, wavFloat(master));
  encodeOgg(wavFile, file, 8);
  const decoded = decode(file, { ch: 2, sr: SR }).channels;
  return { decoded, seam: seamCheck(decoded, n, master) };
}

function buildLow(row, { check = false } = {}) {
  const low = row.spec.low;
  const spec = { ...row.spec, ...low, low: undefined };
  const n = row.loopSamples;
  const file = check ? path.join(MUSIC_BUILD, `${low.name}.check.ogg`) : path.join(MUSIC_OUT, `${low.name}.ogg`);
  const { decoded, seam } = encodeLow(row.spec, row.master, file);
  const limit = Math.max(...row.seam.channels.map((c) => c.errP99Db)) - 10;
  const wrapDb = Math.max(...seam.channels.map((c) => c.errWrapDb));
  seam.twin = { wrapDb, limit };
  seam.ok = seam.lengthOk && wrapDb <= limit && seam.channels.every((c) => c.decoded.rank <= 0.999 && c.master.rank <= 0.999);
  const m = measure(decoded, SR);
  console.log(`${low.name.padEnd(12)} low-pass ${low.lowpass} Hz  I ${m.integrated.toFixed(1)} LUFS  TP ${m.truePeakDb.toFixed(1)} dBTP  seam ${seam.ok ? 'ok' : 'FAIL'}`);
  return { spec, m, seam, loopSamples: n, notes: row.notes, balance: row.balance, lead: row.lead, file, bytes: fs.statSync(file).size };
}

/** A 6 s excerpt across the wrap (last 3 s + first 3 s of the decoded loop) and its spectrogram. */
function writeSeamExcerpt(name, file) {
  const { channels } = decode(file, { ch: 2, sr: SR });
  const n = channels[0].length, k = 3 * SR;
  const ex = channels.map((x) => { const o = new Float64Array(2 * k); o.set(x.subarray(n - k), 0); o.set(x.subarray(0, k), k); return o; });
  const dir = path.join(root, 'build', 'audio', 'seam');
  fs.mkdirSync(dir, { recursive: true });
  const wf = path.join(dir, `${name}_seam.wav`);
  fs.writeFileSync(wf, wavFloat(ex));
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', wf, '-lavfi',
    'showspectrumpic=s=900x300:legend=1:scale=log:fscale=lin:stop=12000', path.join(dir, `${name}_seam.png`)]);
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', wf, '-lavfi',
    'showwavespic=s=1200x240:split_channels=1', path.join(dir, `${name}_seam_wave.png`)]);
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

/**
 * A full run (or --check) as parallel processes: the SFX and each loop are
 * seeded separately, so the bytes don't depend on the order. Each part hands
 * its report rows back through a JSON file in build/audio/.
 */
async function mainParallel(args) {
  const self = fileURLToPath(import.meta.url);
  const dir = path.join(root, 'build', 'audio');
  fs.mkdirSync(dir, { recursive: true });
  const parts = [['--sfx'], ...loadMusic().map((m) => ['--music', '--only', m.name])];
  const out = await Promise.all(parts.map((p, i) => new Promise((resolve, reject) => {
    const file = path.join(dir, `rows_${i}.json`);
    fs.rmSync(file, { force: true });
    const child = spawn(process.execPath, [self, ...args, ...p, '--rows', file], { stdio: 'inherit' });
    child.on('error', reject);
    child.on('exit', (code) => resolve({ code, file }));
  })));
  if (out.some((o) => o.code !== 0)) process.exit(1);
  if (args.includes('--check')) return;
  const got = out.map((o) => { const r = JSON.parse(fs.readFileSync(o.file, 'utf8')); fs.rmSync(o.file); return r; });
  const rows = got.flatMap((r) => r.rows), musicRows = got.flatMap((r) => r.musicRows);
  writeReport(rows, musicRows);
  writeLoudnessReport(rows, musicRows);
}

function main() {
  const args = process.argv.slice(2);
  if (!args.some((a) => ['--sfx', '--music', '--only'].includes(a))) return mainParallel(args);
  const only = args.includes('--only') ? args[args.indexOf('--only') + 1].split(',') : null;
  const check = args.includes('--check');
  const spectro = args.includes('--spectro');
  const doSfx = !args.includes('--music');
  const doMusic = !args.includes('--sfx');
  const recipes = loadRecipes().sort((a, b) => ORDER.indexOf(a.name) - ORDER.indexOf(b.name));
  fs.mkdirSync(OUT, { recursive: true });
  const rows = [];
  let mismatches = 0;
  for (const recipe of doSfx ? recipes : []) {
    const all = jobs(recipe);
    if (only && !all.some((j) => only.includes(j.name)) && !only.includes(recipe.name)) continue;
    const t0 = performance.now();
    const norms = levelFamily(all, all.map(render));
    for (const [k, job] of all.entries()) {
      if (only && !only.includes(job.name) && !only.includes(recipe.name)) continue;
      const norm = norms[k];
      const s = norm.samples;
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
      rows.push({ recipe, job, a, sha, bytes: bytes.length, norm, file });
      console.log(`${job.name.padEnd(12)} ${a.duration.toFixed(2)} s  ${norm.lufs.toFixed(1)} LUFS (M max)${norm.bound ? ' peak-bound' : ''}${norm.family !== undefined ? ` family ${norm.family}` : ''}  TP ${norm.truePeakDb.toFixed(1)} dBTP  GR ${norm.grDb.toFixed(1)} dB  centroid ${Math.round(a.centroid)} Hz  >8k ${(a.above8k * 100).toFixed(1)}%  (${Math.round(performance.now() - t0)} ms)`);
      if (spectro) {
        const dir = path.join(root, 'build', 'audio', 'spectro');
        fs.mkdirSync(dir, { recursive: true });
        execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', file, '-lavfi',
          'showspectrumpic=s=640x240:legend=1:scale=log:fscale=lin:stop=16000', path.join(dir, `${job.name}.png`)]);
      }
    }
  }
  const musicRows = [];
  for (const spec of doMusic ? loadMusic() : []) {
    if (only && !only.includes(spec.name)) continue;
    const built = buildMusic(spec, { check });
    const all = spec.low ? [built, buildLow(built, { check })] : [built];
    delete built.master;
    for (const row of all) {
    const name = row.spec.name;
    if (!row.seam.ok) mismatches += check ? 1 : 0;
    if (check) {
      const disk = path.join(MUSIC_OUT, `${name}.ogg`);
      const a = fs.existsSync(disk) ? createHash('sha256').update(fs.readFileSync(disk)).digest('hex') : 'missing';
      const b = createHash('sha256').update(fs.readFileSync(row.file)).digest('hex');
      const ok = a === b;
      if (!ok) mismatches++;
      console.log(`${ok ? 'ok  ' : 'DIFF'} ${name}.ogg ${b.slice(0, 12)}${ok ? '' : ` (disk ${a.slice(0, 12)})`}`);
      fs.rmSync(row.file);
      continue;
    }
    writeSeamExcerpt(name, row.file);
    musicRows.push(row);
    }
  }
  if (check) {
    console.log(mismatches ? `${mismatches} file(s) differ from their recipe` : 'all files match their recipes');
    process.exit(mismatches ? 1 : 0);
  }
  const rowsFile = args.includes('--rows') ? args[args.indexOf('--rows') + 1] : null;
  if (rowsFile) {
    for (const r of rows) delete r.norm.samples;
    fs.writeFileSync(rowsFile, JSON.stringify({ rows, musicRows }));
  }
}

function writeReport(rows, musicRows) {
  const lines = [
    '# P5 — SFX list (S25, loudness pass S26)',
    '',
    'Generated by `tool/audio/synth.mjs` from `tool/audio/recipes/*.json` (do not edit by hand: `cd tool; npm run synth`).',
    'All files: WAV, 44.1 kHz, 16-bit, mono, loudness-normalized to −12 LUFS (momentary max) and peak-safe at −1 dBTP',
    '(levels per file: `docs/reports/P5_loudness.md`). Reproducible: `cd tool; node audio/synth.mjs --check` re-renders',
    'every file in memory and compares the bytes. Listen: open `docs/reports/P5_sfx_preview.html` in a browser.',
    '',
    '- **RMS 100 ms**: the loudest 100 ms window.',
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
  const music = musicRows.map(({ spec, loopSamples }) => `<tr><td><code>${spec.name}</code></td><td>${(loopSamples / SR).toFixed(1)} s</td><td><audio controls loop preload="none" src="../../assets/audio/music/${spec.name}.ogg"></audio></td><td>${spec.description ?? ''}</td></tr>`);
  fs.writeFileSync(PREVIEW, `<!doctype html>
<meta charset="utf-8"><title>Chromatile audio preview (S25–S26)</title>
<style>body{font:15px system-ui;background:#141018;color:#eee;margin:24px}td{padding:6px 10px;border-bottom:1px solid #333}code{color:#ffd27a}</style>
<h1>Chromatile audio preview</h1>
<p>Generated by <code>tool/audio/synth.mjs</code>. Open this file from the project folder so the relative paths resolve.
The browser's own loop (the <code>loop</code> attribute) may leave a tiny gap at the wrap; the files themselves are seamless (see <code>P5_loudness.md</code>).</p>
<h2>Music (loops)</h2>
<table>${music.join('\n')}</table>
<h2>SFX</h2>
<table>${items.join('\n')}</table>
`);
}

const f1 = (v) => (Number.isFinite(v) ? v.toFixed(1) : '—');

function writeLoudnessReport(rows, musicRows) {
  const lines = [
    '# P5 — Loudness report (S26, P5.4)',
    '',
    'Generated by `cd tool; npm run synth` (do not edit by hand). Every value is measured on the file **as shipped**:',
    'the 16-bit WAV for SFX, the decoded OGG Vorbis for music. Meter: `tool/audio/loudness.mjs`, ITU-R BS.1770-4',
    '(K-weighting, 400 ms blocks, −70 LUFS absolute and −10 LU relative gates; every channel weight 1, like ffmpeg\'s',
    '`ebur128`, which agrees to 0.1 LU on the S25 files); true peak by 4× oversampling.',
    '',
    `**Targets (§5).** Music: **${MUSIC_LUFS} LUFS integrated**. SFX: **${SFX_LUFS} LUFS**, read as the *momentary maximum*`,
    '(the loudest 400 ms window, the usual reading for one-shots: integrated loudness gates most of a short decaying',
    `sound away and does not exist under 400 ms). **Peak-safe:** every file stays at or under **${CEILING_DBTP} dBTP**. An SFX`,
    `whose crest factor is too high for −12 LUFS under that ceiling gets at most ${SFX_MAX_GR_DB} dB of lookahead limiting`,
    '(1.5 ms ramp, 40 ms release); if that is not enough it stays **peak-bound**: as loud as the ceiling allows.',
    '',
    '## Music',
    '',
    '| File | Length | Tempo × bars | Integrated (LUFS) | Momentary max (LUFS) | Sample peak (dBFS) | True peak (dBTP) | Size | Loop seam |',
    '|---|---|---|---|---|---|---|---|---|',
  ];
  for (const { spec, m, seam, loopSamples, bytes, lead } of musicRows) {
    const c = seam.channels;
    const pct = (v) => `${(v * 100).toFixed(1)} %`;
    const mr = Math.max(...c.map((x) => x.master.rank)), dr = Math.max(...c.map((x) => x.decoded.rank));
    const err = Math.max(...c.map((x) => x.errWrapVsP99Db));
    lines.push(`| \`${spec.name}.ogg\` | ${(loopSamples / SR).toFixed(2)} s (${loopSamples.toLocaleString('en-US')} samples) | ${spec.bpm} BPM × ${spec.bars} | ${f1(m.integrated)} | ${f1(m.momentaryMax)} | ${f1(m.samplePeakDb)} | ${f1(m.truePeakDb)} | ${(bytes / 1024).toFixed(0)} KB | ${seam.ok ? '✅' : '❌'} wrap ${lead.toFixed(2)} s before bar 1; length ${seam.lengthOk ? 'exact' : `wrong (${seam.length})`}; wrap step rank: master ${pct(mr)}, decoded ${pct(dr)} (≤ 99.9 %); coding error at the wrap ${seam.twin ? `${seam.twin.wrapDb.toFixed(1)} dBFS (≤ ${seam.twin.limit.toFixed(1)})` : `${err >= 0 ? '+' : ''}${err.toFixed(1)} dB vs its p99 (≤ 0)`} |`);
  }
  lines.push('', '**Loop seam (S26 step 3).** The composer renders each loop with its tails (pad releases, the 3 s hall)',
    'past the end and folds them back onto the start, so the master is sample-periodic: the end crossfades into the',
    'beginning exactly like a repeat. Checked on the decoded OGG: (a) the length is exactly the loop (Vorbis end',
    'trimming), (b) the master\'s wrap step and (c) the decoded wrap step rank inside the loop\'s own sample-to-sample',
    'range, (d) the coding error in 1–8 kHz at the wrap is no larger than the 99th percentile of the codec\'s error',
    'elsewhere (lossy coding makes the two ends\' errors independent, so this is the meaningful bound; the error',
    'there is ~30 dB under the music). Seam excerpts (last 3 s + first 3 s) for listening and their spectrograms:',
    '`build/audio/seam/<name>_seam.{wav,png}`. Whether a player loops without a gap is the AudioService\'s job (S27).',
    '', '**Danger state (S27).** `music_game_low.ogg` is `music_game` through a 24 dB/octave low-pass at 420 Hz, cut at the',
    'same sample and not re-normalized: the AudioService crossfades between the two. It has almost no sound above',
    '1 kHz to compare the coding error with, so its limit there is absolute: 10 dB under the full loop\'s p99.');
  lines.push('', '## SFX', '', '| File | Duration (s) | Momentary max (LUFS) | Integrated (LUFS) | Sample peak (dBFS) | True peak (dBTP) | Limiter GR (dB) | Status |', '|---|---|---|---|---|---|---|---|');
  for (const { job, norm, file } of rows) {
    const { sr, channels } = readWav(file);
    const m = measure(channels, sr);
    lines.push(`| \`${job.name}.wav\` | ${m.duration.toFixed(2)} | ${f1(m.momentaryMax)} | ${f1(m.integrated)} | ${f1(m.samplePeakDb)} | ${f1(m.truePeakDb)} | ${norm.grDb.toFixed(1)} | ${norm.family !== undefined ? `family level ${norm.family.toFixed(1)}` : norm.bound ? `peak-bound (${(m.momentaryMax - SFX_LUFS).toFixed(1)} LU)` : 'at target'} |`);
  }
  const bound = rows.filter((r) => r.norm.bound);
  lines.push('', `${rows.length - bound.length} of ${rows.length} SFX at the target; ${bound.length} below it: peak-bound, or a variant held at its family's level${bound.length ? ` (${bound.map((r) => r.job.name).join(', ')})` : ''}.`,
    'A **family level** is the level every variant of one recipe shares (the 3 `place` taps, the 10 combo chimes, the 5 `burst` chain waves): the quietest',
    'any of them reaches under the ceiling, so a random variation or the next note of the combo melody never jumps in loudness.',
    'Integrated loudness is "—" for sounds shorter than one 400 ms block. The relative mix of the sounds in play',
    '(per-event volumes, ducking the music under big events) is set in the AudioService (S27, P5.2).', '');
  fs.writeFileSync(LOUDNESS_REPORT, lines.join('\n'));
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
