# Progress
**Current session:** S27 — AudioService & wiring   **Phase:** P5   **Status:** in progress (paused by the user 2026-12-22; WIP commit)
**Next action:** Resume S27 at step 8, on the worktree branch. Code is complete and `build/chromatile-s27-debug.apk` holds it. Left, one heavy job at a time: (a) optional, only on mains power: the S24b web benches (`build/web` holds a fresh **profile** build; the first bench run was interrupted, no numbers); (b) `cd tool; npm run capture -- --phase P5 --build` (release build + recapture: the committed `docs/screenshots/P5` images predate the even button grid), view, score ≥ 4; (c) `node audio/web_audio_check.mjs`, `node audio/synth.mjs --check` (not run since the S27 synth changes); (d) `flutter analyze` and the full test suite (last full run 284 Dart + 224 Flutter passed, 1 skipped, before the last Sound Board and silent-notice edits; since then only the audio tests: 18 passed); (e) replace the `@@…@@` placeholders in `docs/reports/P5.md` and in this file, remove the "not ready" note from GATE-S27; (f) commit `S27: …`, stop at the gate. **After that:** wait for GATE-S27 (USER_ACTIONS.md). When it is passed: process the answers (re-make any sound the user names; question (g): snap to the nearest cell), then start S28. S27 was built on the worktree branch `worktree-bridge-cse_01HwzYDkxQ16MpqpgGtmbu4q`, not on `master`: continue from that branch or merge it first. At the start ritual, check power first (`Get-CimInstance Win32_Battery` → BatteryStatus 2, CPU near 1,896 MHz): on mains **for the whole run**, do the open debt below (S24b step 5) first; on battery, go straight to the session. Debt procedure, one heavy job at a time: (1) `flutter build web --profile --no-web-resources-cdn` (`build/web` holds a release build now), then `cd tool; node screenshots/bench_web.mjs --scene storm_bench --last STORM_DISTORT_BENCH` ×2, `--t 1` (no fire), `--t 2` (no Prism), and `--scene chain_bench --last DISTORT_BENCH` ×1 as a check. Last mains-power numbers (2026-11-28): chain 8/752 and 11/826 slow frames, raster p95 10.1/10.4 ms (in budget); storm 74/756, p95 21.0 ms (S24 pacing: 55–68/~900, 16.7–17.6 ms). The PRISM ×4 under-stroke change made since then is unmeasured. If the storm is still over the S24 level, the next candidates are the combo badge number's two blurred shadows (22 px when hot) and the COMBO label's blur. Wave spacing 80 → 100 ms would break `pacing_test` (chain 3+ median 694 vs 700). (2) Emulator storm bench (`flutter build apk --profile --dart-define=SCENE=storm_bench` with the emulator off, APK into `build/s24b/`). (3) Seeded P4 play-test (`-t integration_test/playtest_p4_test.dart`, APK into `build/s24b/`; the seeds are still valid). Write the results into `docs/reports/P4_playtest.md` §2–3 and P4.md, and tick P4.7 if the budget holds. The temporary A/B worktree `D:devchromatile_ab` is outside the project: the user decides whether to remove it (`git worktree remove --force D:devchromatile_ab`).
**Deferred steps (⏸ waiting on USER_ACTIONS):** none
**Partial steps (⚠️, retry at the next start):** none in the current phase. **Debt:** S24b step 5 = S24 step 3 (storm frame profile, web + emulator) and S24 step 5 (device play-test), P4.7 open: host on battery at 798 MHz on 2026-11-28 (D056), 2026-12-04 10:54 (D059), again at the S25 start (2026-12-04 11:17, BatteryStatus 1, 90%, 798/1,896 MHz) and at the S26 start (11:32, BatteryStatus 1, 85%, 798/1,896 MHz); at the S27 start (2026-12-22 15:44, on battery, 798 MHz); on mains for part of S27 (about 16:00–16:35) while the APK was building, on battery again at 16:41 (CPU at 46 %) before the benches could start; run it at the first start on mains power
**Blocked tests (skipped after the cap):** none
**Open human gate:** none yet (GATE-S27 is written, it opens when S27 is finished)

