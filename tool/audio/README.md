# tool/audio

`synth.mjs`: procedural SFX and ambient music generator (BUILD_PLAN §5, P5.1, P5.4). `loudness.mjs`: the loudness meter.

- **SFX recipes:** `recipes/<name>.json`, one per sound; `variants` give extra outputs (`place_1`–`3`, the 10 `chime_*` notes) with their own `pitch` (semitones) and `seed`.
- **Layers:** `partials` (additive banks: `glass`, `crystal`, `bell`, `marimba`, `celesta`, `tick`, `sine`; `t60`, `detune` beating, `bend`, `strike` transient), `osc` (sine/triangle/saw/square, glide, `unison`), `fm` (carrier + modulator with a decaying index), `noise` (white/pink), `notes` (a sequence played on a `partials` instrument), `sparkle` (seeded glass grains). Envelopes: `{a, h, t60}` or `{a, d, s, dur, r}`. Any layer takes `filter` (RBJ low/high/band-pass or peak, with `freqEnd` + `sweep`).
- **SFX master:** `filters`, `reverb` (`mix`, `t60`, `predelay`; a generated darkening noise tail, FFT convolution), trim at −70 dB, fades, then the **loudness pass (S26):** −12 LUFS momentary max, true peak ≤ −1 dBTP, up to 6 dB of lookahead limiting; a sound that still can't reach −12 stays peak-bound; variants of one recipe share one level (the quietest any of them reaches). Per recipe: `lufs`, `maxGrDb`. 16-bit WAV with seeded dither.
- **Music recipes:** `music/<name>.json`: `bpm`, `bars`, `chordBars`, `progression` (pad voicing + bass per chord), `pad`, `bass`, `celesta`, `marimba`, `glass`, `reverb`, `arc` (density: sparse at the loop boundary). The composer picks the notes by seeded rules (pentatonic celesta phrases with motif repeats, a marimba arpeggio pulse that gives way to the celesta, rare glass pings, humanized timing). Rendered stereo with tails past the end, folded onto the start (sample-periodic loop), normalized to −16 LUFS integrated, the wrap moved to the quietest point of the last 2 bars, encoded OGG Vorbis q5 (bit-exact), then checked on the decoded file (length, wrap step, coding error at the wrap).
- **Danger twin (S27):** `low` in a music recipe renders the same loop through a low-pass (`music_game_low.ogg`), aligned sample for sample, so the game can crossfade between the two.
- **Reports:** `docs/reports/P5_mix.md` (headroom of the summed sounds), `docs/reports/P5_sfx_list.md`, `docs/reports/P5_loudness.md` (every file's LUFS and peaks, the seam checks), `docs/reports/P5_sfx_preview.html` (listen). Seam excerpts and spectrograms: `build/audio/seam/`.

```
cd tool
npm run synth                          # everything → assets/audio/{sfx,music}/ + the reports (~1.5 min, several processes)
node audio/synth.mjs --sfx             # SFX only (no reports)      --music: loops only
node audio/synth.mjs --only fuse       # one recipe or loop
node audio/synth.mjs --check           # re-render in memory, compare the bytes on disk (+ seam checks)
node audio/synth.mjs --spectro         # + SFX spectrograms in build/audio/spectro/ (ffmpeg)
npm run mix                            # the real cues of the big moments summed: peaks → docs/reports/P5_mix.md
node audio/web_audio_check.mjs         # drives build/web in Chromium: sounds and loops really start (~25 s)
node audio/loudness.mjs <files…>       # integrated / momentary max / short-term max / sample and true peak
```
