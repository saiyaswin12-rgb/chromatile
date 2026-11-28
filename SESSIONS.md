# Chromatile — Session Plan (S01–S54, plus S06b and S24b)

> This file is the **execution plan**. `BUILD_PLAN.md` is the **spec**, and both are locked under the BUILD_PLAN §0 rules.
> **Session blocks run strictly in order, and each is completed (end ritual and commit) before the next begins.** Never merge, skip or reorder steps.
> **Autonomous mode (BUILD_PLAN §0.5):** never stop to ask the user anything. The only planned pauses are the five **human gates** after S13, S18, S24, S27 and S32 (BUILD_PLAN §0.5). Use the BUILD_PLAN §0.6 defaults and the §0.5 decision policy. User-only work goes to USER_ACTIONS.md as ⏸ deferred, which never blocks progress. In "run Phase N" or "run all remaining phases" mode, finish each block and go straight into the next block's start ritual.

---

## How each session runs

1. **Start ritual** (BUILD_PLAN §0.2): read CLAUDE.md, BUILD_PLAN §0, PROGRESS.md, DECISIONS.md, FEEDBACK.md and USER_ACTIONS.md. Process new feedback first. Then find the current session ID in PROGRESS.md and read **only that session's block** here, plus the spec sections it lists under **Read**. If a USER_ACTIONS item that unblocks a ⏸ step has been ticked, finish that deferred step first.
2. **Announce in one line:** `Session S<NN> — <title>. Tasks: … Spec: …`
3. **Work through the Steps in order.** Each step is mandatory. If a step can't be done:
   - If only the user can do it: write a USER_ACTIONS item, mark the step ⏸ and continue.
   - If it's a technical failure: apply the §0.5 iteration caps, mark the step ⚠️ with the reason, and continue.
   - Never skip a step silently, and never stop to ask.
4. **Run the Verify list.**
5. **End ritual** (BUILD_PLAN §0.3), plus the **Handoff checklist**: copy every step number of this session into PROGRESS.md marked ✅ done / ⏸ deferred to the user (with the UA ID) / ⚠️ partial (with the reason). The session counts as complete when every step is ✅ or ⏸. A ⚠️ step gets one retry at the start of the next session before being logged as debt.
6. **Context limits:** if context runs low mid-session, commit at a clean checkpoint, write "Resume S<NN> at step X" in PROGRESS.md, and carry on after compaction by re-running the start ritual. Do not stop.
7. **⚙️ AUTO-DEFAULT** marks a session containing a decision that is normally the user's. Use the BUILD_PLAN §0.6 default, log it in DECISIONS.md as `auto`, and continue.
8. **🚦 HUMAN GATE** marks a session that ends at a gate (BUILD_PLAN §0.5). Finish every step and commit as usual. Then add the `GATE-S<NN>` item to USER_ACTIONS.md with exact steps and 3–5 specific questions, record it under "Open human gate" in PROGRESS.md, and **stop**, even in phase or all-phases mode. No later session starts until the user ticks the item or waives the gate in FEEDBACK.md. If a start ritual finds an open gate, it processes new feedback, does nothing else, and reports that the gate is waiting.
9. **Session order** is the order of the blocks in this file. `S06b` runs after S06 and before S07; `S24b` (inserted at GATE-S24, D057) runs after S24 and before S25.

**Session block legend:**
- **Tasks:** BUILD_PLAN §10 task IDs covered.
- **Read:** spec sections to read before starting.
- **Needs:** sessions that must be done first.
- **Creates / changes:** the main files touched.
- **Exit criteria:** what must be true at the end of the session.

---

## Phase 0 — Environment, Project & Memory Files

### S01 — Tool check & install, project creation, memory files ⚙️ AUTO-DEFAULT (tools, org, title)
**Tasks:** P0.1, P0.2, P0.4 · **Read:** BUILD_PLAN §0, §8.1, §8.2, §11 · **Needs:** —

**Steps:**
1. Run `flutter --version`, `flutter doctor -v`, `java -version`, `node -v`, `git --version` and `adb version`. Check for the Android SDK at `D:\dev\android-sdk` (§0.7).
2. **Verify the pre-installed toolchain** (BUILD_PLAN §0.7): load the user env vars and PATH into the session (§0.7 rule 6), then run `flutter config --jdk-dir D:\dev\jdk-17 --android-sdk D:\dev\android-sdk` and `flutter doctor -v`. Android toolchain, Chrome and Flutter must be ✓ (Android Studio and Visual Studio ✗ are expected and fine). Repair anything broken using the §0.6 "Missing tools" methods, at the same D:\dev locations. If an install needs admin rights or interaction you can't provide, add a USER_ACTIONS item and continue with the web target only. A hard stop happens only if Flutter itself can't run.
3. Use the §0.6 defaults: org `com.chromatilestudio`, title "Chromatile". Log both in DECISIONS.md (`auto`).
4. In the project folder (which already contains BUILD_PLAN.md and SESSIONS.md), run `flutter create --org com.chromatilestudio --project-name chromatile --platforms android,ios,web .` Check that BUILD_PLAN.md and SESSIONS.md are untouched.
5. `git init`, then write `.gitignore`: the Flutter defaults plus `android/key.properties`, `*.jks`, `*.keystore`, `lib/services/secrets/*.dart` (except `*.template.dart`), `google-services.json`, `GoogleService-Info.plist`, `tool/node_modules/` and `docs/screenshots/**/tmp/`.
6. Create `CLAUDE.md`. Its first line is: **"Before doing anything: read BUILD_PLAN.md §0, PROGRESS.md and DECISIONS.md, then your session block in SESSIONS.md."** Then add the command list (run web, run android, test, analyze, capture screenshots, simulate), the architecture map (BUILD_PLAN §8.2) and the glossary reference (§8.3).
7. Create `PROGRESS.md` from the BUILD_PLAN §11.1 template, with a **session checklist listing every block in this file, in file order: S01–S54 and S06b** (each with its title and task IDs) plus the full task-ID checklist.
8. Create `DECISIONS.md` (§11.2 template, with the S01 auto entries), `USER_ACTIONS.md` (§11.4), `FEEDBACK.md` (§11.5) and `ASSETS_LICENSES.md` (table: asset, source, license, path).
9. The Android emulator AVD `chromatile_pixel` **already exists** (§0.7). Recreate it only if it's missing (Pixel 7, image `system-images;android-36;google_apis;x86_64`, with the §0.7 rule 2 settings and the avdmanager quirk in rule 8). Boot it with `flutter emulators --launch chromatile_pixel` and confirm `flutter devices` lists it. If hardware acceleration is unavailable, add a USER_ACTIONS item (turn on virtualization in the BIOS / Windows Hypervisor Platform), and later sessions use web as the main target with emulator steps marked ⏸.
10. Make the first commit: `S01: project scaffold and memory files`.

**Exit criteria:** the Flutter project exists, all memory files exist, git is initialized, the toolchain is installed (or its gaps are logged in USER_ACTIONS), and the emulator boots (or is ⏸).

### S02 — Dependencies, lints, folder layout, test guards, tooling, smoke test
**Tasks:** P0.3, P0.5, P0.6, P0.7, P0.8 · **Read:** §8 · **Needs:** S01

