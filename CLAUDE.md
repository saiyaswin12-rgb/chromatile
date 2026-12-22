**Before doing anything: read BUILD_PLAN.md §0, PROGRESS.md and DECISIONS.md, then your session block in SESSIONS.md.**

# Chromatile — Claude Code guide

- `BUILD_PLAN.md` = the spec (WHAT). `SESSIONS.md` = the execution plan (HOW/WHEN). Both are locked under BUILD_PLAN §0.
- Memory files: `PROGRESS.md`, `DECISIONS.md`, `USER_ACTIONS.md`, `FEEDBACK.md`, `ASSETS_LICENSES.md`. The files are the memory — re-read them after any context compaction.
- Autonomous mode (§0.5): never ask the user; use §0.6 defaults and the §0.5 decision policy, log choices in DECISIONS.md as `auto`. Stop only at human gates (after S13, S18, S24, S27, S32) or §0.5 hard stops.

## Environment (Windows 11, PowerShell; BUILD_PLAN §0.7)
If a tool is not found, reload PATH/env in the shell first:
```powershell
$env:Path = [Environment]::GetEnvironmentVariable('Path','User') + ';' + [Environment]::GetEnvironmentVariable('Path','Machine')
foreach ($v in 'JAVA_HOME','ANDROID_HOME','ANDROID_SDK_ROOT','ANDROID_AVD_HOME','PUB_CACHE','GRADLE_USER_HOME','PLAYWRIGHT_BROWSERS_PATH','npm_config_cache') { Set-Item "env:$v" ([Environment]::GetEnvironmentVariable($v,'User')) }
```
- Always use the SDK adb: `D:\dev\android-sdk\platform-tools\adb.exe`.
- Never run two heavy jobs at once (Gradle build / emulator boot / web release build). After Android builds: `cd android; .\gradlew --stop`.
- Never put caches or builds on C:.