## Session checklist   (✅ done · ⏸ done except deferred user steps · ⚠️ partial · [ ] not started)
- ✅ S01 — Tool check & install, project creation, memory files (P0.1 P0.2 P0.4)
- ✅ S02 — Dependencies, lints, folder layout, test guards, tooling, smoke test (P0.3 P0.5 P0.6 P0.7 P0.8)
- ✅ S03 — Models, piece catalog, RNG (P1.1 P1.2)
- ✅ S04 — GameEngine: resolution steps 1–7 (place, fusion, lines, clear, bursts) (P1.3 (part 1))
- ✅ S05 — Scoring, streak, meter, Prism Piece, steps 8–12, GameConfig, Undo (P1.3 (part 2) P1.4 P1.6)
- ✅ S06 — PieceGenerator, BotPlayer, determinism (P1.5 P1.7 P1.8 (top-up) P1.9)
- ✅ S06b — Rules simulation & rules gate (P1.10)
- ✅ S07 — Design tokens, fonts, motion constants, scene harness & capture pipeline (P2.1 P2.7 (skeleton) P2.8)
- ⚠️ S08 — Living Sky background (P2.2)
- ⚠️ S09 — Candied Glass block skin & SkinAtlas (P2.3)
- ✅ S10 — Live shaders: caustic shimmer, Gem crystal, Prism Piece dispersion (P2.4)
- ✅ S11 — Board slab, rim, wells, ice & stone, placement preview look (P2.5)
- ✅ S12 — UI kit (P2.6)
- ✅ S13 — Phase 2 visual review & look lock (P2.7 (completion) P2.9) 🚦 GATE-S13
- ✅ S14 — Game wiring, board & tray components, game screen layout (P3.1)
- ✅ S15 — Drag & drop (P3.2)
- ✅ S16 — EventPlayer, placement squash, line clear VFX, particles (P3.3 P3.6)
- ✅ S17 — HUD, score feedback, danger state, game over, basic results (P3.4 P3.5)
- ✅ S18 — Phase 3 review, profiling, automated play-test (P3.7 P3.8) 🚦 GATE-S18
- ✅ S19 — Hitstop system, Gem Fusion VFX, Prism Clear VFX (P4.1 (part 1))
- ✅ S20 — Gem Burst & chain reactions (P4.1 (part 2))
- ✅ S21 — Prism Meter, Prism Piece flow, Pristine (P4.2 P4.4)
- ✅ S22 — Streak system visuals (P4.3)
- ✅ S23 — Balancing re-run & tuning proposal (P4.5)
- ⚠️ S24 — Phase 4 review, tuning, performance, automated play-test (P4.6 P4.7) 🚦 GATE-S24
- ⚠️ S24b — GATE-S24 feedback: pacing pass & chain callout (P4.8, + S24 steps 3 and 5 retry)
- ✅ S25 — Synth engine & SFX set (P5.1 (SFX))
- ✅ S26 — Ambient music & loudness (P5.1 (music) P5.4)
- [ ] S27 — AudioService & wiring (P5.2 P5.3) 🚦 GATE-S27
- [ ] S28 — Navigation, Prism Wipe transition, modals (P6.1)
- [ ] S29 — Home screen (P6.2)
- [ ] S30 — Pause, full Results, Settings, Credits (P6.3)
- [ ] S31 — SaveService & exact resume (P6.4)
- [ ] S32 — Tutorial, first-time help & Phase 6 review (P6.5 P6.6) 🚦 GATE-S32
- [ ] S33 — Level schema, loader, goals, Journey HUD (P7.1 P7.2)
- [ ] S34 — Level generator & validator tools (P7.3)
- [ ] S35 — Levels 1–20 (P7.4 (part 1))
- [ ] S36 — Levels 21–40 & difficulty chart (P7.4 (part 2))
- [ ] S37 — Journey map screen & level cards (P7.5)
- [ ] S38 — Daily Puzzle & Phase 7 review (P7.6 P7.7)
- [ ] S39 — Wallet, coin earning, daily login, achievements, Trophies (P8.1)
- [ ] S40 — Power-ups (P8.2)
- [ ] S41 — Skins batch 1: Ceramic Glaze, Paper Craft (P8.3 (part 1))
- [ ] S42 — Skins batch 2: Starlight & skin set review (P8.3 (part 2))
- [ ] S43 — Board themes (P8.3 (part 3))
- [ ] S44 — Coin shop, equip flow, economy simulation, Phase 8 review (P8.4 P8.5 P8.6)
- [ ] S45 — Store service (IAP) (P9.1)
- [ ] S46 — Ad service, AdPolicy, consent (P9.2)
- [ ] S47 — Real-money shop, Remove Ads, starter pack, rewarded flows (P9.3)
- [ ] S48 — Store setup docs, upload key, secrets wiring (P9.4)
- [ ] S49 — Firebase setup (conditional) & analytics (P10.1 P10.2)
- [ ] S50 — Remote Config & Crashlytics (P10.3 P10.4)
- [ ] S51 — App icon & splash (P11.1)
- [ ] S52 — Store graphics, listing copy, privacy policy, compliance answers (P11.2 P11.3)
- [ ] S53 — Signing check, build hardening, performance pass (P11.4)
- [ ] S54 — Final regression & soft-launch plan (P11.5 P11.6)

