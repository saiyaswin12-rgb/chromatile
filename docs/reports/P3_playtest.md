# Phase 3 play-test (S18)

Automated play-test (BUILD_PLAN §0.6, S18 step 3), frame profile (step 4) and the feel checklist (step 5), 2026-11-20. This shows the game is **stable and accurate**. It does not show the game is fun: that is GATE-S18.

## 1. Automated play-test (real drag gestures)

`integration_test/playtest_test.dart`, profile build on the `chromatile_pixel` emulator:

```powershell
flutter build apk --profile -t integration_test/playtest_test.dart
flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/playtest_test.dart --use-application-binary=build/app/outputs/flutter-apk/app-profile.apk -d emulator-5554
```

The heuristic bot plays 20 seeded Classic runs (seeds 1800–1819). Each run plays up to 30 placements as **real pointer gestures**: down on the tray slot, 12 moves along a slightly bowed path, wait for the snap, then up. The rest of the run is played directly, so every run reaches game over, the game-over sequence and a **real tap on Replay** (D048).

| Check | Result |
|---|---|
| Runs | **20 / 20 passed**, 13 min 35 s |
| Placements | 2,093 (589 by real drag) |
| Every drag snapped onto the bot's target cell and the state after the drop equals the headless engine's | ✅ 589 / 589 |
| Every run's final state equals a headless replay of its moves from the same seed | ✅ 20 / 20 |
| Exceptions | none |
| Game over → results card → Replay starts turn 0 | ✅ 20 / 20 |
| Peak live particles | 400 (the §4.9 cap; the oldest are recycled in the biggest clears) |

| Run | Seed | Placements | Score | Lines |
|---|---|---|---|---|
| 0 | 1800 | 44 | 5,143 | 9 |
| 1 | 1801 | 143 | 23,681 | 39 |
| 2 | 1802 | 83 | 9,918 | 19 |
| 3 | 1803 | 40 | 3,287 | 7 |
| 4 | 1804 | 64 | 6,114 | 18 |
| 5 | 1805 | 53 | 6,786 | 13 |
| 6 | 1806 | 80 | 7,450 | 21 |
| 7 | 1807 | 274 | 31,558 | 72 |
| 8 | 1808 | 209 | 24,564 | 53 |
| 9 | 1809 | 146 | 17,368 | 34 |
| 10 | 1810 | 80 | 9,132 | 16 |
| 11 | 1811 | 89 | 13,160 | 18 |
| 12 | 1812 | 149 | 22,214 | 37 |
| 13 | 1813 | 136 | 22,552 | 31 |
| 14 | 1814 | 19 | 693 | 2 |
| 15 | 1815 | 127 | 14,564 | 33 |
| 16 | 1816 | 53 | 4,840 | 9 |
| 17 | 1817 | 140 | 18,021 | 28 |
| 18 | 1818 | 130 | 13,222 | 30 |
| 19 | 1819 | 34 | 2,568 | 7 |

