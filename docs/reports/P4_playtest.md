# Phase 4 play-test (S24)

Automated play-test (BUILD_PLAN §0.6, S24 step 5), the combined-VFX frame profile (step 3) and the VFX self-evaluation, 2026-11-28. **The device run could not be completed in this session** (§3 below): the laptop ran on battery the whole time with the CPU throttled to 798 of 1,896 MHz, and the emulator managed about one frame per second. Both device steps are ⚠️ and are retried first, on mains power, when the next session starts.

## 1. The Phase 4 play-test (real drag gestures)

`integration_test/playtest_p4_test.dart` extends the S18 play-test to the Color Alchemy mechanics:

```powershell
# emulator off
flutter build apk --profile -t integration_test/playtest_p4_test.dart
Copy-Item build\app\outputs\flutter-apk\app-profile.apk build\s24\playtest4-profile.apk
# boot the emulator, wait until load < 6
flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/playtest_p4_test.dart --use-application-binary=build/s24/playtest4-profile.apk -d emulator-5554
```

**Seeded scenarios.** `tool/playtest_seeds.dart` (shared logic in `integration_test/p4_scenarios.dart`) plays the heuristic bot headless and keeps the first 20 seeds from 2,400 up whose run shows **all four** moments within its first 45 moves, which are the moves played by real drags: a **Prism Clear**, a **Gem Burst chain** (depth ≥ 2), a **Prism Piece** placement and a **streak of 4 or more**. 20 of 530 seeds qualify (with the S24 tier table):

| Seed | Prism Clear | Chain ≥ 2 | Prism Piece | Streak ≥ 4 | All by move |
|---|---|---|---|---|---|
| 2409 | 40 | 13 | 24 | 40 | 40 |
| 2436 | 3 | 13 | 11 | 31 | 31 |
| 2456 | 18 | 18 | 21 | 34 | 34 |
| 2467 | 33 | 17 | 20 | 17 | 33 |
| 2469 | 13 | 21 | 16 | 24 | 24 |
| 2499 | 8 | 10 | 29 | 25 | 29 |
| 2540 | 6 | 19 | 21 | 16 | 21 |
| 2557 | 9 | 9 | 23 | 11 | 23 |
| 2584 | 13 | 33 | 21 | 15 | 33 |
| 2619 | 30 | 18 | 31 | 40 | 40 |
| 2667 | 24 | 20 | 21 | 12 | 24 |
| 2670 | 18 | 9 | 22 | 29 | 29 |
| 2770 | 39 | 7 | 25 | 23 | 39 |
| 2774 | 4 | 12 | 25 | 26 | 26 |
| 2792 | 12 | 8 | 15 | 34 | 34 |
| 2840 | 44 | 19 | 28 | 15 | 44 |
| 2859 | 36 | 10 | 36 | 32 | 36 |
| 2896 | 34 | 17 | 12 | 29 | 34 |
| 2925 | 18 | 7 | 22 | 36 | 36 |
| 2929 | 42 | 9 | 29 | 27 | 42 |

**Assertions per run.** These are the S18 ones: every drag snaps onto the bot's target and the state after the drop equals the headless engine's; the run's final state equals a headless replay of its moves; there are no exceptions; game over leads to the results card, and a real tap on Replay starts turn 0 (with seed + 1, after which the test re-seeds to the next scenario). The new ones:
- Every moment happens during a real drag, and the game plays its effect:
  - Prism Clear: a hitstop cue and the PRISM text.
  - Chain: a burst wave at depth ≥ 2.
  - Prism Piece: the recolor wave, plus the arrival animation whenever the Prism Piece is dealt.
  - Streak 4+: the ember rim fire actually lights.
- Each moment is then left to play out for 1.5 s while frame timings are recorded for the whole test. The test prints per-run worst frames and the total p50/p95/p99 frame times.

**Result this session: ⚠️ not run to completion.** The first attempt failed at run 0, move 0: `timed out waiting for run 0 (seed 2409) move 0: snap onto (0, 0)`, 12 s after launch. To rule out a logic error, the same three opening drags of seed 2409 (`l4_h` → (0, 0), `l4_c` → (0, 3), `i5V` → (3, 4)) were replayed as real pointer gestures in a VM widget test. Each one snapped onto its target and landed. The cause is the host: at about one frame per second, the spring cannot settle within the 5 s snap wait, and 20 runs × 45 drags at this rate would take hours on a battery with ~50 minutes left. **Retry:** the first action of the next session start, on mains power (PROGRESS.md).

## 2. Frame profile: chain + Prism Clear + streak fire at once (step 3)