**Steps:**
1. Add the dependencies: `flame`, `flame_audio`, `flutter_riverpod`, `shared_preferences`, `path_provider`, `in_app_purchase`, `google_mobile_ads`, `sensors_plus`, `share_plus`, `crypto`. Dev: `flutter_lints`, `test`. Firebase packages are added in S49, not now. Run `flutter pub get`.
2. Write `analysis_options.yaml` with the rules from P0.3, then fix every resulting warning. Apply the §0.7 Gradle memory settings to `android/gradle.properties`.
3. Create every folder from §8.2, each with a `README.md` (one line on its purpose) so they're tracked.
4. Write `test/arch/pure_core_test.dart`: it scans `lib/core/**/*.dart` and fails on any `package:flutter`, `package:flame`, `dart:ui` or `dart:io` import. Add a dummy core file and confirm the test passes.
5. Write a `test/spec/spec_conformance_test.dart` skeleton with groups `§2 gameplay`, `§3 tokens`, `§4 motion` and `§7 monetization`. Each holds a `skip:` placeholder naming the session that fills it (S05, S07, S07 and S45).
6. In `tool/`: `npm init -y`, `npm i -D playwright`, `npx playwright install chromium`. Add an npm script `capture` that points to the future `screenshots/capture.mjs`.
7. Replace `main.dart` with a minimal app: a full-screen `#0A0718` background and centered text "Chromatile" (the only placeholder allowed; it's replaced in S12/S28).
8. Run on Chrome (`flutter run -d chrome`) and on the emulator, and capture a manual screenshot of each into `docs/screenshots/P0/`.
9. Commit `S02: deps, lints, layout, guards, smoke test`.

**Verify:** `flutter analyze` reports 0 issues and `flutter test` is green (arch test passing).
**Exit criteria:** the app runs on both targets.

---

## Phase 1 — Core Rules Engine (pure Dart)

### S03 — Models, piece catalog, RNG
**Tasks:** P1.1, P1.2 · **Read:** §2.1, §2.2, §2.3, §2.8 (Rng only), §8.3, §8.4 · **Needs:** S02

**Steps:**
1. `chroma_color.dart`: the `ChromaColor` enum, in the exact order `ember, amber, verdant, tide, orchid` (the order is used for tie-breaks).
2. `cell.dart`: `CellKind` (6 values) and an immutable `Cell` (kind, color?, gemId?, placementId?), with const constructors and value equality.
3. `board_state.dart`: an immutable 8×8 board backed by a flat list of 64 cells, with `cellAt`, `withCells` (batch update), row and column iterators, `isEmpty`, `filledCount`, `colorCounts`, `toJson`/`fromJson` and a compact `toAscii` for debugging (e.g. `.` empty, `R/A/V/T/O` blocks, lowercase for gems, `I` ice, `S` stone, `s` cracked).
4. `piece_shape.dart`: `PieceShape` with an id, a cell offset list (normalized to a top-left origin), width, height and tier. Encode **every** shape from §2.3 as const data, including all orientations, plus a `rotatedCW` map for the Rotate power-up.
5. `piece.dart` (shape, color, `isPrism`) and `tray.dart` (3 nullable slots).
6. `gem.dart`: a `Gem` with an id, top-left (r, c) and color. Board cells reference `gemId`.
7. `rng.dart`: xorshift128+ seeded through splitmix64, with `nextInt(max)`, `nextDouble()`, `weightedIndex(List<double>)` and `state`/`fromState` serialization.
8. **Tests:** shape catalog (count per tier, no duplicate footprints, every orientation present, `rotatedCW` cycles back after 4 rotations), board JSON round-trip, ASCII rendering, Rng determinism (seed 42 always gives the same first 10 values, recorded as golden constants), and Rng state round-trip.
9. Commit.

**Exit criteria:** all models are immutable and tested. The shape counts match §2.3 exactly (listed in the handoff).

### S04 — GameEngine: resolution steps 1–7 (place, fusion, lines, clear, bursts)
**Tasks:** P1.3 (part 1) · **Read:** §2.4 (steps 1–7), §8.4 · **Needs:** S03

**Steps:**
1. `game_event.dart`: a sealed `GameEvent` hierarchy covering `Placed`, `Recolored`, `Fused`, `LinesCleared` (rows, cols, prismLines, each line's purity and dominant color, per-cell clear info including the stone→cracked transition), `GemBurst` (gemId, depth, cells), `Scored`, `StreakChanged`, `MeterChanged`, `Dealt` and `GameOver`.
2. `resolution_result.dart`: the ordered event list plus a summary.
3. `game_state.dart`: an immutable `GameState` (board, tray, score, best, streak, miss, meter, prismPending, rng state, gems map, turn counter, mode).
4. Implement steps 1–2 (validate and place) in `GameEngine.place`. Every placement stamps its cells with a new `placementId` (§2.1; preset cells use 0).
5. Step 4: Gem Fusion, with the scan order exactly as specified and the "at least 2 different placements" rule. Write an ASCII-board helper for tests.
6. Steps 5–6: line detection (full and Prism), then clearing with the ice and stone rules. A cell in both a full row and a full column is cleared once.
7. Step 7: Gem Burst BFS with depth, where each gem bursts once. Bursts also apply the ice and stone rules.
8. **Tests (≥ 30):** placement validation (out of bounds, overlap, every CellKind), a lone `o2`, `o3` or `rect2x3` never fuses, an `o2` beside a same-color cell from another placement does fuse, 3 preset cells plus 1 placed cell fuse, fusion scan order (3 overlapping candidates), purity of a full line (mixed colors, with a gem, with ice), fusion anywhere on the board (not only near the placed cells), fusion plus a line clear in the same turn bursting immediately, row and column clear overlap, Prism-line detection (a gem cell counts by its color; ice disqualifies), the stone→cracked→empty sequence, burst chains at depth 1, 2 and 3, and the cell-cleared-once rule.
9. Commit.

**Exit criteria:** steps 1–7 match §2.4 word for word, and each step has a comment tagged with its spec number.

### S05 — Scoring, streak, meter, Prism Piece, steps 8–12, GameConfig, Undo
**Tasks:** P1.3 (part 2), P1.4, P1.6 · **Read:** §2.4 (steps 3, 8–12), §2.5, §2.6, §2.7, §2.10 (undo) · **Needs:** S04

**Steps:**
1. `game_config.dart`: every number from §2 (score table, purity factors, burst values, pristine bonus, streak multipliers, miss limit, meter size and its three charge sources, Daily medal thresholds, tier weights per score band, mercy parameters, color-bias probability). Make it const by default and allow a `copyWith` override.
2. `score_calculator.dart`, exactly per §2.5, including the purity factor of each line, the 6+ line formula and integer flooring at the end.
3. `streak_tracker.dart` (§2.7) and `prism_meter.dart` (§2.4 step 10, with all three charge sources and the carry-over above 3).
4. Step 3: Prism recolor (§2.6) with the majority color, enum-order tie-break and the empty-row fallback to ember. Gems keep their color.
5. Steps 8–12 in the engine. The deal itself is stubbed with a simple deterministic generator until S06.
6. Undo: `GameEngine` keeps the previous `GameState` snapshot, and `undo()` restores it once. A chained undo is rejected.
7. Fill the `§2 gameplay` group of the spec conformance test: assert every `GameConfig` value against the §2 tables.
8. **Tests (≥ 25):** every row of the score table, every purity factor, a multi-line clear with different purities per line, a burst score with depth, Pristine, the streak multiplier using the post-update streak, the streak reset after 2 misses, meter overflow (2 Prism lines with the meter at 2), a meter charge from a burst turn, from a 3-line clear, and from all three sources in one turn, Prism Piece recolor ties, undo correctness and the undo-chain rejection.
9. Commit.

**Exit criteria:** a full turn resolves through all 12 steps, and the conformance §2 group is active and green.

### S06 — PieceGenerator, BotPlayer, determinism 
**Tasks:** P1.5, P1.7, P1.8 (top-up), P1.9 · **Read:** §2.8, §2.9 (Daily seed) · **Needs:** S05

**Steps:**
1. `piece_generator.dart`: tier weights by score band, uniform choice within a tier, color bias with +1 smoothing, the "not all 3 the same color" rule, the mercy rule with 20 re-rolls, the early-band "all 3 fit" rule with fallback, and Prism Piece injection into slot 3. It consumes only `Rng`.
2. Replace the S05 stub deal with `PieceGenerator`.
3. `bot_player.dart`: `greedy` (maximize the immediate score from the `ResolutionResult`, then tie-break by position) and `heuristic` (a weighted sum of immediate score, empty cells, isolated holes, pieces that still fit for a T3 probe set, same-color 2×2 near-completes that involve two placements, and the purity of near-complete lines). Expose its weights as config, and mark which ones are the **color weights** so S06b can switch them off.
4. **Generator tests:** the mercy rule is never violated over 5,000 deals on random boards, the early band always has 3 fitting pieces when possible, the color distribution is within the expected range, and the same seed gives the same deals.
5. **Determinism test (P1.9):** run 100 seeded heuristic-bot games and hash each event log, comparing against hashes recorded on the first run (stored as test constants).
6. Count the tests. If fewer than 70, add edge-case tests until there are at least 70.
7. Run 3 sample games and save a burst-chain turn's event log and ASCII boards to `docs/reports/P1_sample_logs.md`.
8. Commit. (The Phase 1 report is written in S06b.)

**Exit criteria:** P1.1–P1.9 are done and green.

### S06b — Rules simulation & rules gate ⚙️ AUTO-DEFAULT (rule tuning)
**Tasks:** P1.10 · **Read:** §2 (all), §10 (P1.10), §0.5 (auto-tuning) · **Needs:** S06

This session exists so that a weak core loop is found now, while changing a rule costs a few lines of pure Dart, and not after twelve sessions of visuals have been built on it. It is the only session allowed to change rules, not just numbers.

**Steps:**
1. `tool/simulate.dart`: run N seeded games per bot in a headless Dart isolate pool (at most 4 isolates on this machine), with CLI args for bot, games, config overrides, color weights on/off and output path.
2. Metrics, per P1.10: median and p90 placements, the score distribution (percentiles), the purity distribution of cleared lines, Prism lines per run, Prism Meter charges by source, Prism Pieces per run, Gems formed and burst per run, the share of score from each source, the max chain-depth histogram, game-over cause (no fit with 1, 2 or 3 pieces left), and the mercy re-roll rate.
3. Run 10,000 games per bot with the default config. Also run the heuristic bot with its color weights set to 0. Save `docs/reports/P1_rules_sim.md` with tables and a histogram PNG.
4. Compare the results with **every** P1.10 target, including "color must be strategy" (color-aware median score ≥ 25% above color-blind).
5. If a target is missed, sweep up to 6 parameter sets (§0.5 cap) and apply the best one: update `GameConfig`, the BUILD_PLAN §2 tables, the conformance test and DECISIONS.md (`auto`).
6. If a target is still missed, use the P1.10 rule levers in their listed order, one at a time, re-simulating after each, for at most 4 rule changes. Each rule change updates BUILD_PLAN §2, the engine, its tests, the conformance test and DECISIONS.md (`auto`). Rule changes alter the event logs, so regenerate the S06 determinism hashes and say so in the DECISIONS entry.
7. Read 3 sample games turn by turn as ASCII logs and confirm with your own eyes that: a Gem was built from two pieces, at least one line cleared at purity 6 or more, and a Prism Piece arrived. Add a short "what a typical run looks like" paragraph to the report.
8. Write the Phase 1 report at `docs/reports/P1.md` (§11.3), with the final rules, every target's before and after value, and any gap that remains.
9. Commit.

**Verify:** `flutter test` is green with the final rules, and the conformance §2 group matches BUILD_PLAN §2.
**Exit criteria:** every P1.10 target is met, or the closest result is applied with the gap recorded. All of Phase 1's Definition of Done is met.

---

## Phase 2 — Visual Foundation 🎨

### S07 — Design tokens, fonts, motion constants, scene harness & capture pipeline
**Tasks:** P2.1, P2.7 (skeleton), P2.8 · **Read:** §3.1, §3.2, §3.3, §3.8, §4 (constant values only), §9 · **Needs:** S06b

**Steps:**
1. `tokens.dart`: every color from §3.2 and §3.3, typed as a `ChromaSwatch {base, light, dark, glow}` per `ChromaColor`, plus the radius and spacing constants from §3 and §6.
2. `motion.dart`: every duration, curve, stagger, amplitude and spring constant from §4 as named constants.
3. Download **Unbounded** (600, 800) and **Outfit** (400, 600) from the official Google Fonts or GitHub OFL sources into `assets/fonts/`, register them in pubspec, and log them in ASSETS_LICENSES.md with the OFL license.
4. `typography.dart`: text styles plus a `FixedDigitText` widget/painter that lays each digit in a fixed-width cell.
5. Fill the conformance `§3 tokens` and `§4 motion` groups: assert every hex value and timing against the spec.
6. `scene_harness.dart`: parse `?scene=&t=` on web and `--dart-define=SCENE=…` / `--dart-define=T=…` on Android (for the §9.2 Android check), freeze a global `SceneClock` at `t`, and fix the seeds. Register the scene `tokens_swatch` (every color swatch plus a type specimen).
7. `tool/screenshots/capture.mjs`: start `flutter build web --release` (or use an existing build), serve it on a local port, and for each scene in a list capture 1080×2400 at DPR 3 and 360×800. Save to `docs/screenshots/<phase>/<scene>[_small].png`, then produce a deuteranopia-simulated copy (a canvas color-matrix pass on the captured image) and a `contact_<phase>.png` thumbnail grid.
8. Run the capture for `tokens_swatch`, **view the PNGs**, and confirm the colors and fonts render correctly.
9. Commit.

**Exit criteria:** the capture pipeline works end to end, tokens and motion are fully covered by the conformance test, and the fonts render.

### S08 — Living Sky background
**Tasks:** P2.2 · **Read:** §3.7, §4.9 · **Needs:** S07

**Steps:**
1. `shaders/sky.frag`: vertical gradient, 2 quiet fbm nebula layers (drift speeds as specified), the top-left `lampWarm` lamp haze with its slow flicker, and a hue tint uniform plus an intensity uniform (used later by Prism Clear and the streak).
2. Light motes, either in the shader or as a pooled component (whichever performs better; document the choice): 40–60 motes, 3 parallax depths, upward drift.
3. Optional accelerometer parallax (±6 px), easing in and off cleanly when no sensor exists (web).
4. Reduce-motion variant: a frozen nebula and half the motes.
5. `SkyComponent` for Flame plus a `SkyBackground` widget for Flutter screens, both sharing one shader instance.
6. Scenes `sky_default`, `sky_tint_orchid` and `sky_reduced`. Capture them and run the §9.3 self-review (Depth & light and Color harmony are the main criteria). Iterate until every score is ≥ 4 (max 3 iterations).
7. Measure the sky's frame cost in a profile build on web or the emulator and record it.
8. Commit.

**Exit criteria:** the sky scores ≥ 4 on every criterion, and its cost is recorded.

### S09 — Candied Glass block skin & SkinAtlas
**Tasks:** P2.3 · **Read:** §3.3, §3.4, §3.10 (interface only), §4.9 · **Needs:** S08

**Steps:**
1. `block_skin.dart`: the `BlockSkin` interface (id, `paintStaticLayers(canvas, size, ChromaSwatch, {glyph})`, an optional live overlay hook, and `paintGhost`).
2. `candy_glass.dart`: layers 0, 1, 2, 3, 4, 5 and 7 from §3.4, with exact proportions (0.22·s radius, 0.06·s shadow, and so on), and the **4 hand-blown variants** per color (uneven corners, air bubbles, internal swirl, specular changes), generated from a fixed seed so they are reproducible.
3. Colorblind glyph painters (▲ ● ◆ ≈ ★) as vector paths, embossed.
4. `skin_atlas.dart`: bake each `(skin, color, cellSize, glyphOn, variant)` into a `ui.Image` atlas once (sprites padded for the cast light), with the variant picked by the §3.4 hash, with cache invalidation when the cell size or skin changes. Log the bake time.
5. Scenes `skin_candyGlass` (all 5 colors at 3 sizes, glyphs off and on) and `blocks_on_sky`.
6. Run the §9.3 review: glass translucency, specular highlight readability, visible differences between neighbouring blocks, light agreeing with the top-left lamp, colored light on the surface below, and color separation in the deuteranopia copy. Iterate until every score is ≥ 4.
7. Commit.

**Exit criteria:** blocks look like lit, hand-blown glass (not flat, not identical) at every size, and all 5 colors are distinct even in the deuteranopia simulation.

### S10 — Live shaders: caustic shimmer, Gem crystal, Prism Piece dispersion
**Tasks:** P2.4 · **Read:** §3.4 (layer 6), §3.5 (Gem, Prism Piece) · **Needs:** S09

**Steps:**
1. `caustic.frag`: soft animated noise at 8%, a 6 s period, and a per-block phase offset. Include a low-power toggle.
2. The Gem crystal: 8 triangular facets in alternating shades as a painter, `gem_sweep.frag` (diagonal sweep every 2.4 s, offset per gem) and a halo pulse (25–45%, 1.6 s sine).
3. Prism Piece: `dispersion.frag` (rotating 5-band spectrum around a white core) plus orbiting sparkles. **It must be the most eye-catching object on screen.**
4. Scenes `gem_formed` (2 gems of different colors among blocks), `prism_piece_tray` and `caustic_closeup`. For animated items, capture a 12-frame motion strip as well.
5. Run the §9.3 and §9.4 reviews and iterate.
6. Measure shader cost with 8 gems and 64 blocks on screen.
7. Commit.

**Exit criteria:** gems clearly read as special 2×2 crystals, and the Prism Piece is the most eye-catching object on screen.

### S11 — Board slab, rim, wells, ice & stone, placement preview look
**Tasks:** P2.5 · **Read:** §3.5 (ice, stone, wells), §3.6 · **Needs:** S10

**Steps:**
1. The board slab: radius 28 dp, sheen, the worked surface (tool-mark scratches and the `lampWarm` wash from the top-left, §3.6), a rim light gradient (with an intensity parameter for the streak later) and the outer `bgGlow` halo.
2. Empty wells: recessed with an inner shadow, barely visible.
3. Ice (frosted, fractal cracks, breathing fog) and stone/cracked stone (basalt noise, gold cracks).
4. Placement preview visuals (static look only; the interaction comes in S15): ghost cells, a pulsing outline, the 120% line highlight and the 2×2 Gem hint outline.
5. Board layout math: width = screen − 2×18 dp (max 520 dp), with the cell size derived from the 4 dp gaps.
6. Scenes `board_empty`, `board_midgame` (all colors, 2 gems, 3 ice, 2 stone, 1 cracked) and `drag_preview_static`. Capture them at both sizes.
7. Run the §9.3 review. The layering must read clearly as sky, glow, slab, wells and blocks.
8. Commit.

**Exit criteria:** the board reads as a premium physical object, and every scene scores ≥ 4.

### S12 — UI kit
**Tasks:** P2.6 · **Read:** §3.8, §3.9, §6.1 · **Needs:** S11

**Steps:**
1. `GlassButton`: primary (gold) and secondary (glass) variants, the 3 dp press sink in 80 ms, the spring release, disabled state, and an icon-plus-label layout.
2. `GlassPanel` with backdrop blur, gradient border and inner highlight.
3. The `ChromaIcon` set with every icon from §6.1 as CustomPainter glyphs, sharing a consistent stroke and shading style.
4. `CoinCounter` (spinning coin, fixed-width digits, pulse on change), `GlassToggle` and `GlassSlider` (gem-shaped knobs).
5. Make sure no Material widget is visible: wrap the app in a custom theme, and turn off splash and highlight effects globally.
6. Scene `ui_kit_gallery` showing every component in every state. Capture it and run the §9.3 review against the §3.9 Never list.
7. Commit.

**Exit criteria:** the full kit passes the Never list with no default Material visuals.

### S13 — Phase 2 visual review & look lock 🚦 HUMAN GATE (GATE-S13)
**Tasks:** P2.7 (completion), P2.9 · **Read:** §3 (all), §9 · **Needs:** S12

**Steps:**
1. Recapture every Phase 2 scene. Build `contact_P2.png`.
2. Build a **competitor grid** that can actually fail. Generate 19 original mock thumbnails of an 8×8 block puzzle (never real competitor art) in the three common store styles: 6 wood-tone (beige board, flat brown and colored tiles), 6 bright flat candy (saturated tiles on a blue or white background), and 7 **dark neon glow** (dark purple or navy background, glowing rounded tiles, particles). Make the dark-neon mocks as good-looking as you can; they are the real test. Place the `board_midgame` thumbnail among them at store-grid size and save `docs/screenshots/P2/competitor_grid.png`. View it and answer in writing: what tells Chromatile apart from the dark-neon mocks at this size? If the honest answer is "not much", strengthen the §3.1 signature elements (the lamp's warm/cool split, the hand-blown variation, the cast light, the bench) and repeat, up to the §0.5 cap.
3. Do a full §9.3 scoring pass for every scene in one table.
4. Fix everything below 4 (max 3 iterations per scene).
5. Check spec fidelity for each scene against §3, with a list of any differences.
6. **Android check (§9.2):** launch `board_midgame`, `gem_formed`, `prism_piece_tray` and `ui_kit_gallery` on the emulator through the harness, capture each with the SDK's `adb exec-out screencap -p` into `docs/screenshots/P2/android/`, and view them side by side with the web captures. Fix any difference that hurts the look (shader precision, blur, blending, font rendering) and log the rest in `visual_debt.md`. If the emulator is ⏸, mark this step ⏸ with a USER_ACTIONS item.
7. Write the Phase 2 report (`docs/reports/P2.md`): the contact sheet, the competitor grid with your written answer, key screenshots, the Android comparison and the score table.
8. Confirm Claude's own bar: every score is ≥ 4, or the best version is kept after the cap with the gaps logged in `visual_debt.md`. Copy the PNGs to `docs/screenshots/reference/` as the provisional reference set and commit `S13: look ready for review`.
9. **GATE-S13 (BUILD_PLAN §0.5):** add the gate item to USER_ACTIONS.md. Its questions: (a) In `competitor_grid.png`, can you find Chromatile in under 2 seconds, and does it look like a different game from the dark glowing ones? (b) Do the blocks look like hand-made glass or like app icons? (c) Can you tell where the light comes from? (d) Anything that looks cheap or generic? Then stop. When the gate passes, the next start ritual applies any feedback, recaptures the reference set if the look changed, and logs the lock in DECISIONS.md (`user`, or `auto` if the gate was waived).

**Exit criteria:** the look meets Claude's bar, the provisional reference set is committed, and GATE-S13 is open.

---

## Phase 3 — Playable Classic

### S14 — Game wiring, board & tray components, game screen layout
**Tasks:** P3.1 · **Read:** §6.2, §8.4 · **Needs:** S13

**Steps:**
1. `chromatile_game.dart`: a FlameGame holding the `GameState`, calling `GameEngine`, and exposing a stream of `ResolutionResult`s.
2. `BoardComponent` renders from `GameState` using the `SkinAtlas` (no logic inside it). Draw gems as single crystals.
3. `TrayComponent` with 3 slots and pieces at 0.62 scale on the workbench ledge (§6.2: `benchWood` plank, grain, brass strip, lamp light from the left).
4. A game screen widget: the HUD region (12%), the board, power-up row placeholders (visual only, hidden until S40) and the tray (24%), all safe-area aware. Implement the left-handed layout flag.
5. Riverpod providers for the game session, settings and best score (in memory for now).
6. A temporary tap-to-place debug mode (tap a slot, then a cell) to confirm the wiring. It's removed in S15.
7. Scene `game_screen_layout`. Capture it at both sizes and check the proportions against §6.2.
8. Commit.

**Exit criteria:** the full game screen renders the real look, and a game can be played via the debug taps.

### S15 — Drag & drop
**Tasks:** P3.2 · **Read:** §4.1, §3.6 (preview) · **Needs:** S14

**Steps:**
1. `DragController`: pickup (scale 0.62→1.0 over 90 ms with the shadow growing), finger offset of 1.6 cells, and the critically damped spring follow (stiffness 900, damping 60).
2. Snap: find the nearest valid anchor within 0.5 cell, then fade in the ghost over 60 ms. Use a hysteresis threshold so the ghost doesn't flicker between 2 anchors.
3. Preview the lines the placement would complete (120% brightness, tinted by purity, full-spectrum shimmer for a would-be Prism line; §3.6) and the Gem hint, using a dry run of the engine (no state change).
4. Drop: commit through the engine, then the 120 ms `easeOutBack` landing. Invalid drop: return along an arc (220 ms) with the `invalid` hook (sound added in S27).
5. Edge cases: multi-touch (ignore extra pointers), dragging off-screen, the app pausing mid-drag (cancel and return the piece) and very small screens.
6. Remove the debug tap mode.
7. Widget and integration tests: drag a piece to a valid anchor and confirm the state changes; confirm an invalid drop leaves the state unchanged.
8. Capture a motion strip of pickup, drag and snap, then review it.
9. Commit.

**Exit criteria:** dragging feels smooth with no flicker, and the tests pass.

### S16 — EventPlayer, placement squash, line clear VFX, particles
**Tasks:** P3.3, P3.6 · **Read:** §4.1 (drop/deal), §4.2, §4.8, §4.9 · **Needs:** S15

**Steps:**
1. `EventPlayer`: takes the `ResolutionResult`, builds a timeline, schedules the VFX, and locks input only per §8.4.
2. A pooled particle system (≤ 400 live particles) with shard (triangle, spin, gravity) and spark (additive glow) types.
3. Placement squash with a ripple stagger. Tray deal pop-in with `elasticOut` and a 70 ms stagger.
4. Line clear: an outward stagger at 18 ms per distance step; per-cell flash, scale and rotate, then fade; shards and sparks; the line beam; screen shake by line count; haptics (`HapticsService` respects the setting).
5. Pure tests for the timeline builder: given an event list, confirm the scheduled start times match the spec.
6. Scene `line_clear_t120` plus a motion strip of a 2-line clear. Review them.
7. Commit.

**Exit criteria:** clears feel satisfying, the timeline tests pass, and the particle budget is respected (log the peak count).

### S17 — HUD, score feedback, danger state, game over, basic results
**Tasks:** P3.4, P3.5 · **Read:** §4.5, §4.6, §6.2, §6.4 (results) · **Needs:** S16

**Steps:**
1. HUD: pause button, score (Unbounded 800, 44 sp, gradient fill, glow) with the count-up formula from §4.5 and per-digit ticks, best score with a crown, and the `CoinCounter` (0 for now).
2. Floating score text in 3 sizes, colored by the clear's dominant color, with the purity callout (§4.5: the "6/8" or "7/8" tag, and the odd cell's flash at 7).
3. Best-score chase: the gold ghost line within 10%, and the NEW BEST burst once per run.
4. Danger state: empty wells pulse in `danger` when fewer than 2 pieces fit (with a hook for the music filter in S27).
5. Game over sequence: desaturate, blocks fall away row by row, the results card springs up. The basic results card shows the score, best, stats and Replay/Home.
6. Best score persists via `shared_preferences` (temporary; it moves into `SaveData` in S31).
7. Scenes `danger_state` and `game_over_results`, plus a motion strip of the game-over sequence. Review them.
8. Commit.

**Exit criteria:** a full Classic loop runs from start to game over to replay.

### S18 — Phase 3 review, profiling, automated play-test 🚦 HUMAN GATE (GATE-S18)
**Tasks:** P3.7, P3.8 · **Read:** §4.9, §9, §0.6 (play-tests) · **Needs:** S17

**Steps:**
1. Recapture all Phase 3 scenes and compare them with the reference set. The game screen must keep the approved look.
2. Run a §9.3 scoring table and fix anything below 4.
3. **Automated play-test:** an `integration_test/playtest_test.dart` in which the heuristic bot plays 20 seeded Classic runs through **real drag gestures** (pointer down, move along a path, up) on the emulator (or Chrome if the emulator is ⏸). It asserts no exceptions, the engine state matches a headless replay of the same moves, and the drop position matches the target (no drag offset bugs).
4. Profile build (`flutter drive --profile` with a timeline summary): record the frame times (average, p95 and worst) during clears. Fix any frame over 16.6 ms.
5. **Feel checklist self-evaluation** using motion strips of pickup, drag, snap, drop, clear and game over. Rate each against §4 (timing matches the spec, motion reads clearly, nothing jarring), fix any issue, and write `docs/reports/P3_playtest.md`.
6. Build a debug APK into `build/` and a web build the user can open locally, and write the Phase 3 report.
7. Commit.
8. **GATE-S18 (BUILD_PLAN §0.5):** add the gate item to USER_ACTIONS.md with install steps for the APK (and the command to open the web build as a fallback). Its questions: (a) Does picking up and dropping a piece feel good, or laggy, floaty or imprecise? (b) Does the piece land where you expected? (c) Is a line clear satisfying? (d) After game over, did you want another run? (e) Anything annoying in the first 2 minutes? Then stop.

**Exit criteria:** the automated play-test passes, performance is within budget, the reports are written, and GATE-S18 is open.

---

## Phase 4 — Color Alchemy Mechanics & VFX

### S19 — Hitstop system, Gem Fusion VFX, Prism Clear VFX
**Tasks:** P4.1 (part 1) · **Read:** §4.3 (Fusion, Prism Clear), §3.7 (tint) · **Needs:** S18

**Steps:**
1. Apply any open fixes from the S18 play-test report or from new FEEDBACK.md items.
2. `hitstop.dart`: freezes the game-time scale while UI and particles keep running. It can be nested and is capped.
3. Gem Fusion VFX: blocks slide 6% toward the center, a white flash, the crystal forms (0.8→1.08→1.0 with `elasticOut` over 280 ms), and a ring shockwave.
4. Prism Clear VFX: a 70 ms hitstop, then the spectral beam (a white core splitting into 5 bands) over 260 ms, rainbow shards, a sky tint toward the line color for 1.2 s, and "PRISM ×4" text with a gold outline.
5. Timeline tests for the new events.
6. Scenes `gem_fusion_t140` and `prism_clear_t150`, plus a motion strip of each. Review them.
7. Commit.

**Exit criteria:** both effects meet the spec timings and score ≥ 4.

### S20 — Gem Burst & chain reactions
**Tasks:** P4.1 (part 2) · **Read:** §4.3 (Gem Burst), §4.9 · **Needs:** S19

**Steps:**
1. `ripple.frag`: a screen-space distortion with center, radius, strength and time uniforms, applied as a post-process over the game layer.
2. The burst sequence: hitstop of 90 ms + 30 ms per extra depth (capped at 180 ms), the ripple expanding to 1.5 board widths over 450 ms at strength 0.025, 4 beams (200 ms) and chromatic aberration of 3 px decaying over 250 ms.
3. Chain timing: each wave starts 120 ms after the previous one, with sfx pitch +2 semitones per wave (stored as a parameter for S27).
4. A debug scene with a scripted depth-3 chain.
5. Timeline tests for chain scheduling.
6. Scene `gem_burst_t200` plus a full-chain motion strip. Review them.
7. Profile the depth-3 chain and record the frame times.
8. Commit.

**Exit criteria:** chains read clearly and stay within the frame budget.

### S21 — Prism Meter, Prism Piece flow, Pristine
**Tasks:** P4.2, P4.4 · **Read:** §2.6, §4.3 (Meter, Prism Piece arrival, Pristine), §6.2 · **Needs:** S20

**Steps:**
1. Prism Meter UI: 3 crystal facets in an arc on the board's top edge, filling with spectral light.
2. Spark flight: a bezier curve from the charge source (the Prism line, the burst Gem, or the center of a 3-line clear) to the facet (420 ms), then a ping.
3. Prism Piece arrival: the tray slot opens with a light burst and the piece descends rotating with rainbow dust (600 ms).
4. Prism Piece placement: a recolor wave visible across the row (blocks shift hue sequentially outward from the piece, 40 ms per cell; 30 ms since the S24b pacing pass, D058) before any fusion or clear plays.
5. Pristine: a gold flash over the whole board, a slow-motion shockwave, and "PRISTINE" lettered in gold glass (1.2 s).
6. Scenes `meter_full`, `prism_piece_arrival_t300`, `prism_recolor_t120` and `pristine_t600`, plus motion strips. Review them.
7. Commit.

**Exit criteria:** the whole Prism loop (charge, arrival, recolor, Prism Clear) plays as one continuous sequence.

### S22 — Streak system visuals
**Tasks:** P4.3 · **Read:** §4.4, §3.6 (rim) · **Needs:** S21

**Steps:**
1. Combo badge "COMBO ×N" with a scale punch from 1.3 to 1.0 over 180 ms, positioned at the board's upper right.
2. Rim intensity from 20% to 100% gold as the streak grows.
3. `rim_fire.frag`: an ember-fire flow travelling clockwise around the rim at streak 4 or more.
4. Streak break: the rim cools over 600 ms and the badge cracks and falls.
5. Sky warming toward gold as the streak rises (uses the S08 uniform).
6. Scenes `combo_streak2`, `combo_streak5` and `streak_break_t300`, plus motion strips. Review them.
7. Commit.

**Exit criteria:** streak intensity escalates visibly at each level.

### S23 — Balancing re-run & tuning proposal
**Tasks:** P4.5 · **Read:** §2.5, §2.8, §2.9 (Daily medals), §10 (P1.10 targets, P4.5) · **Needs:** S22

**Steps:**
1. Confirm that every GATE-S18 feedback item touching rules or numbers has been applied (they are processed in the start rituals of S19 onward) and list them in the report.
2. Re-run `tool/simulate.dart` (built in S06b): 10,000 games per bot with the current config, plus the color-blind heuristic run. Save `docs/reports/P4_sim_default.md` with tables and a histogram PNG, next to the S06b numbers for comparison.
3. Compute the Daily medal thresholds (§2.9) from the heuristic bot's score percentiles: bronze p50, silver p75, gold p90, prism p97, each rounded to the nearest 100.
4. Compare the results with every P1.10 target.
5. If a target is missed, sweep up to 6 parameter sets (§0.5 cap) and report each.
6. **Don't change `GameConfig` here.** Write the ranked candidate table (parameter: old → new, the metrics achieved, the distance from the target centers). S24 applies the winner.
7. Commit.

**Exit criteria:** the simulation report, the ranked tuning candidates and the medal thresholds are ready for S24.

### S24 — Phase 4 review, tuning, performance, automated play-test ⚙️ AUTO-DEFAULT (tuning) 🚦 HUMAN GATE (GATE-S24)
**Tasks:** P4.6, P4.7 · **Read:** §4.9, §9, §0.5 (auto-tuning), §0.6 · **Needs:** S23

**Steps:**
1. **Auto-tune (§0.5):** apply the S23 candidate closest to the target centers with the smallest total change (or none if the defaults already meet the targets). Update `GameConfig`, the BUILD_PLAN §2 tables, the conformance test and DECISIONS.md (`auto`, with the metrics). Rerun the simulation to confirm the targets. Write the S23 Daily medal thresholds into `GameConfig` and BUILD_PLAN §2.9 the same way.
2. Recapture every Phase 4 scene and motion strip, run a §9.3 table, and fix anything below 4.
3. Profile on the emulator: a depth-3 chain plus a Prism Clear plus streak fire at the same time, and record the worst frame.
4. Check against the reference set: the base look hasn't drifted.
5. **Automated play-test:** extend the S18 integration test with 20 runs that exercise a Prism Clear, a Gem Burst chain, the Prism Piece and streaks of 4 or more (seeded scenarios), with the same assertions. Self-evaluate the motion strips for VFX intensity and readability (can a Prism/Gem setup be recognized in under 1 s from a static frame?). Write `docs/reports/P4_playtest.md`.
6. Write the Phase 4 report and build an APK (and a local web build). Commit.
7. **GATE-S24 (BUILD_PLAN §0.5):** add the gate item to USER_ACTIONS.md with install steps. Its questions: (a) Without reading anything, did you work out what makes a Gem and what a "7/8" tag means? (b) Did you find yourself placing pieces by color on purpose? (c) Is a Gem Burst exciting, or so strong that the game feels automatic? (d) Do the freeze-frames and effects ever make the game feel slow? (e) Too easy, too hard, or about right, and how long did a run last? Then stop.

**Exit criteria:** tuning is applied and logged, the automated play-test passes, performance is within budget, and GATE-S24 is open.

### S24b — GATE-S24 feedback: pacing pass & chain callout
**Tasks:** P4.8, plus the retry of S24 steps 3 and 5 · **Read:** §4.1–§4.5, §8.4, §9, FEEDBACK #3 · **Needs:** S24 · *Inserted at GATE-S24 (D057): the user found the rules hard to grasp (→ S32) and the freeze-frames and effects slow; Gem Bursts "good, but needs to be more interesting".*

**Steps:**
1. **Pacing test** (`test/game/pacing_test.dart`): play 200 seeded heuristic-bot runs and the preset scenes through `EventTimeline.build` and report, per move kind (no clear, line clear, Prism line, Gem Burst, chain depth 2, depth 3+, Prism Piece placed), the real-time wait before the next drop is accepted (`lockUntil` plus every freeze before it), and how long the Prism Piece takes to become usable after the move that earns it. S24 baseline (medians): line clear 0.47 s, Prism line 0.54 s, Gem Burst 0.75 s, depth 2 0.99 s, depth 3+ 1.26 s (max 1.88 s), Prism Piece usable 1.14 s (p90 2.26 s); 71% of moves have no wait.
2. **Cut the waits to about half.** Targets for the medians: line clear ≤ 0.30 s, Gem Burst ≤ 0.45 s, depth 3+ ≤ 0.70 s, Prism Piece usable ≤ 0.70 s. Levers in this order: (a) the drop lock ends once the last cleared cell has flashed instead of when it has faded (§8.4); (b) shorter Prism Clear and Gem Burst freezes and chain wave spacing; (c) a faster Prism Piece flow (meter hold, discharge flight, arrival, recolor wave). Every effect must stay readable: the strips still show each chain wave and the dispersion. Update `Motion`, BUILD_PLAN §4.3/§8.4, the conformance test and the timeline tests together. The pacing test asserts the targets, so the pacing can't drift back.
3. **"CHAIN ×N" callout** for chain waves of depth 2 and more: lettering in the "PRISM ×4" style that grows with depth and punches at each wave, plus whatever else the §9 review shows a chain needs to read as an achievement (for example a small per-wave shake that grows with depth). Add it to `VfxWarmUp`.
4. Recapture the affected scenes and strips (`line_clear_t120`, `prism_clear_t150`, `gem_burst_t200`, `meter_charge`, `prism_recolor`, `storm`), re-time scene `t` values where a timing moved, run a §9.3 table, and fix anything below 4.
5. **Retry S24 steps 3 and 5 on mains power** (`Get-CimInstance Win32_Battery` → BatteryStatus 2), rebuilt from this session's code: the web and emulator `storm_bench`, then the seeded P4 play-test. If the host is still on battery, mark them ⚠️ again with the evidence (D056); they are retried at the next session start.
6. Update `docs/reports/P4.md` (S24b section) and `P4_playtest.md`, and rebuild the local web build. Commit.

**Exit criteria:** the pacing medians meet the targets (or the closest readable values are logged), the chain callout passes §9, and the S24 step 3 and 5 retries are done or re-logged.

---

## Phase 5 — Audio

### S25 — Synth engine & SFX set
**Tasks:** P5.1 (SFX) · **Read:** §5 · **Needs:** S24b

**Steps:**
1. `tool/audio/synth.mjs`: oscillators (sine, triangle, FM pair), ADSR envelopes, a noise source, a simple filter, a convolution or algorithmic reverb, and a WAV writer (44.1 kHz, 16-bit). The audio formats follow §0.6: SFX as WAV, music as OGG via ffmpeg (install it if it's missing; fall back to WAV and log it).
2. Define each SFX in a JSON recipe file (`tool/audio/recipes/*.json`) for reproducibility.
3. Generate every SFX in the §5 list: `pickup`, `place` ×3 variants, `invalid`, `clear1`–`clear4`, `prism`, `fuse`, `burst`, `meter`, `prismArrive`, `pristine`, `newBest`, `gameOver`, `uiTap`, `uiBack`, `purchase`.
4. Generate the pentatonic note set (C D E G A over 2 octaves) as the glass chime for combo notes.
5. Write all files to `assets/audio/sfx/` and list them in ASSETS_LICENSES.md as "original, generated".
6. Render a preview page or contact list: `docs/reports/P5_sfx_list.md` with each file's duration and peak level.
7. Commit.

**Exit criteria:** every SFX exists and is reproducible from its recipe.

### S26 — Ambient music & loudness
**Tasks:** P5.1 (music), P5.4 · **Read:** §5 · **Needs:** S25

**Steps:**
1. A generative ambient pad and celesta composer in `synth.mjs`, producing `music_menu` and `music_game` (90–120 s each, seamless loops with crossfaded boundaries).
2. Loudness analysis: an integrated LUFS meter (a simple ITU-R BS.1770 implementation) and normalization, with music at −16 LUFS and SFX peak-safe at −12.
3. Loop seam test: confirm the sample continuity at the loop point.
4. Write a report table of every file's LUFS and peak level.
5. Commit.

**Exit criteria:** both loops are seamless and every file is normalized.

### S27 — AudioService & wiring 🚦 HUMAN GATE (GATE-S27)
**Tasks:** P5.2, P5.3 · **Read:** §5, §4.5 (danger), §4.3 (chain pitch) · **Needs:** S26

**Steps:**
1. `AudioService`: preloaded pooled SFX (polyphony limit per sound), separate music and SFX volumes, silent-mode respect, ducking hooks (for ads, S46), and music crossfades between menu and game.
2. Map every `GameEvent` and UI action to a sound. The streak plays the pentatonic step note, and chain waves pitch up 2 semitones.
3. Danger-state music low-pass (a filter if the engine supports it; otherwise crossfade to a pre-rendered low-passed version generated in S26 — add it if missing).
4. Settings hooks for volumes (UI in S30).
5. Tests: the event-to-sound mapping is complete (every event type has a mapping) and the pentatonic mapping is correct.
6. **Objective audio checks (§0.6):** every event is mapped; loudness targets are met; loops are seamless; no clipping (peak below −1 dBFS); no two simultaneous SFX in a depth-3 chain exceed −3 dBFS when summed (simulate the mix offline in Node). Fix any failure.
7. Add a debug **Sound Board** screen (reachable from Settings in debug builds only): one glass button per SFX, the pentatonic run as a sequence, a scripted depth-3 chain, and both music loops with the danger low-pass toggle.
8. Build an APK and write the Phase 5 report. Commit.
9. **GATE-S27 (BUILD_PLAN §0.5):** nobody has heard these sounds yet, and loudness numbers say nothing about whether they sound good. Add the gate item to USER_ACTIONS.md. Its questions: (a) On the phone speaker and on headphones, does any sound seem cheap, harsh or toy-like? Name it. (b) Is the `place` tap pleasant after 50 repeats? (c) Does the rising combo melody feel rewarding? (d) Would you leave the music on? (e) Any sound that should be replaced with a recorded (CC0) sample? (f) (GATE-S24 follow-up, D057) Play a few runs: does the game still feel slow after the S24b pacing pass, and do chains feel more exciting with the sound and the CHAIN callout? Then stop. Sounds the user names are re-made in the next start ritual, from a new recipe or a CC0 source logged in ASSETS_LICENSES.md.

**Exit criteria:** every event has a sound, all the objective audio checks pass, and GATE-S27 is open.

---

## Phase 6 — App Shell

### S28 — Navigation, Prism Wipe transition, modals
**Tasks:** P6.1 · **Read:** §4.7, §6 · **Needs:** S27

**Steps:**
1. Routing with `go_router` (§0.6), with routes for home, game, results, journey, daily, shop, settings, trophies and tutorial.
2. The Prism Wipe transition: a diagonal refracted-light band over 420 ms, as a custom `PageRouteBuilder` with a shader or painter.
3. The modal system: scale from 0.92 to 1.0 plus a fade over 220 ms, with a 12 sigma backdrop blur. Used for pause, confirmations and purchases.
4. Android back-button handling on every route (in-game it pauses).
5. Stub screens with the real kit and sky background (no placeholders).
6. Motion strip of the Prism Wipe. Review it.
7. Commit.

**Exit criteria:** every route is reachable with the custom transition, and the back button behaves correctly.

### S29 — Home screen
**Tasks:** P6.2 · **Read:** §6.3 · **Needs:** S28

**Steps:**
1. The glass block logo "CHROMATILE": letters as polyomino cells in chroma colors, a light sweep every 5 s and a gentle bob. It's reused later for the splash and icon.
2. Attract mode: the heuristic bot plays a real game on a blurred (sigma 6), dimmed (60%) board behind the menu, at a pace of one move every 1.1 s, restarting on game over.
3. The PLAY button (gold, breathing glow), plus Journey and Daily buttons (with an inline streak flame count, 0 for now).
4. The bottom dock (Shop, Skins, Trophies, Settings) and a daily chest stub that's hidden until S39.
5. Performance: attract mode plus menu UI at 60 fps, with attract mode dropping to 30 fps rendering when in low-power mode.
6. Scene `home` at both sizes plus a motion strip. Run the §9.3 review against the reference set.
7. Commit.

**Exit criteria:** the home screen passes §9 and looks alive.

### S30 — Pause, full Results, Settings, Credits
**Tasks:** P6.3 · **Read:** §6.4 (results, settings), §3.4 layer 7 (glyphs), §3.7 (reduce motion), §6.2 (left-handed) · **Needs:** S29

**Steps:**
1. Pause modal: resume, restart (with confirmation), home, and sound/music/haptic quick toggles.
2. Full Results: score count-up, best comparison, coins row (wired in S39), stats (lines, Prism lines, gems burst, best streak, placements, time), and Replay (primary) and Home buttons.
3. Settings: sound and music sliders, haptics, colorblind glyphs (rebakes the atlas), reduce motion, left-handed, a language selector (English only for now), and placeholders for restore purchases (S47) and privacy (S52). Every option works and persists.
4. Credits and Licenses: built from ASSETS_LICENSES.md plus Flutter's `LicenseRegistry`, styled in the kit.
5. Scenes `pause`, `results_full` and `settings`. Review them.
6. Commit.

**Exit criteria:** every setting works and persists, and every screen passes §9.

### S31 — SaveService & exact resume
**Tasks:** P6.4 · **Read:** §8.4 · **Needs:** S30

**Steps:**
1. `SaveData`: a versioned schema (v1) holding settings, best scores, the in-progress run (full `GameState` including the Rng state), stats, plus reserved sections for the wallet, unlocks and entitlements.
2. `SaveService`: an atomic write (temp file then rename), a backup file (the previous good save), debounced saves (300 ms) after every turn, and an immediate save on app pause or detach.
3. Corruption handling: a checksum, falling back to the backup and then to defaults, with a non-fatal hook for Crashlytics in S50.
4. A migration framework (`v1 → v2` example test).
5. Move the best score from `shared_preferences` into `SaveData`, with a one-time migration.
6. Resume: on launch, if a run is in progress, show a "Continue run" option on the home screen, and resuming restores the exact state.
7. Tests: round-trip, corrupt file recovery, migration, kill mid-turn (simulated) and resume equality (identical state hash).
8. Commit.

**Exit criteria:** an app killed at any moment resumes exactly.

### S32 — Tutorial, first-time help & Phase 6 review 🚦 HUMAN GATE (GATE-S32)
**Tasks:** P6.5, P6.6 · **Read:** §6.4 (tutorial, settings), Phase 6 in §10, FEEDBACK #3–#4 · **Needs:** S31 · *Expanded at GATE-S24 (D057): the user didn't understand the game without help and asked for a demo and for clues when a player is stuck.*

**Steps:**
1. A tutorial framework: scripted preset boards and trays, a glowing ghost-finger hint animation, a step controller, and input restricted to the target action.
2. Step 1: drag a piece to clear a line. Step 2: a line clears at 7/8 and shows its tag and odd cell ("7 of 8 cells were one color"), then complete a single-color line for a Prism Clear. Step 3: place a piece beside same-color blocks from another piece to form a Gem (a single piece never fuses, §2.4 step 4), then clear a line through it to burst it. Each step has a short caption in a glass panel: one sentence, plain words.
3. The tutorial is shown on first launch, can be skipped, and can be replayed from Settings. Record completion in `SaveData`.
4. **First-time tips:** a one-line glass caption the first time each of these happens in a real run: a 7/8 tag, a Gem formed, a Gem Burst, a chain, the first lit Prism Meter facet, the Prism Piece's arrival, a streak of 2, the danger state. Each shows once (recorded in `SaveData`), never blocks input, and fades on the next touch or after 4 s.
5. **Idle hint:** after 8 s without a touch, while no effect is playing, the ghost finger shows one good move (the heuristic `BotPlayer`'s choice, computed off the UI thread or cached per tray) and repeats until the player touches the screen. On for the player's first 3 runs, then off unless turned on in Settings → Hints (a one-time tip says so when it switches off). Never in the Daily official attempt.
6. **How to play** page (from Pause and Settings): one card per rule (lines, 7/8 and Prism lines, Gems and chains, the Prism Meter and Prism Piece, streaks), each with a small looping live board.
7. Scenes `tutorial_step2`, `first_tip`, `idle_hint` and `how_to_play`, plus a motion strip of the ghost finger.
8. A full Phase 6 recapture: `home`, `settings`, `results_full`, `pause`, `how_to_play` and `tutorial_step2`, with a §9.3 table.
9. Fresh-install flow test: clear data, launch, tutorial, first game (each tip appears once), results, home.
10. Write the Phase 6 report, and build an APK and a local web build. Commit.
11. **GATE-S32 (BUILD_PLAN §0.5):** add the gate item to USER_ACTIONS.md with install steps. The user hands the game to someone who has never seen it and doesn't help. Questions: (a) Did they finish the tutorial without help? (b) Afterwards, could they say what makes a Gem and what "7/8" means? (c) Did the idle hint come at the right moment, too early or too late? (d) Did the tips help, or get in the way? (e) Where did they get stuck or confused? Then stop.

**Exit criteria:** Phase 6's Definition of Done is met and GATE-S32 is open.

---

## Phase 7 — Journey & Daily

### S33 — Level schema, loader, goals, Journey HUD
**Tasks:** P7.1, P7.2 · **Read:** §2.9, §10 (P7.1) · **Needs:** S32

**Steps:**
1. `level.dart` and `level_goals.dart`: the schema from P7.1, preset cell codes matching the S03 ASCII codes, and goal types `reachScore`, `burstGems`, `clearIce`, `clearStone` and `prismLines`.
2. `level_loader.dart` with strict validation (sizes, codes, star thresholds ascending, goals reachable in principle).
3. Engine integration: a `GameMode.journey` with goal progress tracking from events, a move limit, win and lose detection, and a pieceBag override in the generator.
4. Journey HUD variant: goal chips with progress rings, moves left, and star thresholds shown on a score bar.
5. Three hand-made test levels in `assets/levels/`.
6. Tests: loader validation, goal tracking for each goal type, and move-limit lose and win precedence (winning on the last move counts as a win).
7. Scene `journey_hud`. Review it.
8. Commit.

**Exit criteria:** a level can be played from JSON to a win or loss.

### S34 — Level generator & validator tools
**Tasks:** P7.3 · **Read:** §10 (P7.3, P7.4) · **Needs:** S33

**Steps:**
1. `tool/level_gen.dart`: a template library (symmetric patterns, letters and shapes, ice rings, stone walls, color-striped presets that invite Prism lines, near-Gem presets), a mutation operator, parameters for goal and difficulty, and output as level JSON.
2. `tool/level_validate.dart`: per level, 200 seeded heuristic-bot attempts measuring the 1-star win rate, the 3-star rate and average moves, combined into a difficulty score of 0–100. Pass if the 1-star rate is ≥ 80% and the 3-star rate is ≥ 20%.
3. `--batch` mode for whole folders, writing a CSV report.
4. Run it on the 3 test levels and confirm the output.
5. Commit.

**Exit criteria:** both tools work, and their output format is documented in CLAUDE.md.

### S35 — Levels 1–20
**Tasks:** P7.4 (part 1) · **Read:** §10 (P7.4 introduction schedule) · **Needs:** S34

**Steps:**
1. Plan levels 1–20 in a table in `docs/levels/plan_1_20.md`: level number, new mechanic, goal, target difficulty, and **the level's idea in one sentence** (what the player does here that they do in no other level, e.g. "the only empty cells form a spiral, so pieces must go in from the outside"). Follow the introduction schedule: L1–4 basics, L5 ice, L9 Gem goals, L13 stone, L18 move limits. No two levels may share the same template-and-goal combination. Reject any idea that amounts to "like the last one but harder".
2. For each level, generate a few drafts, pick the one closest to the idea, then **edit the preset by hand** until the idea is obvious on the first look at the board. Validate it, and adjust the star thresholds or move limit to hit the target difficulty.
3. Give the showcase levels 5, 10, 15 and 20 striking preset patterns (a recognizable picture or symmetry in colored blocks).
4. Every level must pass validation. Difficulty must rise overall, with a "breather" easier level after each spike.
5. Capture a preview thumbnail of each showcase level.
6. Commit.

**Exit criteria:** 20 levels are validated, each with a distinct one-sentence idea in the plan table.

### S36 — Levels 21–40 & difficulty chart
**Tasks:** P7.4 (part 2) · **Needs:** S35

**Steps:**
1. Write the plan table for levels 21–40 in `docs/levels/plan_21_40.md`, in the same format, with a one-sentence idea per level: L23 Prism-line goals, L30 onward mixed mechanics, showcase levels 25, 30, 35 and 40. Check the new ideas against levels 1–20 so that nothing repeats.
2. Draft, hand-edit and validate each level, as in S35.
3. Give the showcase levels their preset patterns. Level 40 is the finale: make it the best-looking board in the game.
4. Produce a difficulty chart PNG for all 40 levels (difficulty score per level, mechanic introductions marked) at `docs/reports/P7_difficulty.png`, and view it.
5. Run a batch validation of all 40 levels and save the CSV in the report. Read the whole idea column of both plan tables once more and replace any level whose idea is weak or duplicated.
6. Commit.

**Exit criteria:** 40 levels pass validation, every one has a distinct idea, and the chart shows a smooth curve.

### S37 — Journey map screen & level cards
**Tasks:** P7.5 · **Read:** §6.4 (journey map) · **Needs:** S36

**Steps:**
1. Journey map: a vertical winding constellation path through the sky with parallax layers. Nodes are locked (dim star), current (pulsing) or completed (1–3 gold stars). Showcase levels use larger nodes.
2. Auto-scroll to the current node, with a smooth path-drawing animation when a new node unlocks.
3. Level intro card (goals, star thresholds, Play) and outro card (stars awarded one by one with sfx, coins, Next/Replay/Map).
4. Save Journey progress (stars per level) in `SaveData`.
5. Scenes `journey_map` and `level_outro_3star`. Review them.
6. Commit.

**Exit criteria:** the full Journey loop works (map, level, outro, map), and progress persists.

### S38 — Daily Puzzle & Phase 7 review
**Tasks:** P7.6, P7.7 · **Read:** §2.9 (Daily), §6.4 (daily) · **Needs:** S37

**Steps:**
1. Daily mode: the seed is `yyyymmdd` in the **device's local date**, the first run is the official attempt and later runs are practice. Store the official score and its medal (§2.9 thresholds from `GameConfig`) per date.
2. The daily streak (consecutive days with an official run) and the calendar screen (gem tokens colored by medal, today's card, streak counter). Wire the streak flame count on the home screen.
2a. `DailyShareCard` (§2.9): render the final board in the current skin with the date, score, medal and streak to a PNG (off-screen, via the same painters), build the one-line text, and open the system share sheet with `share_plus` from the Daily results and the calendar's today card. On web, fall back to copying the text. No personal data goes into the card. Add scene `daily_share_card` and review it: the card is an advert for the game, so it must pass §9.3 by itself.
3. Time-travel safety: if the device clock moves backward, don't award a duplicate streak (document the rule in code).
4. Tests: seed determinism per date, the official-versus-practice logic, every medal threshold boundary, the share text format, and streak counting across month and year boundaries.
5. Full Phase 7 recapture with a §9.3 table (journey map, daily, 3 showcase levels).
6. Write the Phase 7 report. Commit.

**Exit criteria:** Phase 7's Definition of Done is met.

---

## Phase 8 — Economy, Power-ups & Cosmetics

### S39 — Wallet, coin earning, daily login, achievements, Trophies
**Tasks:** P8.1 · **Read:** §7.3, §6.3 (chest) · **Needs:** S38

**Steps:**
1. A wallet in `SaveData` with a transaction log (source, amount, time) and a balance that can never go negative.
2. Coin earning per §7.3 (Classic, Journey stars, Daily first run, daily streak). The results screen shows the coins row.
3. Daily login: the 7-day cycle exactly as in the BUILD_PLAN §7.3 table (a missed day pauses the cycle rather than resetting it), the home-screen chest animation and a claim modal. Add the table to the conformance test.
4. At least 30 achievements across 4 tiers (bronze, silver, gold, prism), tracked from events with coin payouts. Examples: first Prism Clear, a depth-3 chain, a streak of 8, Pristine, 100 gems burst, 30-day daily streak. Write the list in `docs/achievements.md`.
5. Trophies screen: a grid of glass medallions with progress, plus an unlock toast animation.
6. Tests: earning formulas, the wallet ledger, achievement triggers and the daily login cycle across days.
7. Scenes `trophies` and `daily_chest_claim`. Review them.
8. Commit.

**Exit criteria:** the economy core works and every achievement is tracked.

### S40 — Power-ups
**Tasks:** P8.2 · **Read:** §2.10, §7.3 · **Needs:** S39

**Steps:**
1. Engine: `rotate` (with the `rotatedCW` map), `hammer` (a gem cell removes the whole gem without bursting), `shuffle` (re-deal with the mercy rule) and `undo` (the S05 snapshot). All four are deterministic and generate events.
2. UI: the row of 4 glass circles above the tray with count badges, and a buy prompt when a count is 0 (coins, or `rewarded_powerup` in S46).
3. Targeting modes: Hammer highlights valid cells and taps to confirm; Rotate taps a tray piece.
4. VFX: rotate swirl, hammer strike plus a shatter, a shuffle card-flip of the tray, and an undo rewind (a reverse-time shimmer).
5. Starter counts: 2 of each power-up for new players.
6. Tests for each power-up's engine behavior and inventory accounting.
7. Scene `powerups_bar`, plus a motion strip of each power-up. Review them.
8. Commit.

**Exit criteria:** all 4 power-ups work with VFX and tests.

### S41 — Skins batch 1: Ceramic Glaze, Paper Craft
**Tasks:** P8.3 (part 1) · **Read:** §3.4 (layer approach), §3.10 · **Needs:** S40

**Steps:**
1. For each skin, implement `BlockSkin` (static layers baked into the atlas, plus a live overlay when it has one), its own 4 hand-made variants and cast light (§3.10), the gem crystal variant and the ghost style. With only two skins in this session, spend the time on making each a convincing material, not a recolor of Candied Glass.
2. Special behaviors: for Ceramic, a crackle-glaze pattern that differs per variant and a clear effect of porcelain chips; for Paper, visible fold lines and uneven cut edges, and a clear effect where blocks flutter away as paper scraps (an `onClearStyle` hook in `BlockSkin`).
3. For each skin, a `skin_<id>` scene (all colors, gems, glyphs on and off) plus its deuteranopia copy.
4. Readability check: the hue must remain the dominant signal. Score each skin with §9.3 and iterate until every score is ≥ 4.
5. Commit.

**Exit criteria:** both skins pass §9, including the deuteranopia check.

### S42 — Skins batch 2: Starlight & skin set review
**Tasks:** P8.3 (part 2) · **Read:** §3.10 · **Needs:** S41

**Steps:**
1. Same steps as S41 for `starlight` (an internal parallax starfield that differs per variant; constellation lines on gems). It is the paid skin, so it must look clearly worth paying for beside the other three.
2. Build a contact sheet of all 4 skins side by side and check them for consistency in brightness and readability, and that they read as 4 different materials at thumbnail size.
3. Run the §9.3 review per skin and iterate.
4. Commit.

**Exit criteria:** all 4 skins pass §9.

### S43 — Board themes
**Tasks:** P8.3 (part 3) · **Read:** §3.7, §3.10 (themes) · **Needs:** S42

**Steps:**
1. `BoardTheme`: sky shader parameters, a particle preset (motes, bubbles), the light-source color and haze, the ledge material, and the rim and glow colors. Keep the structure open so the Phase 12 themes can be added as data.
2. Implement `nightAtelier` (already done; refactor it into this structure) and `sunkenReef` (teal depths, god-rays from the top-left as the light source, bubbles, a pale driftwood ledge).
3. Each theme must keep the jewel-tone blocks readable: check both themes with all 4 skins.
4. Scenes `theme_<id>` ×2 plus a contact sheet. Run the §9.3 review, including the three §3.1 signature elements in the new theme.
5. Commit.

**Exit criteria:** both themes pass §9.

### S44 — Coin shop, equip flow, economy simulation, Phase 8 review
**Tasks:** P8.4, P8.5, P8.6 · **Read:** §6.4 (shop), §7.3 · **Needs:** S43

**Steps:**
1. Shop screen tabs Skins, Themes and Power-ups (coin purchases). Each skin card shows a **live preview mini-board** running a looped clear in that skin (performance: only visible cards animate). Real-money tabs are added in S47.
2. Buy flow with a confirmation modal, coin spend animation, unlock celebration and equip. Persisted in `SaveData`.
3. `tool/economy_sim.dart`: casual (2 runs/day) and engaged (10 runs/day) profiles using the bot's score distribution from S23. Output the days until each skin or theme can be afforded, plus power-up affordability.
4. Compare with the targets (first skin unlock on day 2–3 for engaged and by day 7 for casual). If a target is missed, **auto-tune** (§0.5: sweep up to 6 sets of coin rewards and skin prices, then apply the closest with the smallest change). Update the BUILD_PLAN §7.3 values, the conformance test and DECISIONS.md (`auto`).
5. Scenes `shop_skins` and `shop_themes` plus a contact sheet of all cosmetics. Run a §9.3 table.
6. Write the Phase 8 report, including the economy results before and after tuning.
7. Commit.

**Exit criteria:** Phase 8's Definition of Done is met and the economy tuning is logged.

---

## Phase 9 — Monetization

### S45 — Store service (IAP)
**Tasks:** P9.1 · **Read:** §7.1 · **Needs:** S44

**Steps:**
1. `monetization_config.dart`: the product IDs from §7.1, contents, and the ad placement rules from §7.2. Fill the conformance `§7 monetization` group.
2. `IStoreService`: `products()`, `buy(id)`, `restore()`, a purchase update stream and entitlement queries.
3. `InAppPurchaseStoreService`: connection lifecycle; handling for pending, deferred, error and canceled purchases; consumables completed only after delivery; non-consumables persisted and restored; `completePurchase` always called.
4. Delivery idempotency: a ledger of processed purchase tokens in `SaveData`, so coins are never granted twice.
5. `FakeStoreService` with scripted outcomes (success, cancel, pending→success, error, duplicate callback), used in debug builds via a flag.
6. Tests covering every fake scenario, idempotency and restore.
7. Commit.

**Exit criteria:** the store layer is complete and fully tested with the fake.

### S46 — Ad service, AdPolicy, consent
**Tasks:** P9.2 · **Read:** §7.2 · **Needs:** S45

**Steps:**
1. `AdPolicy`: pure Dart (in `lib/core/` if it has no SDK dependency) encoding every §7.2 rule (first 3 sessions, first 10 minutes of lifetime play, 1 per 3 completed runs, 180 s apart, remove_ads owners exempt, rewarded_powerup at most 3 per day).
2. `IAdService` and `GoogleAdsService`: the UMP consent flow first, then preloading rewarded and interstitial ads with retry and backoff, show callbacks, reward verification, and audio ducking (S27 hook). Test IDs come from a git-ignored secrets file with a committed template.
3. `FakeAdService` for debug and tests.
4. AdPolicy unit tests: one or more per rule, plus combined scenarios, using a simulated clock.
5. Commit.

**Exit criteria:** the policy is fully tested, and test ads load on the emulator.

### S47 — Real-money shop, Remove Ads, starter pack, rewarded flows
**Tasks:** P9.3 · **Read:** §7.1, §7.2, §6.4 (shop) · **Needs:** S46

**Steps:**
1. Shop tabs Coins and Remove Ads, with prices from the store and a loading or unavailable state handled gracefully.
2. Remove Ads entitlement: interstitials are off immediately, and the shop shows "Owned".
3. Starter pack: the trigger (results screen of the first run on day 2 or later), an offer modal, and a 72 h shop countdown (a real deadline, never reset).
4. Rewarded continue: on Classic game over, offer it once per run; on reward, clear the 3 most-filled lines with a "rewind light" VFX, re-deal and continue.
5. Rewarded ×2 coins on the results screen, and rewarded power-ups from the power-up buy prompt.
6. Restore purchases in Settings.
7. Scenes `shop_coins`, `starter_offer` and `continue_offer`. Review them.
8. Commit.

**Exit criteria:** every monetization flow works with the fake services and with test ads.

### S48 — Store setup docs, upload key, secrets wiring ⚙️ AUTO-DEFAULT (accounts & IDs deferred)
**Tasks:** P9.4 · **Read:** §0.6 (Store IDs, keystore) · **Needs:** S47

**Steps:**
1. Write `docs/STORE_SETUP.md`: create the Play Console app, upload a first internal build (needed before products can be created), create each IAP product with the exact §7.1 IDs and prices, set up license testers, create the AdMob app and ad units (rewarded ×1 and interstitial ×1), set up the UMP message, and fill in the payments profile and tax info. Number every step and say exactly where to click.
2. **Generate the upload keystore now, per §0.6** (`keytool`, RSA 4096, 10,000 days, a random strong password) at `android/keys/upload-keystore.jks`, with `android/key.properties` (both git-ignored; confirm with `git check-ignore`). Wire the Gradle release signing config, then build a signed release AAB to `build/app/outputs/bundle/release/`. Add USER_ACTIONS item "Back up the keystore and key.properties in a password manager" (high priority).
3. Secrets wiring: `lib/services/secrets/ad_ids.dart` (git-ignored) and a committed `ad_ids.template.dart`. The build reads the real IDs if the file exists; otherwise it uses Google's official test IDs. The AdMob app ID goes into the AndroidManifest through a Gradle placeholder read from `key.properties`/`local.properties`, falling back to the test app ID. Write a unit test for the fallback logic.
4. Add USER_ACTIONS items: (a) do the STORE_SETUP.md steps and upload the AAB, (b) paste the AdMob IDs into the secrets file using the template, (c) live verification checklist: a license-tester purchase of each product type, restore after reinstall, Remove Ads taking effect, live test ads showing, and each cap behaving as specified. Mark live verification ⏸ (it unblocks when the user ticks (a) and (b)).
5. Write the Phase 9 report. Commit.

**Exit criteria:** STORE_SETUP.md is complete, the signed AAB builds, the test-ID fallback works, and live verification is ⏸ with USER_ACTIONS items.

---

## Phase 10 — Analytics & Remote Config

### S49 — Firebase setup (conditional) & analytics ⚙️ AUTO-DEFAULT (Firebase config deferred)
**Tasks:** P10.1, P10.2 · **Read:** §0.6 (Firebase) · **Needs:** S48 (✅ or ⏸)

**Steps:**
1. Write `docs/FIREBASE_SETUP.md` (create the project, add the Android app with the package name, download `google-services.json` into `android/app/`, and turn on Analytics, Crashlytics and Remote Config). Add it as a USER_ACTIONS item.
2. Add the Firebase packages (`firebase_core`, `firebase_analytics`, `firebase_crashlytics`, `firebase_remote_config`). **Conditional setup:** apply the Gradle google-services and Crashlytics plugins only if `android/app/google-services.json` exists, and at runtime start Firebase only when the app was built with it (a generated flag). Confirm the build succeeds **without** the file.
3. An `AnalyticsService` interface, a Firebase implementation and a no-op implementation for tests and web.
4. Implement every event from P10.2 with typed parameters, wired from events and UI.
5. Analytics consent: respect the UMP status, and disable collection when consent is denied.
6. Verification: unit and integration tests with a `RecordingAnalyticsService` assert that every P10.2 event fires with the right parameters during a scripted session. DebugView verification is ⏸ (a USER_ACTIONS checklist item, unblocked once the config file is present).
7. Commit.

**Exit criteria:** the build works with and without Firebase config, and every event is verified by the recording tests.

### S50 — Remote Config & Crashlytics
**Tasks:** P10.3, P10.4 · **Needs:** S49

**Steps:**
1. A `RemoteConfigService` with typed keys for the generator weights, mercy parameters, ad caps, coin rewards and the starter-pack window. Safe defaults equal `GameConfig` and `MonetizationConfig`.
2. Changes apply only between runs. Validate ranges and reject invalid values (logged as a non-fatal).
3. Crashlytics: a Flutter error handler, zone errors, and non-fatals for save corruption (S31 hook), purchase errors and shader compile failures.
4. Write `docs/REMOTE_CONFIG.md` with every key, its default, its safe range and its effect.
5. Verification: unit tests with a fake Remote Config source (a value change applies only between runs, and invalid values are rejected), plus a no-op Crashlytics path test. Live console checks (change a value, send a test crash) are ⏸ as a USER_ACTIONS checklist item.
6. Write the Phase 10 report. Commit.

**Exit criteria:** Phase 10's Definition of Done is met.

---

## Phase 11 — Release Prep

### S51 — App icon & splash
**Tasks:** P11.1 · **Read:** §3 · **Needs:** S50

**Steps:**
1. A scene `icon_master`: a Prism Piece crystal plus a Gem on the Night Atelier sky, rendered at 1024×1024, with separate foreground and background layers for the adaptive icon.
2. Generate every Android mipmap and adaptive-icon size (scripted). Check the icon at 48 px for legibility, viewing a contact sheet of it at small sizes.
3. The splash screen: the native splash (sky color plus a static logo), then the in-app animated splash where the logo blocks assemble (≤ 1.2 s, skippable).
4. Run a §9.3 review of the icon in a mock home-screen grid (generic placeholder icons around it).
5. Commit.

**Exit criteria:** the icon is legible at 48 px and stands out.

### S52 — Store graphics, listing copy, privacy policy, compliance answers ⚙️ AUTO-DEFAULT (copy, name check, email placeholder)
**Tasks:** P11.2, P11.3 · **Read:** §0.6 (title, listing copy, privacy email) · **Needs:** S51

**Steps:**
1. Feature graphic (1024×500) from the harness.
2. 8 portrait store screenshots: the best gameplay moments (Prism Clear, a Gem chain, a combo, Journey map, skins, daily), each with a captioned glass banner. Use 1080×1920 or the store's required size.
3. **Name check (§0.6):** web-search the Play Store and App Store for the title and close matches. If it's taken or confusingly similar, switch to the first free name on the §0.6 list, update the title everywhere (app label, logo scene, store assets), and log it.
4. Listing copy: a title (≤ 30 characters), short description (≤ 80), long description and keywords. Write 2 variants, score both against a store-optimization checklist (keyword in the title, a clear hook in the first line, the feature bullets, no policy-violating claims), apply the winner, and keep both in `docs/store/listing.md`. Log the choice as `auto`.
5. Privacy policy HTML (the data collected via Firebase, AdMob and IAP; consent; children's policy) at `docs/legal/privacy.html`, with the contact as `{{CONTACT_EMAIL}}` (§0.6) and hosting options described. Link it in Settings. Add USER_ACTIONS items "Fill in the contact email" and "Host privacy.html (e.g. GitHub Pages)".
6. Data Safety form answers and content rating questionnaire answers, as a document (`docs/store/compliance.md`).
7. Commit.

**Exit criteria:** every store asset and text exists, the auto choices are logged, and the user-only items are in USER_ACTIONS.

### S53 — Signing check, build hardening, performance pass
**Tasks:** P11.4 · **Needs:** S52

**Steps:**
1. Confirm the S48 upload keystore and signing config still work, and that both files are git-ignored (`git check-ignore`). If they're missing, regenerate them per §0.6 and log it.
2. R8/minify with keep rules for the plugins, plus a versioning scheme (versionName and versionCode).
3. Build a release AAB. Size report (per-ABI APK sizes via bundletool if available), and fix any large asset bloat.
4. Low-end performance pass: an emulator profile with 2 GB RAM and a lower-end CPU. Turn on low-power mode features (caustic off, half motes, 30 fps attract mode) automatically when frame times degrade, and record the results.
5. ANR, jank and startup-time check (target cold start under 2.5 s).
6. Commit.

**Exit criteria:** a signed release AAB exists, and the performance results are recorded.

### S54 — Final regression & soft-launch plan
**Tasks:** P11.5, P11.6 · **Needs:** S53

**Steps:**
1. Full test suite, analyze, the conformance test, and a determinism check.
2. Recapture **every** scene and compare it with the reference set, writing a diff summary. Repeat the §9.2 Android check for the key scenes on the emulator. Any regression is fixed here.
3. A manual flow checklist: fresh install, tutorial, Classic, Journey L1–3, Daily, shop (coins), IAP (test), ads (test), settings, resume after kill, offline play (no network: ads and IAP fail gracefully).
4. The soft-launch plan document: countries, KPI targets from P11.6, a monitoring dashboard list (Firebase), a tuning-lever table (Remote Config keys and when to change them) and a 4-week iteration schedule.
5. Write the release notes. Reorganize USER_ACTIONS.md into an ordered **launch checklist** covering every open user item (accounts, IDs, privacy email and hosting, keystore backup, AAB upload, live verifications, optional play-tests), with exact steps for each.
6. Write the final report (`docs/reports/P11.md`). Commit and tag `v1.0.0-rc1` (local tag only; never push).

**Exit criteria:** the launch candidate is ready, every session in PROGRESS.md is ✅ or ⏸, and the launch checklist is complete.

---

## Phase 12 — Post-launch (S55+, created on request)
Each feature (Season Pass, weekly events, cloud save and leaderboards, iOS, localization, new skins) gets its own session block. When the user requests a feature, write its block in this file using the same format **before** starting, log the addition in DECISIONS.md (`user`), and then run it autonomously like any other session.

---

## Coverage check (every task ID → session)
| Task | Session(s) | Task | Session(s) |
|---|---|---|---|
| P0.1 P0.2 P0.4 | S01 | P5.1 | S25, S26 |
| P0.3 P0.5–P0.8 | S02 | P5.2 P5.3 | S27 |
| P1.1 P1.2 | S03 | P5.4 | S26 |
| P1.3 | S04, S05 | P6.1 | S28 |
| P1.4 P1.6 | S05 | P6.2 | S29 |
| P1.5 P1.7 P1.9 | S06 | P6.3 | S30 |
| P1.8 | S03–S06 | P6.4 | S31 |
| P2.1 P2.8 | S07 | P6.5 P6.6 | S32 |
| P2.2 | S08 | P7.1 P7.2 | S33 |
| P2.3 | S09 | P7.3 | S34 |
| P2.4 | S10 | P7.4 | S35, S36 |
| P2.5 | S11 | P7.5 | S37 |
| P2.6 | S12 | P7.6 P7.7 | S38 |
| P2.7 | S07–S13 | P8.1 | S39 |
| P2.9 | S13 | P8.2 | S40 |
| P3.1 | S14 | P8.3 | S41, S42, S43 |
| P3.2 | S15 | P8.4 P8.5 P8.6 | S44 |
| P3.3 P3.6 | S16 | P9.1 | S45 |
| P3.4 P3.5 | S17 | P9.2 | S46 |
| P3.7 P3.8 | S18 | P9.3 | S47 |
| P4.1 | S19, S20 | P9.4 | S48 |
| P4.2 P4.4 | S21 | P10.1 P10.2 | S49 |
| P4.3 | S22 | P10.3 P10.4 | S50 |
| P4.5 | S23 (tool from S06b) | P11.1 | S51 |
| P4.6 P4.7 | S24 | P11.2 P11.3 | S52 |
| P4.8 | S24b | | |
| | | P11.4 | S53 |
| | | P11.5 P11.6 | S54 |
| P1.10 | S06b | | |