## Commands
| Task | Command |
|---|---|
| Run web (main iteration target) | `flutter run -d chrome` (no scene: the Classic game screen; drag pieces from the tray) |
| Boot emulator | `Start-Process D:\dev\android-sdk\emulator\emulator.exe -ArgumentList '-avd','chromatile_pixel','-no-boot-anim','-gpu','host' -WindowStyle Hidden`, then poll `adb shell getprop sys.boot_completed` (≈45 s) and wait until `adb shell uptime` load < 6. (In S01, `flutter emulators --launch chromatile_pixel` returned without leaving an emulator running in the non-interactive shell; use the direct command.) |
| Run Android | `flutter run -d emulator-5554` |
| Stop emulator | `D:\dev\android-sdk\platform-tools\adb.exe emu kill` |
| Test | `flutter test` |
| Analyze | `flutter analyze` (must be 0 issues) |
| Capture screenshots (§9.2) | `cd tool; npm run capture -- --phase P2 [--scenes a,b_t120] [--build]` → `docs/screenshots/<phase>/` (`<scene>.png` 1080×2400, `_small`, `_deut`, `contact_<phase>.png`). Scene lists: `tool/screenshots/scenes.json`. Motion strips (§9.4): `--strips scene:startMs:stepMs:count,…` → `docs/screenshots/<phase>/strips/<scene>_strip.png`. `--build` runs `flutter build web --release --no-web-resources-cdn` (~2.5 min). Open one scene by hand: `flutter run -d chrome`, then add `?scene=<id>&t=<ms>` to the page URL; Android: `flutter run -d emulator-5554 --dart-define=SCENE=<id> --dart-define=T=<ms>`. Widget tests that measure text call `loadRealFonts()` (`test/ui/real_fonts.dart`) |
| Rng web determinism check | `dart compile js -o build/rng_web_check.js tool/rng_web_check.dart; node build/rng_web_check.js` (`flutter test --platform chrome` stalls on a CanvasKit fetch here) |
| Game determinism check, VM + web (P1.9) | `dart run tool/determinism_web_check.dart`, then `dart compile js -O2 -o build/determinism_web_check.js tool/determinism_web_check.dart; node build/determinism_web_check.js` (~1 min). After an intended rule/generator/bot change: `dart run tool/determinism_web_check.dart record`, paste into `test/core/bot/determinism_hashes.dart`, log it in DECISIONS |
| Sample game logs | `dart run tool/sample_logs.dart` → `docs/reports/P1_sample_logs.md` |
| Generate audio (S25–S26) | `cd tool; npm run synth` (~1.5 min, several processes) → `assets/audio/sfx/*.wav` (−12 LUFS momentary max, ≤ −1 dBTP), `assets/audio/music/*.ogg` (−16 LUFS, seamless loops) + `docs/reports/P5_sfx_list.md`, `P5_loudness.md`, `P5_sfx_preview.html`; `--sfx` / `--music` / `--only fuse`; reproducibility + seam checks: `node audio/synth.mjs --check`; spectrograms: `--spectro` → `build/audio/spectro/`, seam excerpts in `build/audio/seam/`; measure any file: `node audio/loudness.mjs <files>`. Recipes: `tool/audio/recipes/*.json`, loops `tool/audio/music/*.json` |
| Audio checks (S27) | Mix headroom: `flutter test test/audio/chain_mix_test.dart --dart-define=MIX_REPORT=true`, then `cd tool; npm run mix` → `docs/reports/P5_mix.md` (summed SFX ≤ −3 dBFS). Browser playback: `cd tool; node audio/web_audio_check.mjs` (~25 s, needs `build/web`). Listen: scene `sound_board`, or the pause button in a debug build (until S30). Event → sound: `lib/game/sound_map.dart` |
| Pacing report (S24b, D058) | `flutter test test/game/pacing_test.dart --dart-define=PACING_REPORT=true` prints the wait before the next drop per move kind (200 seeded bot runs) and the Prism Piece readiness; the test itself asserts the S24b targets (line clear ≤ 300 ms, Gem Burst ≤ 450, chain 3+ ≤ 700, Prism Piece ≤ 700) |
| Simulate rules (P1.10) | `dart run tool/simulate.dart [--bot greedy or heuristic] [--games N] [--color off] [--set key=value] [--label L]` → `build/sim/L.json` (10,000 heuristic games ≈ 5 min, 4 isolates); `--trace SEED` writes one game turn by turn. Tables: `dart run tool/sim_report.dart --on A --off B A=… B=…`; histogram: `node tool/sim_chart.mjs out.png label=summary.json …` |
| Profile build | `flutter run --profile` |
| Automated play-test (S18, real drags, 20 runs ≈ 14 min) | Emulator off: `flutter build apk --profile -t integration_test/playtest_test.dart`, copy the APK aside; boot the emulator; `flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/playtest_test.dart --use-application-binary=<apk> -d emulator-5554` (debug builds are too slow on this emulator: ANR) |
| Phase 4 play-test (S24, seeded Color Alchemy runs) | Seeds: `dart run tool/playtest_seeds.dart 2400 20 45` (re-pick after a generator/bot change and paste into `integration_test/playtest_p4_test.dart`). Run like the S18 play-test with `-t integration_test/playtest_p4_test.dart` (prebuilt APK in `build/s24/`). **Needs mains power**: on battery the CPU throttles to ~800 MHz and the emulator drops to ~1 fps (D056) |
| Reference drift check | Capture into a phase folder (`--phase P4_ref`, list in `scenes.json`), then `cd tool; node screenshots/compare.mjs --ref ../docs/screenshots/reference --cur ../docs/screenshots/P4_ref --out <dir>` (mean diff, % pixels > 24 levels, triptychs) |
| Frame profile (emulator) | Same pattern with `-t integration_test/perf_test.dart` and `flutter drive --profile --no-dds --driver=test_driver/perf_driver.dart …` → `build/play_timeline.timeline_summary.json` + `.extra.json` (p95). Web: `flutter build web --profile --no-web-resources-cdn; cd tool; node screenshots/bench_web.mjs --scene play_bench --last CLEAR_BENCH` (keep the Chromium window uncovered, or Chrome throttles it to 1 fps). Gem Burst chain: `--scene chain_bench --last DISTORT_BENCH`; chain + Prism Clear + streak fire: `--scene storm_bench --last STORM_DISTORT_BENCH [--t 1|2]` (1 = no fire, 2 = no Prism) (Android: `flutter build apk --profile --dart-define=SCENE=chain_bench`, read `_BENCH` lines from logcat) |
| Serve the web build for the user | `flutter build web --release --no-web-resources-cdn`, then `cd tool; npm run serve` → http://localhost:8080 |
| Frame-cost benchmark (web, GPU) | `flutter build web --profile --no-web-resources-cdn`, then `cd tool; node screenshots/bench_web.mjs [--scene sky_bench]` (opens a visible Chromium window ~30 s; prints the scene's `*_BENCH` lines). Android: `flutter build apk --profile --dart-define=SCENE=sky_bench`, install on the emulator, read `adb logcat -d` for the `_BENCH` lines (the emulator can't hold 60 fps even for a plain gradient: judge with §0.7 rule 5) |