New live scene `storm_bench` (`ChainBenchScene.storm`, `stormState`). The S20 chain board has row 6 made orchid, so the drop completes a **Prism line through the orchid Gem**. That starts the **depth-3 chain** (orchid → verdant → tide) at **streak 4 → 5**, with the ember fire burning. It replays 8 times and prints `STORM_BENCH` / `STORM_DISTORT_BENCH`. Variants for splitting the cost (`t`): `t=1` starts at streak 0 (no fire), `t=2` breaks the Prism line (no Prism Clear). The unit test `storm_bench preset` checks the move: 1 Prism line, chain depth 3, streak 5.

**Web profile build** (`flutter build web --profile --no-web-resources-cdn`, `node screenshots/bench_web.mjs --scene storm_bench --last STORM_DISTORT_BENCH [--t N]`), all four runs back to back under the same conditions:

| Scene | Build avg / p95 | Raster avg / p95 | Frames over 16.6 ms | Interval avg / p95 |
|---|---|---|---|---|
| `chain_bench` (S20 chain alone) | 14.2 / 23.7 ms | 12.8 / 18.8 ms | 140 / 581 | 29.7 / 41.8 ms |
| `storm_bench` (all three) | 13.3 / 26.5 ms | 16.0 / 41.7 ms | 139 / 562 | 31.4 / 62.6 ms |
| `storm_bench t=1` (no fire) | 13.3 / 24.1 ms | 14.5 / 31.6 ms | 137 / 589 | 29.9 / 62.5 ms |
| `storm_bench t=2` (no Prism) | 12.9 / 24.4 ms | 14.4 / 31.9 ms | 127 / 589 | 29.5 / 62.2 ms |

**These numbers don't judge the §4.9 budget.** The same `chain_bench` gave **6 / 1,017** slow frames in S20 (interval 16.9 ms) on mains power; on battery it gives 140 / 581 (interval 29.7 ms). The machine is about 1.8× slower, so every row is over budget for that reason alone. The comparison that still holds is **relative**:
- The full storm adds about **+3 ms raster on average** and **+23 ms raster at p95** over the chain alone.
- The fire and the Prism Clear each account for about half of the p95 increase.
- Build time (Dart) doesn't change, so the extra cost is on the GPU side: the fire band, the spectral beam and the additive shards over the chain.

Scaled to the S20 conditions, the storm's raster p95 would be about 7.4 × 41.7 / 18.8 ≈ 16 ms, at the edge of the budget. **This must be measured on mains power** before P4.7 can be called confirmed.

**Emulator** (profile APK `--dart-define=SCENE=storm_bench`, logcat), two runs:

| Run | Build avg / p95 / max | Raster avg / p95 / max | Frames in the 8 storms |
|---|---|---|---|
| 1 | 61 / 137 / 853 ms | 349 / 1,382 / 1,934 ms | 48 |
| 2 | 88 / 324 / 799 ms | 567 / 2,902 / **4,396** ms | 30 |

**Worst frame recorded: 4.4 s of raster** (run 2), with the host at 798 MHz on 18% battery. In S20, on mains power, the chain alone had a raster average of 42 ms and p95 of 88 ms on this emulator. These runs mostly measure the throttled host. **Step 3 is ⚠️:** re-run both benches on mains power at the next session start (`build/s24/storm-profile.apk` is kept; on the web, run the four rows above).

## 3. Why the device steps are ⚠️

| When | Battery | CPU clock | Evidence |
|---|---|---|---|
| Web benches, 00:55 | 29%, discharging | — | `chain_bench` 140 / 581 slow frames vs 6 / 1,017 in S20 |
| Emulator storm bench, 01:24 | 18%, discharging | 798 / 1,896 MHz | Raster average 349–567 ms |
| Play-test, 01:35 | 17%, ~51 min left | — | ~1 fps; snap wait (5 s) timed out on the first drag |

Nothing in the session can change the power source, and §0.5 forbids weakening the test (a 60 s snap wait would let a broken snap hang instead of fail). The steps are marked ⚠️, with the retry as the next start ritual's first action (SESSIONS "How each session runs" 5).

### S24b retry (step 5, 2026-12-04): ⚠️ again, host on battery
S24b changed the timings these checks measure (D058), so the retry was moved after the pacing pass (D057). At step 5 the host was on battery once more:

| When | Battery | CPU clock | Evidence |
|---|---|---|---|
| 2026-11-28 15:53 | — | — | Kernel-Power 105 (power source change) in the middle of the storm round 2 web bench; that round is invalid |
| 2026-12-04 11:07 | 96%, discharging (`Win32_Battery` BatteryStatus 1; `BatteryStatus` PowerOnline False, 11.9 W) | 798 / 1,896 MHz | Kernel-Power 105 at 10:54, 13 min before step 5; `flutter analyze` took 333 s |

What was measured on mains power before the host went on battery (2026-11-28, web profile, same host; `PROGRESS.md`):