## Last session handoff
S27: step 1 ✅ · step 2 ✅ · step 3 ✅ · step 4 ✅ · step 5 ✅ · step 6 ✅ · step 7 ✅ · step 8 ⚠️ (paused: see Next action) · step 9 not open yet
- Steps 1, 3, 4: `lib/services/audio/` (service, player backend, Web Audio backend, silent backend); danger = crossfade to the pre-rendered `music_game_low.ogg`; `soundVolume` / `musicVolume` in Settings (UI in S30); `duck()` / `unduck()` for ads (S46) (D062).
- Step 2: `lib/game/sound_map.dart` (exhaustive over `GameEvent`), cues on the `EventTimeline`; UI actions through `lib/ui/kit/ui_feedback.dart`.
- Step 5: @@TESTS@@
- Step 6: `docs/reports/P5_mix.md`, `P5_loudness.md`, `tool/audio/web_audio_check.mjs`; Android checked on the emulator (loop, chain with 6–7 voices, danger crossfade, silent mode, background pause). Nobody has listened yet.
- Step 7: `lib/debug/sound_board.dart` (scene `sound_board`; the pause button in debug builds until S30 replaces it).
- Step 8: `build/chromatile-s27-debug.apk`, release web build, `docs/reports/P5.md`.
- Found, not changed: a drop held about midway between cells is refused (§4.1 "within 0.5 cell"); asked as GATE-S27 (g).
## Task checklist
### Phase 0 — Environment, Project & Memory Files
- [x] P0.1 Check the tools: `flutter doctor -v`, Android SDK and emulator, JDK 17, Node ≥ 18, git. …
- [x] P0.2 Use the §0.6 org (`com.chromatilestudio`). Run `flutter create --org com.chromatilestudio` …
- [x] P0.3 Add the dependencies from §8.1, the strict `analysis_options.yaml` (flutter_lints plus …
- [x] P0.4 Create `CLAUDE.md`, `PROGRESS.md` (§11.1, with all task IDs from §10), `DECISIONS.md` …
- [x] P0.5 Write `test/arch/pure_core_test.dart`, which fails if `lib/core/**` imports `package:flutter` …
- [x] P0.6 Write a `test/spec/spec_conformance_test.dart` skeleton and fill in the §3.2/§3.3 token …
- [x] P0.7 `npm init` in `tool/` and install Playwright (Chromium only).
- [x] P0.8 Smoke test: the app runs on Chrome and on the Android emulator showing a `bgDeep` screen with …
### Phase 1 — Core Rules Engine (pure Dart)
- [x] P1.1 Models: `ChromaColor`, `CellKind`, `Cell`, `BoardState`, `PieceShape` (the full catalog from …
- [x] P1.2 `Rng` (xorshift128+, serializable state).
- [x] P1.3 `GameEngine.place` implementing the exact resolution order in §2.4, with `ResolutionResult` …
- [x] P1.4 `ScoreCalculator` (§2.5), `StreakTracker` (§2.7), `PrismMeter` and `PrismPiece` (§2.6).
- [x] P1.5 `PieceGenerator` (§2.8) with the mercy rule and color weighting.
- [x] P1.6 `GameConfig` with every number from §2. Add the §2 asserts to the spec conformance test.
- [x] P1.7 `BotPlayer`: `greedy` (best immediate score) and `heuristic` (score plus board-health features: …
- [x] P1.8 Tests (≥ 70): every resolution step, simultaneous row and column clears, fusion scan order, …
- [x] P1.9 Determinism test: the same seed and the same moves produce the same event log hash, across 100 …
- [x] P1.10 Rules simulation gate (S06b), run **before any visual work** so that a broken core loop is …
### Phase 2 — Visual Foundation (the look gets locked here)
- [x] P2.1 `tokens.dart`, `motion.dart`, `typography.dart` (bundle Unbounded and Outfit). Complete the …
- [x] P2.2 `sky.frag` Living Sky background with motes and parallax (§3.7), plus the reduce-motion variant.
- [x] P2.3 `BlockSkin` interface and the `candyGlass` skin (all 7 layers from §3.4), with `SkinAtlas` baking.
- [x] P2.4 `caustic.frag` shimmer, `gem_sweep.frag` for the Gem crystal (§3.5), and `dispersion.frag` for …
- [x] P2.5 Board slab, rim light, outer glow and empty wells (§3.6). Render ice, stone and cracked stone …
- [x] P2.6 UI kit (§6.1): GlassButton, GlassPanel, ChromaIcon set, CoinCounter, Toggle, Slider.
- [x] P2.7 `SceneHarness` with the scenes `board_empty`, `board_midgame` (all 5 colors, 2 gems, ice and …
- [x] P2.8 `capture.mjs` (§9.2), including a deuteranopia simulation pass and the contact sheet.
- [x] P2.9 Run the §9.3 self-review and iterate until every score is ≥ 4.
### Phase 3 — Playable Classic (with real visuals)
- [x] P3.1 `ChromatileGame` (Flame) wiring the engine to `BoardComponent` and `TrayComponent`.
- [x] P3.2 `DragController`: finger offset, spring follow, snap preview with ghost cells, preview of the …
- [x] P3.3 `EventPlayer`: plays `ResolutionResult` events on a timeline, plus place squash and line clear …
- [x] P3.4 HUD: score count-up with fixed-width digits, best score, floating score text, best-score chase …
- [x] P3.5 Danger state (§4.5) and the game over sequence plus a basic results screen (§4.6).
- [x] P3.6 Pooled particle system within the budget (§4.9).
- [x] P3.7 Scenes: `drag_preview`, `line_clear_t120`, `danger_state`, `game_over_results`. Run the §9 …
- [x] P3.8 A profile build on the emulator: report frame times.
### Phase 4 — Color Alchemy Mechanics & VFX
- [x] P4.1 Gem Fusion VFX, Prism Clear (with hitstop, spectral beam and sky tint), and Gem Burst (with …
- [x] P4.2 Prism Meter UI (the 3 facet arc), the spark flight, and Prism Piece arrival and placement.
- [x] P4.3 Streak: combo badge, rim intensity, `rim_fire.frag` at streak 4 or more, and the streak-break …
- [x] P4.4 Pristine sequence.
- [x] P4.5 Re-run `tool/simulate.dart` (built in P1.10) with the rules as they now stand, including any …
- [x] P4.6 Scenes `prism_clear_t150`, `gem_burst_t200`, `combo_streak5`, plus motion strips for each. Run …
- [ ] P4.7 Profile a 3-depth chain and confirm the §4.9 budget.
- [x] P4.8 Pacing pass from the GATE-S24 feedback (S24b, D057): cut the waits before the next drop to about half, plus a "CHAIN ×N" …
### Phase 5 — Audio
- [x] P5.1 `tool/audio/synth.mjs` generates every SFX from the §5 list, plus the 2 ambient loops. (SFX done in S25; loops in S26)
- [x] P5.2 `AudioService`: pooled SFX, pentatonic streak note mapping, music low-pass in the danger state, …
- [x] P5.3 Wire every game event to its sound.
- [x] P5.4 Loudness normalization report; licenses logged.
### Phase 6 — App Shell: Home, Menus, Save, Tutorial
- [ ] P6.1 Navigation with the Prism Wipe transition, and modals with backdrop blur.
- [ ] P6.2 Home screen: glass block logo, attract-mode bot game behind a blur, buttons, dock, daily chest …
- [ ] P6.3 Pause, full Results (with stats), Settings (every option from §6.4, all working), …
- [ ] P6.4 `SaveService`: versioned `SaveData`, migrations, corruption fallback (backup file), save after …
- [ ] P6.5 Interactive tutorial in 3 steps on a preset board: (1) drag and clear a line, (2) complete a …
- [ ] P6.6 Scenes `home`, `settings`, `tutorial_step2`, and the full results screen. Run the §9 protocol.
### Phase 7 — Journey & Daily Puzzle
- [ ] P7.1 Level JSON schema: `{id, preset: [[cell codes]], goals: [...], moveLimit?, stars: [s1, s2, s3],` …
- [ ] P7.2 Level goal tracking and the Journey HUD variant (goal chips with progress rings, moves left).
- [ ] P7.3 `tool/level_gen.dart` (template plus mutation generator) and `tool/level_validate.dart` (the …
- [ ] P7.5 Journey map screen (constellation path, parallax, node states) and the level intro and outro cards.
- [ ] P7.6 Daily Puzzle: date seed, official first attempt, medals, the `DailyShareCard` (§2.9), streak …
- [ ] P7.7 Scenes `journey_map`, `daily`, and 3 showcase levels. Run the §9 protocol.
### Phase 8 — Economy, Power-ups & Cosmetics
- [ ] P8.1 Coin wallet (in `SaveData`), coin earning (§7.3), daily login 7-day cycle, achievements (≥ …
- [ ] P8.2 Power-ups (§2.10) with their UI, targeting modes, VFX and the engine integration (Undo …
- [ ] P8.3 The 4 skins and 2 board themes from §3.10. Each must pass §9 readability (including the …
- [ ] P8.4 Shop (coin items) with live preview mini-boards, plus equip and unequip.
- [ ] P8.5 `tool/economy_sim.dart`: casual (2 runs/day) and engaged (10 runs/day) profiles. Report the …
- [ ] P8.6 Scenes `skin_<id>` ×4, `theme_<id>` ×2 and `shop_skins`, plus a contact sheet of all skins. …
### Phase 9 — Monetization (IAP + Ads)
- [ ] P9.1 `IStoreService`, an `in_app_purchase` implementation and a `FakeStoreService` for debug and …
- [ ] P9.2 `IAdService` with a `google_mobile_ads` implementation and `FakeAdService`. Includes UMP …
- [ ] P9.3 Real-money shop tab, Remove Ads, the starter-pack trigger and countdown, and rewarded continue …
- [ ] P9.4 Write `docs/STORE_SETUP.md`: step-by-step instructions for the user to create the Play Console …
### Phase 10 — Analytics, Crash Reporting & Remote Config
- [ ] P10.1 Write `docs/FIREBASE_SETUP.md` and add it to USER_ACTIONS. Set up Firebase conditionally: it …
- [ ] P10.2 Event taxonomy: `tutorial_step`, `run_start`, `run_end{score,placements,duration,cause,mode}`, …
- [ ] P10.3 Remote Config for the generator weights, mercy parameters, ad caps, coin rewards and the …
- [ ] P10.4 Crashlytics, with non-fatals for save corruption, purchase errors and shader compile failures.
### Phase 11 — Release Prep (Android)
- [ ] P11.1 App icon: a procedurally rendered Prism Piece crystal plus Gem on the Night Atelier sky, as an …
- [ ] P11.2 Store graphics: a feature graphic (1024×500) and 8 portrait screenshots generated from the …
- [ ] P11.3 Store listing copy (title ≤ 30 characters, short description ≤ 80, long description, …
- [ ] P11.4 Release signing (keystore generated per §0.6; `key.properties` git-ignored; backing them up …
- [ ] P11.5 Final full regression: all tests, all §9 scenes recaptured and compared against the reference …
- [ ] P11.6 A soft-launch plan: 1–2 test countries, KPI targets (D1 ≥ 40%, D7 ≥ 15%, sessions/day …

## Session log
| Date | Tasks | Notes |
|---|---|---|
| 2026-11-13 | S01 — P0.1 P0.2 P0.4 | Steps 1–10 ✅. Toolchain verified, project scaffolded, memory files and git created, emulator boots. Auto decisions D001–D006. No USER_ACTIONS items. Next: S02. |
| 2026-11-13 | S02 — P0.3 P0.5 P0.6 P0.7 P0.8 | Steps 1–9 ✅. Deps, strict lints, §8.2 layout, arch and spec guards, Playwright, smoke app on web and Android. Fixed the AdMob start-up crash with the test App ID (D007) and repaired the emulator snapshot. Auto decisions D007–D009. No USER_ACTIONS items. Phase 0 report written. Next: S03. |
| 2026-11-13 | S03 — P1.1 P1.2 | Steps 1–9 ✅. Immutable models, 37-shape catalog with rotation map, BoardState JSON/ASCII, cross-platform deterministic Rng with seed-42 goldens. Auto decisions D010–D015. No USER_ACTIONS items. Next: S04. |
| 2026-11-13 | S04 — P1.3 (part 1) | Steps 1–9 ✅. GameEvent hierarchy, ResolutionResult, immutable GameState, GameEngine.place steps 1–2 and 4–7 (validate, place, fusion, line detection with purity, clear with ice/stone, burst BFS). 47 tests. Auto decisions D016–D018. No USER_ACTIONS items. Next: S05. |
| 2026-11-13 | S05 — P1.3 (part 2) P1.4 P1.6 | Steps 1–9 ✅. GameConfig with all §2 numbers, ScoreCalculator (exact), StreakTracker, PrismMeter, PrismPiece recolor, engine steps 3 and 8–12 with a placeholder deal, Undo; spec §2 conformance group active. 78 new tests. Auto decisions D019–D024. No USER_ACTIONS items. Next: S06. |
| 2026-11-14 | S06 — P1.5 P1.7 P1.8 (top-up) P1.9 | Steps 1–8 ✅. Resumed uncommitted S06 work: PieceGenerator (mercy rule, color bias, Prism slot, Daily seed), generator wired into the engine with `newGame`/`preview`, BotPlayer greedy + heuristic (weights calibrated, color weights marked), 100-game determinism hashes verified on VM and dart2js (canonical event-log JSON), sample logs report. 63 new tests (253 total). Auto decisions D025–D029. No USER_ACTIONS items. Next: S06b. |
| 2026-11-14 | S06b — P1.10 | Steps 1–9 ✅. Simulator + report tools; 10,000 games per bot; 7/8 targets met, color is strategy (+51.5%); tuned Gem Burst points, burst-cell points and the tier table (D030), determinism hashes re-recorded; Gem-count target missed with no lever able to fix it, gap recorded (D031). P1.md and P1_rules_sim.md written. Auto decisions D030–D032. No USER_ACTIONS items. Phase 1 done. Next: S07. |
| 2026-11-14 | S07 — P2.1 P2.7 (skeleton) P2.8 | Steps 1–9 ✅. Tokens, Motion, Typography + FixedDigitText, Unbounded (variable) and Outfit fonts with licenses, conformance §3/§4 groups (16 tests), scene harness with SceneClock and the web ready flag, `tokens_swatch` scene, Playwright capture pipeline (two sizes, deuteranopia pass, contact sheet), captures viewed. Auto decisions D033–D035. No USER_ACTIONS items. Next: S08. |
| 2026-11-14 | S08 — P2.2 | Steps 1–5, 7, 8 ✅; step 6 ⚠️ (Distinctiveness 3 after 3 iterations, visual_debt.md). Living Sky shader + drawAtlas motes + tilt + reduce-motion, widget and Flame component sharing one renderer, sky scenes captured and reviewed. Measured cost, then baked the nebula noise, moved the flicker to Dart and added a shader warm-up: web 1.5 ms raster, 0 janky frames. Auto decisions D036–D037. USER_ACTIONS: UA-001 (optional real-device benchmark). Next: S09. |
| 2026-11-14 | S09 — P2.3 | Steps 1–5, 7 ✅; step 6 ⚠️ (Distinctiveness 3; tide/orchid under deuteranopia need glyphs — visual_debt.md). BlockSkin interface, Candied Glass with 4 seeded hand-blown variants and §3.4 layers plus glass cues (D038), glyph paths, SkinAtlas with under/body batching and an LRU cache, two scenes captured and reviewed. Auto decision D038. No new USER_ACTIONS items. Next: S10. |
| 2026-11-14 | S10 — P2.4 | Steps 1–7 ✅. Caustic shimmer (one draw per board), Gem crystal with halo and sweep shader, Prism Piece dispersion with rays and sparkles (redesigned twice to win attention), shared noise texture, shader pool, retryable warmed-up loaders; 3 scenes + motion strips reviewed; 8 gems + 64 cells cost 3.4 ms raster on web, 0 janky. Auto decision D039. No new USER_ACTIONS items. Next: S11. |
| 2026-11-14 | S11 — P2.5 | Steps 1–8 ✅. Board layout, renderer from BoardState (baked slab/halo/scratches/wash/wells + live rim, ice/stone atlas, blocks, caustic, gems, fog), engine-driven placement preview, BoardView; 3 scenes captured and reviewed, all scores ≥ 4. Auto decision D040. No new USER_ACTIONS items. Next: S12. |
| 2026-11-14 | S12 — P2.6 | Steps 1–7 ✅. Glass UI kit (button, panel, 16 painted icons, coin counter, toggle, slider with gem knobs), no-Material scroll behavior and arch guard, ui_kit_gallery captured and reviewed against the Never list; full P2 set recaptured. Auto decision D041. No new USER_ACTIONS items. Next: S13. |
| 2026-11-14 | S13 — P2.7 P2.9 | Steps 1–9 ✅. Competitor grid (19 original mocks): board alone read as dark-neon, so the screen was composed with the walnut workbench and gold score (look_midgame) → distinct; full score table, spec-fidelity list, Android check (2 layout bugs fixed), Phase 2 report, provisional reference set. Auto decision D042. USER_ACTIONS: GATE-S13 opened. Stopped at the gate. |
| 2026-11-14 | S14 — P3.1 | GATE-S13 passed (user: "yes you can start"); look locked (D043). Steps 1–8 ✅. ChromatileGame with engine wiring and result/state streams, Board and Tray components on shared renderers, GameScreenLayout (§6.2 regions, safe area, left-handed), game screen with HUD overlay and hidden power-up row, Riverpod session/settings/best providers, debug tap-to-place, `game_screen_layout` scenes captured and reviewed. Auto decision D044. No new USER_ACTIONS items. Next: S15. |
| 2026-11-14 | S15 — P3.2 | Steps 1–9 ✅. DragController (pickup, critically damped spring, finger offset, snap with hysteresis, engine preview with 60 ms ghost fade, drop + landing, arc return, multi-touch, off-screen, app pause, small screens), DragLayer, debug taps removed; Flame drag-update offset bug found by a real-gesture test and worked around; `drag_preview` scene + motion strip reviewed. Auto decision D045. No new USER_ACTIONS items. Next: S16. |
| 2026-11-20 | S16 — P3.3 P3.6 | Steps 1–7 ✅. EventTimeline (pure, one clock from the drop) + EventPlayer (concurrent timelines, §8.4 input lock), placement squash ripple, tray deal pop-in (elasticOut, 70 ms stagger), line clear (18 ms outward stagger, flash/scale/turn/fade, beams, shake by line count), pooled particles (400, shards + additive sparks, 2 draw calls), HapticsService; timeline tests; `line_clear_t120` + motion strip reviewed, all scores ≥ 4; peak 179/400 particles. Auto decision D046. No new USER_ACTIONS items. Next: S17. |
| 2026-11-20 | S17 — P3.4 P3.5 | Steps 1–8 ✅. Score count-up with digit ticks (game clock), floating score text in 3 sizes with 6/8 and 7/8 tags and the odd-cell flash, best-score ghost line and once-per-run NEW BEST confetti, danger pulse (+ music hook), game-over sequence (desaturate, row-by-row fall, spring card), basic results card with RunStats and Replay, best score in shared_preferences; full start → game over → replay loop tested; `danger_state` and `game_over_results` + strip reviewed (1 fix iteration), all scores ≥ 4. Auto decision D047. No new USER_ACTIONS items. Next: S18. |
| 2026-11-20 | S18 — P3.7 P3.8 | Steps 1–8 ✅. P3 scenes + 4 feel strips recaptured and scored (all ≥ 4); real-gesture play-test 20/20 runs (589 drags on target, replays equal); frame profile on emulator (overhead-dominated) and web profile (1/692 frames over budget after the new VfxWarmUp; first-placement hitch → S24); P3_playtest.md and P3.md written; debug APK + web build for the user. Auto decision D048. USER_ACTIONS: GATE-S18 opened. Stopped at the gate. |
| 2026-11-20 | S19 — P4.1 (part 1) | Steps 1–7 ✅. GATE-S18 feedback processed (no change, D049). Hitstop (nested, capped, game time only), Gem Fusion VFX (slide, flash, 0.8→1.08→1.0 pop, glow ring), Prism Clear VFX (70 ms freeze, spectral beam splitting into 5 bands above the particles, rainbow shards, sky tint, PRISM ×4), warm-up extended; 14 new tests; `gem_fusion_t140` and `prism_clear_t150` + strips reviewed, all scores ≥ 4 (prism: 3 iterations). Auto decision D050. No new USER_ACTIONS items. Next: S20. |
| 2026-11-20 | S20 — P4.1 (part 2) | Steps 1–8 ✅. `ripple.frag` post-process (`GameLayer`: Impeller image filter on Android; web exact for frozen scenes, overlay live), Gem Burst waves with per-wave hitstop, crystal swell/shatter, 4 beams, ripple, chromatic aberration, chain timing + stored pitch; depth-3 `gem_burst` scene and live `chain_bench`; 13 new tests (405); ScoreTicker build-time notify bug fixed; `gem_burst_t200` + strip reviewed (3 iterations, all ≥ 4), Android capture matches; web chain 6/1017 frames over budget (first use only). Auto decision D051. USER_ACTIONS: UA-002 (optional real-phone chain bench). Next: S21. |
| 2026-11-27 | S21 — P4.2 P4.4 | Steps 1–7 ✅. Resumed the WIP checkpoint; fixed 3 stop-less gradients and the Pristine-affected S16 test. Prism Meter (3 crystal facets on a brass arc), charge sparks, full hold and discharge, Prism Piece arrival with rainbow dust, 40 ms/cell recolor wave gating the move, Pristine (gold flash, slow shockwave, gold-glass lettering); 5 scenes + 4 strips reviewed, all ≥ 4; 13 new tests (418). Auto decision D052. No new USER_ACTIONS items. Next: S22. |
| 2026-11-27 | S22 — P4.3 | Steps 1–7 ✅. Streak cue on the game clock, StreakDisplay, combo badge (punch, crack-and-fall), rim gold 20→100% with glow, `rim_fire.frag` clockwise ember fire at 4+, 600 ms cooling, sky warmth (16% max); 7 scenes + 3 strips + levels montage reviewed, all ≥ 4 (3 iterations); 14 new tests (432). Auto decision D053. No new USER_ACTIONS items. Next: S23. |
| 2026-11-27 | S23 — P4.5 | Steps 1–7 ✅. Committed the finished S22 first. Re-ran the 10,000-game sims (identical to S06b: 7/8 targets, Gems 22), histogram, Daily medal thresholds 10,100/18,000/28,200/41,400 (current config), 6-set sweep with color on/off, new `tool/sim_rank.dart`, ranked candidates: c4 (harder tier table) for S24, c1 as fallback; Gem gap is structural (one per ~3.7 placements). No GameConfig change. Auto decision D054. No new USER_ACTIONS items. Next: S24. |
| 2026-11-28 | S24 — P4.6 P4.7 | Steps 1, 2, 4, 6, 7 ✅; steps 3, 5 ⚠️ (laptop on battery, CPU throttled: emulator ~1 fps). Tier table c4 applied and confirmed (7/8 targets), Daily medals from the run, hashes re-recorded; P4 scenes + strips recaptured (all ≥ 4); reference set byte-identical; storm_bench (chain + Prism + fire) and seeded P4 play-test built, device runs deferred to mains power; Phase 4 report. Auto decisions D055–D056. USER_ACTIONS: GATE-S24 opened. Stopped at the gate. |
| 2026-12-04 | S24b — P4.8 (+ S24 steps 3/5 retry) | Steps 1–4, 6 ✅; step 5 ⚠️ (host on battery again, 798 MHz). Pacing test + D058 pacing (waits about halved, all four targets met), CHAIN ×N callout, cheaper callout and PRISM text (web chain back in budget on mains power: 8/752, p95 10 ms; storm 74/756, p95 21 ms, re-bench pending), P4 scenes and strips recaptured (all ≥ 4), P4.md and P4_playtest.md updated, release web build. Auto decisions D058–D059. No new USER_ACTIONS items. Next: S25 (retry S24b step 5 first, on mains power). |
| 2026-12-04 | S25 — P5.1 (SFX) | Steps 1–7 ✅. Host on battery at the start: S24b step 5 logged as debt (D059, P4.7 open). Node synth (additive/FM/noise/filters/convolution reverb, seeded, `--check` byte-identical), 19 JSON recipes, 20 §5 SFX + 10 pentatonic chimes (C5–A6) in `assets/audio/sfx/`, SFX list report + HTML preview, spectrograms checked, asset guard test (472 tests). Auto decision D060. No new USER_ACTIONS items. Next: S26. |
| 2026-12-04 | S26 — P5.1 (music) P5.4 | Steps 1–5 ✅ (analyze 0 issues, 477 tests passed, 1 skipped). Host on battery at the start: S24b step 5 stays debt (P4.7 open). Generative ambient composer (pad, celesta, marimba, glass, stereo hall), 2 sample-periodic loops folded at a quiet wrap, OGG Vorbis q5 bit-exact (menu 109.7 s, game 96 s); BS.1770 meter matching ffmpeg; music −16.0 LUFS, SFX −12 LUFS momentary max peak-safe with ≤ 6 dB limiting and shared family levels; seam checks pass on the decoded files; P5_loudness.md; audio tests (music OGG length, SFX loudness rule). Auto decision D061. No new USER_ACTIONS items. Next: S27. |
| 2026-12-22 | S27 — P5.2 P5.3 🚦 | Paused at step 8 by the user; steps 1–7 done, final checks pending (@@SHORT@@). AudioService with native, Web Audio and silent backends; every GameEvent and UI action mapped; chain waves +2 semitones; danger low-pass by crossfade; volumes, silent mode, ducking hook; mix and browser checks; Android checked on the emulator; Sound Board; APK and P5.md. S24b step 5 stays debt (bench interrupted). Auto decision D062. Next: resume S27 at step 8. |