## Architecture map (BUILD_PLAN §8.2)
```
lib/
  main.dart, app.dart
  core/       PURE DART ONLY (no flutter/flame/dart:ui/dart:io — enforced by test/arch/pure_core_test.dart)
    config/game_config.dart        ← every gameplay number (single source)
    model/  engine/  gen/  levels/  bot/
  game/       Flame: chromatile_game, board/tray components, drag_controller, vfx/
  theme/      tokens.dart (visual values), motion.dart (timings), typography.dart, skins/
  ui/         kit/ (glass UI, no Material visuals), screens/
  services/   save, store (IStoreService), ads (IAdService), analytics, audio, haptics, remote config,
              monetization_config.dart (ads & IAP values)
  debug/      scene_harness.dart (deterministic scenes for screenshots)
shaders/      *.frag
assets/       fonts/, audio/, levels/
tool/         simulate.dart, level_gen.dart, level_validate.dart, economy_sim.dart, screenshots/, audio/
test/         core/, game/, ui/, spec/spec_conformance_test.dart, arch/pure_core_test.dart
docs/         screenshots/<phase>/, reports/<phase>.md
```

## Conventions
- Spec values live in exactly one place each: `game_config.dart`, `tokens.dart`, `motion.dart`, `monetization_config.dart`; `test/spec/spec_conformance_test.dart` asserts them against BUILD_PLAN.
- Use the glossary names in BUILD_PLAN §8.3 exactly (`BoardState`, `Cell`, `PieceShape`, `GameEngine`, `ResolutionResult`, `GameEvent`, `Rng`, `Tokens`, `Motion`, `SceneHarness`, …). No synonyms.
- `GameState` is immutable; `GameEngine.place(state, slot, row, col)` → `(newState, ResolutionResult)`. Same seed + same moves ⇒ identical event log.
- No placeholder visuals from Phase 2 on; no default Material look on screen (§3.9).
- Visual work passes the §9 protocol (capture, view, score) before it is done.
- No secrets in git (keystores, key.properties, real ad/IAP IDs, Firebase configs).
- Commit at the end of every session: `S<NN>: <summary>`. Never push.

## Emulator gotchas (found in S02)
- `adb emu kill` **saves the current state to the `default_boot` snapshot**. If the guest's system_server has died (`adb shell service check activity` → "not found", launcher-only screen, apps never start), a quick boot restores the broken state: cold-boot once with `-no-snapshot-load`, let it settle, then `adb emu kill` saves a healthy snapshot.
- Take screenshots from PowerShell with `cmd /c "D:\dev\android-sdk\platform-tools\adb.exe exec-out screencap -p > out.png"`. In Git Bash, `exec-out` redirection hung.
- S18: if **every** app start logs "failed to attach … start timeout" (`adb logcat -d | Select-String "failed to attach"`), the snapshot is broken the same way: cold-boot with `-no-snapshot-load`. With 7.7 GB RAM, stop the emulator during Gradle builds (`adb emu kill` keeps a healthy state for the next quick boot).
- S20: if every `screencap` (even of the home screen) is the same ~10 KB **all-white** PNG, the display state is broken: cold-boot with `-no-snapshot-load` (~8 min until load < 6).
- The Gem Burst ripple runs as `ImageFilter.shader` on Impeller and a frozen-scene-only `toImageSync` path on web (`lib/game/vfx/ripple.dart`, D051). Shader image filters need **no** OpenGLES y-flip here, despite Flutter's docs.
- After `am start`, wait until `dumpsys window | Select-String mCurrentFocus` shows `chromatile` before capturing. Check `adb logcat -d | Select-String AndroidRuntime` for crashes.
