# Assets & licenses
Every font, sound, image or other third-party asset shipped in the app or used to build it.

| Asset | Source | License | Path |
|---|---|---|---|
| Flutter template launcher icons (temporary; replaced in S51) | `flutter create` template | BSD-3-Clause (Flutter) | `android/app/src/main/res/mipmap-*/`, `ios/Runner/Assets.xcassets/`, `web/icons/`, `web/favicon.png` |
| Unbounded (variable font, `wght` 200–900; used at 600 and 800 via `fontVariations`) | Google Fonts repo, `google/fonts` `ofl/unbounded/Unbounded[wght].ttf` (upstream: googlefonts/unbounded, w3f/unbounded); downloaded 2026-11-14, SHA-256 `323b511b…54372c3f` | SIL Open Font License 1.1, © 2022 The Unbounded Project Authors | `assets/fonts/Unbounded-Variable.ttf`, license `assets/fonts/OFL-Unbounded.txt` |
| Outfit Regular (400) and SemiBold (600) | `Outfitio/Outfit-Fonts` `fonts/ttf/` (the official repo; also published on Google Fonts); downloaded 2026-11-14, SHA-256 `3b64ac4f…15ab861b` (Regular), `bf2e1d2a…c1339608` (SemiBold) | SIL Open Font License 1.1, © 2021 The Outfit Project Authors | `assets/fonts/Outfit-Regular.ttf`, `assets/fonts/Outfit-SemiBold.ttf`, license `assets/fonts/OFL-Outfit.txt` |
| Sound effects: `pickup`, `place_1`–`place_3`, `invalid`, `clear1`–`clear4`, `prism`, `fuse`, `burst`, `meter`, `prismArrive`, `pristine`, `newBest`, `gameOver`, `uiTap`, `uiBack`, `purchase`, and the 10 combo chimes `chime_c5`…`chime_a6` (S25) | **Original, generated** by `tool/audio/synth.mjs` from `tool/audio/recipes/*.json` (additive / FM synthesis, seeded noise, generated reverb; no samples or third-party audio). Reproducible: `cd tool; node audio/synth.mjs --check` | Original work of this project (no third-party rights) | `assets/audio/sfx/*.wav` |