| Bench | Frames over 16.6 ms | Raster p95 |
|---|---|---|
| Chain, S24 pacing | 7 / 1,009 | 7.8 ms |
| **Chain, S24b + cheaper callout** (2 runs) | **8 / 752, 11 / 826** (all but 1–2 at the chain's first use) | **10.1, 10.4 ms** |
| Storm, S24 pacing | 55–68 / ~900 | 16.7–17.6 ms |
| Storm, S24b + cheaper callout | 74 / 756 (≈ 9 per storm, in the three burst freezes) | 21.0 ms |

The chain alone is in budget. The storm is not yet: its slow frames come from what it adds over the chain (PRISM ×4 text, rainbow shards, fire rim, badge). Since that run the PRISM ×4 text lost its two blurred shadows for the chain callout's dark under-stroke; that change is not measured yet. Next candidates if the storm is still over the S24 level: the badge number's two blurred shadows and the COMBO label's blur. **The emulator storm bench and the seeded P4 play-test (20 runs) were not run**; both, and the storm web re-bench, are the first action of the next session start on mains power (D059). The play-test seeds stay valid: S24b changed timings only, not the rules, the generator or the bot.

## 4. VFX intensity and readability (motion strips, self-evaluation)

Strips: `docs/screenshots/P4/strips/` (recaptured in S24).

| Moment | Strip | Intensity | Readable from one still in < 1 s? | Notes |
|---|---|---|---|---|
| Gem Fusion | `gem_fusion_strip.png` | Light: a flash, a ring and 10 sparks | ✅ The faceted crystal has a silhouette unlike any block, even on the contact sheet | The 6% slide is subtle (as specified) |
| Prism Clear | `prism_clear_strip.png` | Strong but short: 70 ms freeze, beam over 260 ms | ✅ A rainbow beam along one row plus "PRISM ×4". It can't be mistaken for a normal clear (a white beam) | — |
| Gem Burst chain (depth 3) | `gem_burst_strip.png` | **The strongest moment in the game**: three waves at 0 / ≈300 / ≈600 ms, beams, ripple, 400 particles | ✅ Each wave is centred on a visible crystal. Between ~360 and ~660 ms the board is mostly light and shards, and it reads again by ~840 ms | Intense by design for a 3-depth chain (34% of heuristic runs reach depth 3). Whether it feels "automatic" or slow is GATE-S24 (c)/(d) |
| Prism Meter charge → Prism Piece | `meter_charge_strip.png` | Calm: sparks, facet fill, discharge, arrival | ✅ The lit facets and the rainbow crystal in the tray are unique shapes | One continuous sequence, 200–1,825 ms |
| Prism Piece recolor | `prism_recolor_strip.png` | Light | ✅ The wave of one color along the row | — |
| Pristine | `pristine_strip.png` | Celebratory: gold flash, shockwave, lettering | ✅ | Rare (0.9 per heuristic run) |
| Streak 5 / punch / break | `combo_streak5_strip.png`, `combo_punch5_strip.png`, `streak_break_strip.png` | Fire around the slab from streak 4. It doesn't cover the wells | ✅ The ×N badge and the ring of fire | The break is quiet (cooling, falling pieces) and not a punishment |

**Recognising a *setup* (before it pays off):**
- A formed **Gem** is recognised instantly.
- A **Gem setup** (three of a 2×2 in one color) and a **Prism setup** (seven of a row in one color) read only as runs of one color. Nothing on the board marks them before the drop. The drag preview shows the lines a drop would complete (S15), but not their purity.

The "7/8" tag after a near miss is the only thing that teaches the Prism rule. That is the point of GATE-S24 question (a). It is not changed here: the spec has no setup highlight. If the gate finds the rules opaque, a purity hint in the line preview is the obvious candidate.

## 5. Self-evaluated feel checklist (Phase 4)

| Check | Result |
|---|---|
| Every Color Alchemy event has its own look (fusion, Prism, burst, meter, Prism Piece, Pristine, streak) | ✅ (contact sheet `docs/screenshots/P4/contact_P4.png`) |
| Effects stay above the particles and keep the board readable after ≤ 1 s | ✅ (strips) |
| Freeze-frames are short: Prism 70 ms, burst waves 90/120/150 ms (capped at 180 ms). **S24b (D058):** Prism 50 ms, burst waves 50/60/70/80 ms (capped at 90 ms) | ✅ (S19/S20 tests, `pacing_test.dart`) |
| Input lock never longer than the effect (§8.4) | ✅ (S16/S20 tests); real-gesture proof on the device ⚠️ (section 1) |
| Frame budget during a chain + Prism + fire | ⚠️ (section 2: relative cost known, absolute number needs mains power) |
