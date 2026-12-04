# tool/audio

`synth.mjs`: procedural SFX (and, from S26, ambient music) generator (BUILD_PLAN §5, P5.1).

- Recipes: `recipes/<name>.json`, one per sound; `variants` give extra outputs (`place_1`–`3`, the 10 `chime_*` notes) with their own `pitch` (semitones) and `seed`.
- Layers: `partials` (additive banks: `glass`, `crystal`, `bell`, `marimba`, `celesta`, `tick`, `sine`; `t60`, `detune` beating, `bend`, `strike` transient), `osc` (sine/triangle/saw/square, glide, `unison`), `fm` (carrier + modulator with a decaying index), `noise` (white/pink), `notes` (a sequence played on a `partials` instrument), `sparkle` (seeded glass grains). Envelopes: `{a, h, t60}` or `{a, d, s, dur, r}`. Any layer takes `filter` (RBJ low/high/band-pass or peak, with `freqEnd` + `sweep`).
- Master: `filters`, `reverb` (`mix`, `t60`, `predelay`; a generated darkening noise tail, FFT convolution), trim at −70 dB, fades, peak-normalized to `peakDb` (default −1 dBFS), 16-bit WAV with seeded dither.

```
cd tool
npm run synth                          # all → assets/audio/sfx/, docs/reports/P5_sfx_list.md + P5_sfx_preview.html
node audio/synth.mjs --only fuse       # one recipe
node audio/synth.mjs --check           # re-render in memory, compare the bytes on disk
node audio/synth.mjs --spectro         # + spectrograms in build/audio/spectro/ (ffmpeg)
```