Median 86 placements (the P1 simulation's heuristic median is 82).

**Getting it to run** (logged so the next session doesn't repeat it):
- The emulator's quick-boot snapshot had a broken system state: every app start ended in "failed to attach … start timeout". A cold boot (`-no-snapshot-load`) fixed it (CLAUDE.md "Emulator gotchas").
- A debug build is too slow on this emulator (28 s main-thread stalls, an ANR dump). The play-test runs in **profile** mode, built from the test file itself (`-t`) and driven with `flutter drive --use-application-binary`.
- `traceAction` needs `flutter drive --no-dds` on this setup.
- Memory is tight (7.7 GB). The emulator is stopped during Gradle builds.

## 2. Frame times (§4.9, §0.7 rule 5)

**Emulator, profile build** (`integration_test/perf_test.dart`, `flutter drive --profile --no-dds`, 30 s while the bot plays a move every 450 ms: 59 moves, 14 clears, game over and Replay). Measured before the warm-up below:

| | avg | p90 | p95 | p99 | worst |
|---|---|---|---|---|---|
| UI (build) | 27.3 ms | 41.9 | 43.6 | 46.1 | 47.5 |
| Raster | 17.9 ms | 29.5 | 32.1 | 34.0 | 35.0 |

This emulator's own overhead dominates: S08 measured a **plain gradient** at raster 18.0 avg / 24.5 p90 (D037), and our raster is in the same range. The UI times include the integration-test binding. Per §0.7 rule 5 the budget is judged on the web profile build.

**Web profile build** (`play_bench` scene, `bench_web.mjs`, Intel UHD 620, GPU raster, 1080×2400, 2 s warm-up, then live play with clears, gems, bursts, deals and the Prism Piece):

| | build avg / p95 / max | raster avg / p95 / max | frames over 16.6 ms |
|---|---|---|---|
| Before the fix (44 moves) | 7.3 / 10.6 / 19.2 ms | 3.5 / 6.5 / 66.4 ms | 7 / 1,183 |
| **After the fix** (first 25 moves, 12.5 s) | **7.3 / 11.1 / 16.5 ms** | **3.1 / 6.1 / 46.7 ms** | **1 / 692** |
| During clears, after the fix | 7.6 / 11.0 / 14.3 ms | 3.3 / 7.0 / 16.2 ms | **0 / 231** |

**Fix (D048):** the slow frames were the *first* use of each drawing path. They came at the first squash, the first deal, the first Gem, the first clear with a burst, and the first Prism Piece in the tray. `VfxWarmUp` (`lib/game/vfx/vfx_warm_up.dart`) now draws all of them once, off-screen, while the game loads. It covers a real 2-line purity-7 clear, every floating-text size, NEW BEST, the game-over grey, and a board with squashing blocks, gems, ice and stone, plus a tray with a popping-in piece and the Prism Piece.

**Remaining (known issue):** the first placement of a session still costs one 47 ms raster frame after a ~0.3 s gap. A third attempt, drawing the warm-up on the visible surface under the sky, made no measurable difference and was removed. This hit the §0.5 cap and goes to the S24 performance pass.

Two later bench runs were cut short when Chrome throttled the visible benchmark window to 1 fps (1,016 ms frame gaps from 14.5 s, while the window was covered). Only the unthrottled window is reported.

## 3. Feel checklist (motion strips, §4)

Strips: `docs/screenshots/P3/strips/` — `drag_preview_strip.png` (pickup, drag, snap), `drop_squash_strip.png` (drop, squash, deal), `line_clear_strip.png` (clear), `game_over_results_strip.png` (game over).

| Moment | Spec (§4) | What the strip shows | Timing | Reads clearly | Nothing jarring |
|---|---|---|---|---|---|
| Pickup | 0.62 → 1.0 in 90 ms, shadow grows, light haptic | The piece grows from tray size by 90 ms and lifts with its shadow | ✅ | ✅ | ✅ |
| Drag | Critically damped spring (900 / 60), 1.6 cells above the finger | It trails the finger smoothly, with no overshoot, and stays above the thumb | ✅ | ✅ | ✅ |
| Snap | Ghost within 0.5 cell, 60 ms fade; line preview | Ghost and line preview fade in as the piece settles (~410 ms in the scripted path) | ✅ | ✅ | ✅ |
| Drop | 120 ms `easeOutBack`, then squash 1 → 0.88 → 1.06 → 1 over 160 ms, 12 ms ripple | Landing is short when released on the snap (the piece is already there); squash is visible at 150–250 ms | ✅ | ✅ (subtle at thumbnail size) | ✅ |
| Tray deal | 70 ms stagger, 0 → 0.62 `elasticOut`, 380 ms | Slots pop in left to right at 150 / 200–250 / 300 ms | ✅ | ✅ | ✅ |
| Line clear | 18 ms outward stagger, flash, scale 1.18 + ±6°, fade, shards, beam, shake | Clear spreads from the drop corner; two colored beams; shards fall below the board; text "+601 7/8 7/8" rises | ✅ | ✅ | ✅ |
| Score | Count-up `min(600, 120 + Δ/4)`, digit ticks; floating text 60 px / 700 ms | HUD counts 2,172 → 2,741 over the clear; the floating text is readable over its dark backdrop | ✅ | ✅ | ✅ |
| Game over | Desaturate 600 ms, fall row by row (40 ms), spring card | Grey by 600 ms, rows fall bottom-up, card springs up ~1.3 s later and counts the score | ✅ | ✅ | ✅ (total ~2.6 s to the settled card; Replay is tappable as soon as the card shows) |

**Issues found and fixed in S18:** the first-use frame spikes (above). No motion issue needed a change.

**For the human gate:** the scripted strips can't judge *weight*: whether the squash is too subtle, the spring too soft, or the 2.6 s game-over too long when it happens 20 times. Those are GATE-S18's questions.
