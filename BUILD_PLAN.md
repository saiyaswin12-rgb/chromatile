# Chromatile — Master Build Spec & Phased Plan

> **This file is the single source of truth for WHAT to build.** `SESSIONS.md` defines HOW and WHEN: 56 session blocks (S01–S54 plus S06b and S24b). Every Claude Code session must follow both exactly.
>
> **How to use:** open Claude Code in this folder and say one of these:
> - `Read BUILD_PLAN.md §0 and SESSIONS.md, then run Phase 0.` Runs every session of one phase back to back without stopping, then stops at the phase end with a report.
> - `Read BUILD_PLAN.md §0 and SESSIONS.md, then run all remaining phases.` Runs from the current session to S54, pausing only at the five human gates (§0.5).
> - `Follow the Session Protocol and run the next session.` Runs one session.
> - Or run `run-sessions.ps1`, which starts one fresh Claude Code context per session and stops at each human gate.
>
> The build is **autonomous** (§0.5): Claude never stops to ask questions. The only planned pauses are the five **human gates** (after S13, S18, S24, S27 and S32), where you look at, play or listen to the game before more work is built on top of it. Open questions get the defaults in §0.6, and anything only you can do goes into `USER_ACTIONS.md` without blocking progress. You can steer at any time by writing in `FEEDBACK.md`.
>
> *"Chromatile" is a working title. S52 checks that the name is free on the stores before launch.*

---

## Table of Contents
- §0 Session Protocol, Anti-Drift Rules, Autonomous Mode & Default Decisions ← read first, every session
- §1 Product Vision & Pillars
- §2 Gameplay Spec (exact rules and numbers)
- §3 Art Direction & Visual Identity (exact tokens)
- §4 Motion, VFX & Feel Spec (exact timings)
- §5 Audio Direction
- §6 UI / Screen Spec
- §7 Monetization Spec
- §8 Tech Architecture & Glossary
- §9 Visual Quality Protocol
- §10 Phases (task IDs + Definition of Done)
- §11 Templates (PROGRESS.md, DECISIONS.md, phase report)
- **SESSIONS.md:** the session-by-session execution plan (separate file)

---

## §0 Session Protocol & Anti-Drift Rules

### 0.1 Project memory files (created in Phase 0, never deleted)
| File | Purpose | Who edits |
|---|---|---|
| `BUILD_PLAN.md` | The spec (this file) | Changed only through §0.6 defaults, §0.5 auto-tuning rules or user instructions in FEEDBACK.md. Every change is logged in DECISIONS.md |
| `SESSIONS.md` | Execution plan: S01–S54 plus S06b and S24b, one block per session with steps and exit criteria | Same rule as BUILD_PLAN.md |
| `PROGRESS.md` | Current session, session and task checklists, next action, handoff, session log | Claude, at the end of every session |
| `DECISIONS.md` | Numbered log of every spec, tuning or default decision, each tagged `auto` (Claude, per §0.5/§0.6) or `user` | Claude |
| `USER_ACTIONS.md` | Things only the user can do (accounts, uploads, real devices, backups), each with exact steps, why it's needed, which session added it, and status. **Never blocks progress** | Claude adds items; the user ticks them |
| `FEEDBACK.md` | The user's notes and change requests at any time, which take priority over defaults | The user writes; Claude marks each item processed with a DECISIONS ID |
| `CLAUDE.md` | Short pointer: "Read BUILD_PLAN.md §0 first", plus commands, architecture map and conventions | Claude |
| `ASSETS_LICENSES.md` | Every font, sound or third-party asset, with its source and license | Claude |

### 0.2 Session start ritual (mandatory)
1. Read `CLAUDE.md`, then this file's §0, then `PROGRESS.md`, `DECISIONS.md`, `FEEDBACK.md` and `USER_ACTIONS.md` in full.
2. **Process new FEEDBACK.md items first.** Small fixes are done right away. Spec changes are applied to BUILD_PLAN.md and SESSIONS.md and logged as `user` decisions. Large items become an extra session block (e.g. `S18b`) inserted into SESSIONS.md and PROGRESS.md. Mark each item processed.
3. Find the current session ID in PROGRESS.md (the first one not ✅, or a recorded "Resume S<NN> at step X"). Read **that session's block** in `SESSIONS.md` and the spec sections its **Read** line lists.
4. Check that the sessions listed under its **Needs** line are ✅ or ⏸ (deferred user action). If one isn't, run the missing session first. If a **human gate** (§0.5) is open (its `GATE-S<NN>` item in USER_ACTIONS.md is unticked and not waived), do no further work: report that the gate is waiting and stop.
5. Run `git status`, `git log --oneline -10`, `flutter analyze` and `flutter test`. If anything is red, fix it before starting new work.
6. State in one line: **`Session S<NN> — <title>. Tasks: … Spec: …`** Then work through the session's Steps in order.

### 0.3 Session end ritual (mandatory)
1. `flutter analyze` reports 0 issues and `flutter test` is all green.
2. Update `PROGRESS.md`. Fill in the **handoff checklist**: every step of the session marked ✅ / ⚠️ partial (with reason) / ❌ not done (with reason). Tick the finished task IDs, write the **exact next action** (the next session ID, or "Resume S<NN> at step X"), and add a session-log line (date, session, steps done, notes).
3. Commit (`git add -A && git commit -m "S<NN>: <summary>"`). Never push unless asked.
4. **In phase or all-phases mode, go straight to the next session's start ritual without stopping.** Re-read the files as step 1 says, even if they still seem to be in context, because the files are the memory. Stop only at the end of the requested scope, at a human gate, or at a §0.5 hard stop. At that point, give a summary: sessions completed, auto-decisions taken (with DECISIONS IDs), new USER_ACTIONS items, and what runs next.

### 0.4 Hard rules
1. **One session block at a time, in order.** Finish a block completely (with its end ritual and commit) before starting the next. Never skip, merge or reorder steps. At the end of a phase (its last session), write the phase report (§11.3) to `docs/reports/`, then continue if the requested scope includes more phases.
2. **Change the spec only through the allowed routes:** §0.6 defaults, §0.5 auto-tuning rules, the S06b rules gate (P1.10), or user FEEDBACK.md items. Each change updates BUILD_PLAN.md or SESSIONS.md, the conformance test and DECISIONS.md together. Silent deviations are bugs.
3. **Spec values live in code in exactly one place:** `lib/core/config/game_config.dart` (gameplay), `lib/theme/tokens.dart` (visual), `lib/theme/motion.dart` (timings) and `lib/services/monetization_config.dart` (ads and IAP). `test/spec/spec_conformance_test.dart` asserts that these match the tables in this file. If a test fails because the code changed, the code is wrong; if the spec was changed, update both the test and DECISIONS.md.
4. **Use the glossary names (§8.3) exactly.** Do not invent synonyms such as `Grid` instead of `BoardState`.
5. **Keep game logic pure.** `lib/core/` must not import Flutter or Flame, which a lint test enforces.
6. **Never use placeholder visuals.** From Phase 2 onward, everything on screen uses the real art system. No default Material look ever reaches the screen (see §3.9 "Never" list).
7. **Visual work isn't done until it passes the §9 protocol**: screenshots captured, viewed by you and scored.
8. **No secrets in git.** Keystores, `key.properties` and real ad or IAP IDs go in git-ignored files, with documented templates committed in their place.
9. **Don't ask; decide.** Never pause to ask the user a question during execution. The five human gates (§0.5) are the only planned pauses, and they are reviews of finished work, not questions. Use §0.6 for listed decisions and the §0.5 decision policy for anything else, and log every such choice in DECISIONS.md as `auto`.
10. **Environment:** Windows 11 and PowerShell. Give commands for PowerShell, or use Git Bash where the plan says so. See §0.7 for the machine profile and the installed toolchain.

### 0.5 Autonomous execution mode
**Decision policy** for anything not covered by the spec or §0.6. Choose the option that best serves, in this priority order:
1. What the spec and the §1 pillars say.
2. The player's experience and long-term retention.
3. Store policy compliance and player trust.
4. **Reversibility:** prefer the choice that is easiest to change later.
5. Industry-standard practice for top-grossing casual puzzle games.
6. Simplicity and maintainability.

Log each such choice as `auto` in DECISIONS.md with a one-line reason. If two options are truly equal, pick the simpler one.

**Iteration caps (prevent endless loops):**
- **Visual self-review:** iterate at most 3 times per scene. Then keep the best-scoring version, log the remaining gap in `docs/reports/visual_debt.md`, and continue.
- **A failing test or bug:** after 5 genuinely different fix attempts, mark the test `skip: 'BLOCKED: <reason>'` with an issue entry in PROGRESS.md, mark the step ⚠️, and continue. Never delete or weaken a test to make it pass.
- **Tuning targets** (simulation and economy): sweep up to 6 parameter sets. Auto-apply the set closest to the target centers with the smallest total change, then update the spec tables, the conformance test and DECISIONS.md (`auto`). If no set meets the targets, apply the closest one and record the gap.

**User-only actions** (accounts, payments, legal identity, real-device testing, uploads, secret backups) are **never blocking**:
- Build everything so it works without them: fake or test services, no-op analytics, test ad IDs, and conditional Firebase setup.
- Add a USER_ACTIONS.md item with exact steps.
- Mark the dependent step ⏸ **deferred**, which counts as complete for the Needs checks.
- When the user ticks an item later, the next session start finishes the deferred step first.

**Tool installs:** install missing development tools yourself (§0.6 lists the methods) instead of asking. Only if an install needs administrator rights or interactive input you can't provide, add it to USER_ACTIONS.md and continue with whatever can be done without it.

**Context limits:** long runs are expected. The files are the memory: because of the end ritual, each session's state is committed before the next session starts. After context compaction, always re-run the start ritual before doing anything else.

**Human gates (the only planned pauses).** A bot can prove the game doesn't crash. It can't tell whether the game looks distinctive, feels good in the hand or sounds good, and Claude scoring its own work is not evidence either. Five sessions therefore end at a gate:

| Gate | After | What the user does (10–20 minutes) |
|---|---|---|
| `GATE-S13` | S13 (look lock) | Looks at `docs/reports/P2.md` and the competitor grid. Does it look like its own game, or like every other dark glowing puzzle? |
| `GATE-S18` | S18 (playable Classic) | Plays the debug APK (or the web build) for 10 minutes. Does dragging, dropping and clearing feel good? Is "one more run" there? |
| `GATE-S24` | S24 (color mechanics) | Plays again. Is color worth chasing? Are Gems and Prism lines understandable without help? Too easy, too hard, too slow? |
| `GATE-S27` | S27 (audio) | Listens on headphones and on the phone speaker, using the debug Sound Board. Anything cheap, harsh or tiring? |
| `GATE-S32` | S32 (tutorial & first-time help) | Hands the game to someone who has never seen it and watches without helping. After the tutorial, do they understand Gems and "7/8"? Do the idle hint and the tips help or annoy? (Added at GATE-S24, D057) |

Gate rules:
- The gate session finishes all of its own work and commits. It then adds the `GATE-S<NN>` item to USER_ACTIONS.md (priority `gate`) with exact steps and 3–5 specific questions to answer, writes it under "Open human gate" in PROGRESS.md, and stops.
- **No session starts while a gate is open** (§0.2 step 4).
- The user passes a gate by ticking its item. Notes go in FEEDBACK.md and are processed by the next start ritual before any new work, like all feedback. If the notes change the look, the reference set is recaptured after the changes.
- The user can waive a gate by writing "waive GATE-S<NN>" (or "waive all gates") in FEEDBACK.md. The §0.6 auto rule then applies alone, and the waiver is logged in DECISIONS.md as `user`.

**Hard stops (the only other reasons to stop early):**
1. A required tool can't be installed and **no** remaining work can proceed without it.
2. Continuing would require one of the actions in the "never" list below.
3. The disk is full or the repository is corrupted.

When a hard stop happens, write it to PROGRESS.md and USER_ACTIONS.md, then stop with a summary.

**Never do, even autonomously:**
- `git push` or force operations, rewriting git history.
- Publishing to any store.
- Creating accounts or spending money.
- Sending the user's personal data to external services.
- Deleting files outside the project folder.
- Disabling tests or lints to get a green build.
- Committing secrets.

### 0.6 Default decisions (used without asking; the user can override any of them via FEEDBACK.md)
| Topic | Session | Default |
|---|---|---|
| Missing tools | S01 | The toolchain is **pre-installed** (§0.7). If anything is missing or broken, reinstall it to the same D:\dev location using the same method: Flutter via `git clone … -b stable`; JDK as the portable Temurin 17 zip; Android command-line tools zip plus `sdkmanager`; ffmpeg via `winget install --id Gyan.FFmpeg -e --source winget --scope user`. **No Android Studio**: it isn't needed and C: has no room for it. |
| Org / application ID | S01 | Org `com.chromatilestudio`, application ID `com.chromatilestudio.chromatile`. It can change freely until the first Play upload. |
| Title | S01 | "Chromatile". S52 checks for conflicts and, if the name is taken, picks the first free name from: Chromatile, Prismatile, Hueforge, Glasswork Blocks, Lumen Tiles. |
| Emulator | S01 | AVD `chromatile_pixel` (Pixel 7 profile, latest Google APIs x86_64 image) |
| Look approval | S13 | Claude's own bar first: every §9.3 score is ≥ 4, or the best version after the iteration cap. Then **GATE-S13** (§0.5). The reference set is locked when the gate passes, or on Claude's bar alone if the gate is waived. |
| Play-tests | S18, S24 | An **automated play-test**: an `integration_test` drives real drag gestures for 20 bot runs, checking for crashes, frame times and motion strips, plus a self-evaluated feel checklist written to `docs/reports/P<N>_playtest.md`. This proves stability, not fun, so each is followed by a human gate (**GATE-S18**, **GATE-S24**; §0.5). |
| Gameplay tuning | S06b, S24 | Auto-tuning rule (§0.5). S06b may also change rules, using the P1.10 lever list. |
| Audio approval | S27 | Objective checks first (every event mapped, loudness targets met, loops seamless, no clipping), then **GATE-S27** (§0.5), because nobody has heard the sounds until then. |
| Daily login rewards | S39 | The §7.3 table |
| Economy tuning | S44 | Auto-tuning rule (§0.5) |
| Prices | S45 | The §7.1 defaults |
| Routing package | S28 | `go_router` |
| Audio format | S25–S26 | SFX as WAV 44.1 kHz 16-bit mono; music as OGG Vorbis q5 (via ffmpeg). If ffmpeg can't be installed, keep WAV and log it. |
| Store, AdMob and IAP IDs | S48 | Use Google's official test ad IDs and FakeStoreService in debug builds. Real IDs are read from a git-ignored secrets file once the user adds them (USER_ACTIONS). Live verification is ⏸ deferred. |
| Firebase | S49–S50 | Everything sits behind interfaces with no-op implementations. Firebase starts up only if `android/app/google-services.json` exists, and the Gradle google-services plugin is applied only if that file exists. DebugView verification is ⏸ deferred. |
| Listing copy | S52 | Claude writes 2 variants, picks the stronger one against a store-optimization checklist, and logs both. |
| Privacy contact email | S52 | Placeholder `{{CONTACT_EMAIL}}` in the policy and settings, plus a USER_ACTIONS item to fill it in. Never put a real address in without the user writing it. |
| Upload keystore | S53 | Generated by Claude with `keytool` (RSA 4096, valid 10,000 days) at `android/keys/upload-keystore.jks`, with a strong random password in `android/key.properties`. Both are git-ignored. USER_ACTIONS item: back up both files in a password manager. Google Play App Signing is used, so a lost upload key can be reset. |
| Store upload | S48, S54 | ⏸ deferred to USER_ACTIONS with exact steps |

### 0.7 Machine profile & toolchain (verified 2026-11-13)
**Hardware:**
- Intel i5-8365U (4 cores / 8 threads, a low-power laptop CPU) with **7.7 GB RAM**. Memory is the tightest resource; close other apps during long runs.
- **C: has only about 13 GB free, so never put caches or builds on C:.** D: has about 83 GB free after the toolchain install.

**Project location:** `D:\dev\Chromatile` (moved from C: because of the space limit).

**Toolchain:** all installed under `D:\dev`, with user environment variables already set.
| Tool | Location / version | Environment variable |
|---|---|---|
| Flutter 3.50.0 stable (Dart 3.14) | `D:\dev\flutter` | on PATH. `flutter config` already points to the JDK and SDK below |
| JDK 17 (Temurin, portable) | `D:\dev\jdk-17` | `JAVA_HOME` |
| Android SDK (command-line tools, platform-tools, emulator, platforms 36 and 37.0, build-tools 36.0.0, 36.1.0 and 37.0.0, **NDK 28.2.13676358**, system image android-36 google_apis x86_64) | `D:\dev\android-sdk` | `ANDROID_HOME`, `ANDROID_SDK_ROOT` |
| AVD `chromatile_pixel` (Pixel 7, android-36 google_apis x86_64, 2 GB RAM, **4 cores**, host GPU, quick boot from the saved `default_boot` snapshot). **Already created**; WHPX acceleration verified | `D:\dev\android-avd` | `ANDROID_AVD_HOME` |
| Pub cache | `D:\dev\pub-cache` | `PUB_CACHE` |
| Gradle cache | `D:\dev\gradle` | `GRADLE_USER_HOME` |
| Playwright browsers | `D:\dev\ms-playwright` | `PLAYWRIGHT_BROWSERS_PATH` |
| npm cache | `D:\dev\npm-cache` | `npm_config_cache` |
| Node 24, npm 11, Git 2.55, Chrome, ffmpeg (winget, user scope) | system | on PATH |

**Verified on 2026-11-13 with a throwaway project:** `flutter build web --release` works (about 3 min); `flutter build apk --debug` works (about 7 min first time, then incremental); the APK installs and launches on the emulator.

**Rules this machine requires:**
1. **Gradle memory:** in `android/gradle.properties`, set `org.gradle.jvmargs=-Xmx3g -XX:MaxMetaspaceSize=768m -XX:+HeapDumpOnOutOfMemoryError`, and set `org.gradle.workers.max=4`. The Flutter template's default of 8 GB exceeds the machine's RAM.
2. **Emulator:**
   - Start it with `emulator -avd chromatile_pixel -no-boot-anim -gpu host`. It quick-boots from the snapshot in about 11 s.
   - **After boot, wait until the guest is calm** (`adb shell uptime` load average below 6, or 90 s at most) before installing or running tests, because the guest catches up on background work right after resuming. A cold boot (snapshot lost) takes about 1 min plus about 6 min to settle; afterwards, save a new snapshot with `adb emu avd snapshot save default_boot`.
   - Window and transition animation scales are 0 to cut overhead. **Never change `animator_duration_scale`**: Flutter reads it as "disable animations" and the motion and VFX would break.
   - If a "System UI isn't responding" dialog appears, send `adb shell input keyevent KEYCODE_ENTER` (that presses Wait), let it settle, and retry.
   - Stop the emulator (`adb emu kill`) when a session no longer needs it.
3. **Never run two heavy jobs at once** (for example a Gradle build while the emulator boots and a web release build runs). Sequence them. Run `cd android; .\gradlew --stop` after Android builds in long runs to free memory.
4. **Main iteration target:** Chrome (web) for UI and visual work. Use the emulator for Android-specific steps, integration tests and profiling.
5. **Performance numbers:** emulator frame times on this CPU are pessimistic. Judge the §4.9 budget with `flutter run --profile` on the emulator and treat frames ≤ 20 ms as passing *if* the same scene is ≤ 16.6 ms on the web profile build. Add a USER_ACTIONS item (optional) for a real-device check.
6. **New shells:** if a tool isn't found in a session, the PATH may be stale. Load it with `$env:Path = [Environment]::GetEnvironmentVariable('Path','User') + ';' + [Environment]::GetEnvironmentVariable('Path','Machine')`, and load the env vars listed above the same way.
7. **Windows settings that can't be changed without admin** (Developer Mode off, LongPaths off) don't affect the android, ios and web targets. Keep paths short, and don't add a Windows desktop target. `flutter doctor` showing ✗ for Visual Studio is expected.
8. **sdkmanager and avdmanager quirks:** this SDK version uses slash-style package IDs with `sdkmanager` (e.g. `platforms/android-36`, `system-images/android-36/google_apis/x86_64`). Semicolon IDs break because the `.bat` wrapper splits on `;`. For `avdmanager -k`, call it through `cmd /c` with the ID in double quotes. **Gradle's automatic SDK install hits the same bug:** a build that fails with "sdkmanager did not install X" means install X manually with the slash ID (e.g. `ndk/<version>`), then rebuild.
9. **Multiple adb binaries** exist on PATH (the SDK's, plus winget's platform-tools and scrcpy's). Always call the SDK one explicitly: `D:\dev\android-sdk\platform-tools\adb.exe`. If devices disappear, run `adb kill-server` with that binary, then retry.

---

## §1 Product Vision & Pillars

**One-liner:** a block-placement puzzle where **color is the strategy**: build single-color lines and fuse gems that set off chain reactions, all in a glowing, hand-crafted world of living glass.

**Pillars (every decision must serve at least one):**
1. **Instantly readable, deeply strategic.** Anyone can play in 3 seconds; mastering colors and gems takes weeks.
2. **Every action feels luxurious.** Each placement, clear and burst gets premium, tactile feedback.
3. **Unmistakable look.** A screenshot must be recognizable as Chromatile at thumbnail size in a grid of 20 block-puzzle games.
4. **Fair and generous.** No dead deals early, honest monetization, and ads only when the player chooses or at natural breaks.

**Target:** ages 13 and up, casual-to-midcore players, portrait orientation, one-handed play, sessions of 3–6 minutes.

---

## §2 Gameplay Spec

### 2.1 Board & cells
- The board is **8×8**. Coordinates are `(row, col)` with `(0,0)` at the top-left.
- `CellKind`: `empty`, `block`, `gem`, `ice`, `stone`, `stoneCracked`.
- `block` and `gem` cells have a `ChromaColor`. `ice`, `stone` and `stoneCracked` are colorless and only appear in Journey presets.
- Every `block` cell also carries a `placementId`: the number of the placement that put it there (all cells of one piece share it; Journey preset cells all use 0). Recoloring never changes it. It exists for the Gem Fusion rule (§2.4 step 4) and for the per-cell look variation (§3.4).
- There is **no gravity**: cells never shift after a clear.

### 2.2 Colors (`ChromaColor`, exactly 5)
| ID | Name | Colorblind glyph |
|---|---|---|
| `ember` | Ember (red-coral) | ▲ triangle |
| `amber` | Amber (gold-orange) | ● circle |
| `verdant` | Verdant (green) | ◆ diamond |
| `tide` | Tide (cyan-blue) | ≈ wave (2 lines) |
| `orchid` | Orchid (violet) | ★ 4-point star |

The exact visual values are in §3.3.

### 2.3 Piece catalog (`PieceShape`)
There is no rotation (only the Rotate power-up turns a piece). Each orientation is its own shape. Shape IDs:

| Tier | Shapes |
|---|---|
| **T1 easy** | `mono` (1), `dominoH`, `dominoV`, `i3H`, `i3V`, `corner3` ×4 orientations (`corner3_a..d`), `o2` (2×2) |
| **T2 mid** | `i4H`, `i4V`, `l4` ×8 (`l4_a..h`, covering L and J in all orientations), `t4` ×4, `s4H`, `s4V`, `z4H`, `z4V`, `rect2x3`, `rect3x2` |
| **T3 hard** | `i5H`, `i5V`, `o3` (3×3), `bigCorner5` ×4 (`bigCorner5_a..d`, a 3×3 L) |

Each piece in a deal gets one color (see §2.8), except the **Prism Piece** (§2.6).

### 2.4 Turn resolution order (`GameEngine.place`), exact and deterministic
1. **Validate.** All target cells are inside the board and `empty`; otherwise reject without changing state.
2. **Place.** Write the cells as `block` with the piece's color and a new `placementId` (§2.1).
3. **Prism recolor.** If the piece is a Prism Piece, do §2.6.
4. **Gem Fusion.** Scan the top-left corners of every 2×2 window, row-major (r 0→6, c 0→6). If all 4 cells are `block` (not gem) with the same color **and they come from at least 2 different placements** (`placementId`), fuse them into one `Gem` (an ID plus its 4 cells, `CellKind.gem`). Fused cells can't be reused in the same scan, so fusion is greedy and non-overlapping. Fusion is not limited to the cells just placed. Because of the two-placement rule, a single piece (`o2`, `o3`, `rect2x3`…) never becomes a Gem by itself: the player has to build one by joining pieces of the same color.
5. **Line detection.** A row or column is full when all 8 cells are non-empty (any kind). It is a **Prism line** when all 8 cells are `block`/`gem` of a single color; ice or stone in the line disqualifies it. Every full line also has a **purity** `p`: the largest number of its cells that share one `ChromaColor` (`block` and `gem` cells count; ice and stone count toward no color). A Prism line is exactly a line with `p = 8`. The color with the most cells is the line's dominant color (ties broken by enum order).
6. **Clear.** For each full line, clear its cells: `block` and `gem` become `empty`, `ice` becomes `empty`, `stone` becomes `stoneCracked`, and `stoneCracked` becomes `empty`. A cell in both a full row and a full column is cleared once.
7. **Gem Burst.** Any gem with at least one cell in a cleared line **bursts**: clear its 2 rows and 2 columns completely (same clear rules as step 6). Gems hit by a burst also burst (BFS), and the chain depth `d` starts at 1 for the first wave. Every gem bursts at most once per turn.
8. **Score** (§2.5).
9. **Streak update** (§2.7).
10. **Prism Meter** charges from three sources in the same turn, which add up: +1 per Prism line, +1 if at least one Gem burst this turn, and +1 if step 6 cleared 3 or more lines. When the meter reaches 3, set `prismPending = true` and subtract 3 (charges beyond 3 stay in the meter). All four numbers live in `GameConfig`.
11. **Tray.** Remove the placed piece. If the tray is empty, deal 3 new pieces (§2.8), and if `prismPending`, the 3rd slot is the Prism Piece.
12. **Game over check.** If no remaining tray piece fits anywhere, the run ends (in Classic this offers Continue; §7.2).

`GameEngine.place` returns a `ResolutionResult` that lists every event in order (placed, recolored, fused, linesCleared with each line's purity and dominant color, gemBurst with depth, scored, streakChanged, meterChanged, dealt, gameOver). **The VFX layer plays back this event list. It never re-derives the rules.**

### 2.5 Scoring (`ScoreCalculator`)
- **Placement:** +1 per cell placed.
- **Line base** by the number of lines `n` cleared in step 6 of the same turn:

| n | 1 | 2 | 3 | 4 | 5 | 6+ |
|---|---|---|---|---|---|---|
| base | 80 | 200 | 360 | 560 | 800 | 1100 + 300×(n−6) |

- **Purity:** each cleared line is worth its share of the base times a factor for its purity `p` (§2.4 step 5): `base/n × purityFactor[p]`. This makes color matter on every clear, not only on perfect lines, and a 7-of-8 line is a visible near-miss.

| p | ≤ 4 | 5 | 6 | 7 | 8 (Prism line) |
|---|---|---|---|---|---|
| purityFactor | 1 | 1.25 | 1.5 | 2 | 4 |
- **Gem Burst:** +100 per gem burst × `(1 + 0.5 × (d − 1))`, plus +3 per cell removed by bursts. (S06b tuned these from 150 and 5; D030.)
- **Pristine** (board completely empty after resolution): +1000.
- **Streak multiplier** applies to everything except placement points: `mult = [1, 1.5, 2, 2.5, 3, 4][min(streak, 5)]`, using the streak *after* this turn's update.
- Round the total down to an integer at the end of the calculation.

### 2.6 Prism Piece
- A 1-cell piece rendered as a rainbow/white crystal (§3.5).
- Recolor rule: it takes the **majority color** among the `block`/`gem` cells in its row, ties broken by `ChromaColor` enum order. If the row has no colored cells, it becomes `ember`. It then recolors every `block` cell in the row to that color. Gems keep their color.
- After recolor, the normal steps 4–12 run, so a full row becomes a Prism line.

### 2.7 Streak (`StreakTracker`)
- A turn that clears ≥1 line sets `streak += 1` and `miss = 0`.
- A turn with no clear sets `miss += 1`. When `miss >= 2`, `streak = 0` and `miss = 0`.
- A streak of 2 or more shows the combo UI (§4.4).

### 2.8 Piece generator (`PieceGenerator`)
- Use the seeded `Rng` (xorshift128+, implemented in core, never `dart:math Random`) so a seed always produces the same game.
- **Tier weights** by current score (S06b tuned the table, D030; S24 auto-tuning applied the S23 candidate c4, D055):

| Score band | T1 | T2 | T3 |
|---|---|---|---|
| 0–1,499 | 0.35 | 0.45 | 0.20 |
| 1,500–4,999 | 0.20 | 0.45 | 0.35 |
| 5,000+ | 0.10 | 0.45 | 0.45 |

  Shapes within a tier are chosen uniformly.
- **Mercy rule:** at least 1 piece of the 3 must fit on the current board. Re-roll the whole deal up to 20 times. In the 0–1,499 band, **all 3** must fit individually (up to 20 re-rolls, then fall back to the "at least 1" rule).
- **Color:** with probability 0.35, pick a color with weight proportional to how often it appears on the board (+1 smoothing). Otherwise pick uniformly. No deal may have all 3 pieces in the same color.
- All the numbers above live in `GameConfig` and can be overridden by Remote Config in Phase 10, with the changes logged.

### 2.9 Modes
1. **Classic:** the endless mode described above, chasing the best score.
2. **Journey:** levels from JSON (§10, Phase 7) with goals (`reachScore`, `burstGems`, `clearIce`, `clearStone`, `prismLines`), an optional `moveLimit`, and star thresholds.
3. **Daily Puzzle:** a Classic variant seeded with `yyyymmdd`, scored like Classic. Everyone in the world gets the same board and deals that day. The first run of the day is the **official attempt**; later runs are practice. The daily streak calendar records each day played.
   - **Medal:** the official score earns none, bronze, silver, gold or prism against fixed thresholds in `GameConfig`: **7,500 / 13,000 / 20,200 / 29,900** (S24: the heuristic bot's p50 / p75 / p90 / p97 scores over 10,000 games with the shipped config, D055; the initial values were 1,500 / 3,000 / 6,000 / 10,000). This gives the score a meaning without any server.
   - **Share card** (`DailyShareCard`): after the official attempt, a Share button opens the system share sheet with an image (the final board in the current skin, the date, score, medal and streak) and a short text line, for example `Chromatile Daily 2026-11-13 · 6,240 · Gold · Prism ×2 · Chain ×3`. It contains no personal data and needs no account. Because the seed is shared, friends can compare the same puzzle.

### 2.10 Power-ups (Phase 8)
| Power-up | Effect |
|---|---|
| `rotate` | Rotate one tray piece 90° clockwise (maps to that shape's orientation) |
| `hammer` | Remove one non-empty cell (a gem cell removes the whole gem without bursting) |
| `shuffle` | Re-deal the whole tray (the mercy rule applies) |
| `undo` | Revert the last placement completely, including score, streak and meter |

Undo is available once per placement and can't be chained.

---

## §3 Art Direction & Visual Identity

### 3.1 Concept: "Night Atelier of Living Glass"
The game takes place on the workbench of a celestial glassmaker at night. Blocks look like **hand-blown candied glass** lit from inside. The board is a **slab of polished obsidian** set into a dusk-violet sky full of slowly drifting light motes. Gems are **faceted crystals** with sweeping internal light. The mood is warm light against deep cool space: luxurious, magical and calm, never noisy.

**Keywords:** luminous, translucent, tactile, jewel-toned, soft volumetric glow, depth.
**Anti-keywords:** flat, sterile, neon-only, cartoon-outline, generic Material, plastic, busy, uniform purple glow, generic space nebula, glass panels on everything, perfectly identical tiles.

**Signature elements.** A dark violet background with glowing glass blocks and gold accents is the most common look for a generated game, so by itself it is not an identity. These three elements are what make the scene read as a physical, hand-made place. All three are mandatory and are scored in §9.3:
1. **Hand-blown imperfection.** No two blocks are identical. Each one has slightly uneven corners, trapped air bubbles and an internal swirl (§3.4), as real blown glass does.
2. **One warm light source.** A glassmaker's lamp sits off-screen at the top-left. Every highlight, shadow and rim light agrees with it, the blocks throw pools of their own color onto the slab, and the scene is warm at the top-left and cool everywhere else instead of evenly violet (§3.4, §3.6, §3.7).
3. **The workbench.** The tray is not a floating panel. It is the dark walnut ledge of the bench with a brass edge strip (§6.2), so the screen is composed as cool night sky above and warm wood below.

### 3.2 Surface & background tokens (`Tokens`)
| Token | Hex | Use |
|---|---|---|
| `bgDeep` | `#0A0718` | Bottom of the background gradient |
| `bgMid` | `#1B1240` | Middle of the background gradient |
| `bgGlow` | `#3B1E6E` | Nebula highlight areas |
| `boardSlab` | `#110C26` | Board surface |
| `boardRim` | `#2C2258` | Board bevel and rim light base |
| `cellWell` | `#181236` | Empty cell recess |
| `cellWellEdge` | `#241B4A` | Empty cell inner-shadow edge |
| `gold` | `#F5C86B` | Primary UI accent, premium elements |
| `goldDeep` | `#B8862E` | Gold shading |
| `textHigh` | `#F4EEFF` | Primary text (never pure white) |
| `textMid` | `#B9AEDB` | Secondary text |
| `textLow` | `#6E6396` | Disabled and hint text |
| `danger` | `#FF5470` | Warnings, near-game-over pulse |
| `lampWarm` | `#FFB877` | The lamp's light: key-light tint on highlights, the slab wash and the sky haze |
| `benchWood` | `#2A1A1C` | Workbench ledge (tray), base tone |
| `benchWoodLight` | `#4A2E2A` | Workbench grain and the lit top edge |

**Never use pure `#000000` or `#FFFFFF` anywhere.**

### 3.3 Chroma palette (each color uses 4 stops)
| Color | `base` | `light` (highlight) | `dark` (shadow) | `glow` (emission) |
|---|---|---|---|---|
| ember | `#FF5A5F` | `#FFB3A7` | `#A3123A` | `#FF7A6B` |
| amber | `#FFB23F` | `#FFE3A1` | `#B5560F` | `#FFC860` |
| verdant | `#2FE39A` | `#B4FFD9` | `#0B7F5A` | `#5CFFB5` |
| tide | `#39B9FF` | `#B5E8FF` | `#1745B5` | `#63CCFF` |
| orchid | `#B76BFF` | `#E5C7FF` | `#5B1FB0` | `#C98CFF` |

### 3.4 Block rendering: "Candied Glass" (default skin), exact layers
For each cell of size `s` (px), with corner radius `0.22·s` and 4 dp gaps between cells, draw these layers bottom to top:
0. **Cast light:** a soft pool of the block's `glow` color at 16% on the slab, offset (0.10·s, 0.14·s) down and to the right (away from the lamp), blur 0.30·s. Neighbouring pools overlap and mix. The atlas sprite is padded by 0.45·s to hold it.
1. **Drop shadow:** offset (0, 0.06·s), blur 0.12·s, `dark` at 55%.
2. **Body:** vertical linear gradient `light`(0%) → `base`(45%) → `dark`(100%).
3. **Inner glow:** radial gradient at the center, `glow` at 35% → transparent at 70% radius (makes the block look lit from inside).
4. **Bevel:** a 0.07·s stroke inset; top-left edge `light` at 70%, bottom-right edge `dark` at 80%.
5. **Specular streak:** a rounded capsule across the top 30%, inset 0.12·s, white-ish (`light` blended with `textHigh`) at 55% fading to 0 downward. It is brightest at its left end (the lamp side) and carries a 20% `lampWarm` tint.
6. **Caustic shimmer** (animated): a fragment shader overlay of soft animated noise at 8% opacity that drifts slowly (period 6 s). It is off in low-power mode.
7. **Colorblind glyph** (when enabled): the glyph from §2.2, centered, size 0.34·s, `dark` at 60%, embossed.

**Hand-blown variation:** bake **4 variants** of every color. Between variants:
- each of the 4 corner radii varies independently within 0.19·s–0.25·s;
- 1–3 trapped air bubbles sit at different positions (circles of 0.03·s–0.06·s, `light` at 35% with a thin `dark` crescent on the lower right);
- one faint internal swirl stroke (`dark` at 12%, 0.05·s wide) follows a different curve;
- the specular capsule's length varies ±10% and its tilt ±4°.

A cell's variant is chosen by a hash of its `(row, col, placementId)`, so a block never changes look while it sits on the board. The differences must be visible on a 1080 px wide screenshot and must never change how the hue reads.

**Performance rule:** pre-bake layers 0–5 and 7 into an image atlas per skin, color, cell size and variant at load time (`SkinAtlas`). Only layer 6 and the effects are drawn live.

### 3.5 Special cells
- **Gem (2×2):** one 2-cell-sized faceted crystal (not 4 blocks) made of 8 triangular facets in alternating `light`/`base`/`dark` shades. A diagonal **light sweep** runs across it every 2.4 s (offset per gem so they don't sync), and a pulsing outer halo uses `glow` at 25–45% with a 1.6 s sine cycle. When it forms, its 4 blocks flow together over 280 ms (§4.3).
- **Prism Piece:** a clear crystal with a rotating rainbow **dispersion** shader made of the 5 chroma colors plus a white core, and tiny orbiting sparkles. It must be the most eye-catching object on screen.
- **Ice:** frosted pale-blue translucent glass (`#CFE9FF` at 55%) with fractal frost-crack lines and a cold fog that breathes slowly.
- **Stone:** dark basalt (`#3A3352` to `#221C38`) with a rough noise texture. `stoneCracked` adds glowing gold cracks (`gold` at 80%).
- **Empty cell well:** recessed, filled with `cellWell` and a 1 px inner shadow in `cellWellEdge`. It is barely visible, so the board reads as one slab with soft dimples.

### 3.6 Board
- A rounded slab (radius 28 dp) in `boardSlab` with a subtle vertical sheen gradient (top 6% lighter).
- **Worked surface:** fine tool-mark scratches (thin arcs at 4% `textHigh`, seeded, static) and a radial wash of `lampWarm` at 10% spreading from the slab's top-left corner. The slab is polished stone on a bench, not a flat UI rectangle. The rim light below is strongest at the top-left for the same reason.
- **Rim light:** a 2 dp outer stroke in a gradient from `boardRim` to `gold` at 20% along the top edge, as if lit from above.
- **Outer glow:** a soft 40 dp `bgGlow` halo at 35% behind the board, so it floats.
- **Placement preview:** ghost cells use the piece's color at 35% with a pulsing 1.5 dp `glow` outline. Lines the placement would complete brighten to 120% luminance and are tinted toward their dominant color in proportion to their purity (§2.4 step 5); a line that would be a Prism line shimmers with the full spectrum. The cells that would form a Gem show a faint 2×2 outline hint.

### 3.7 Background: "Living Sky" (`sky.frag` shader)
- A vertical gradient from `bgMid` at the top to `bgDeep` at the bottom.
- Two slow fbm nebula layers in `bgGlow` (one drifting at 0.01 UV/s, the other at 0.006 UV/s at a different angle) at 30% opacity. Keep them quiet: this is a night sky seen from a workshop, not a space scene.
- **Lamp haze:** a soft radial glow of `lampWarm` at 12% in the top-left corner, with a slow flicker of ±1.5% on a 4 s noise cycle. It is the visible sign of the single light source (§3.1).
- **Light motes:** 40–60 soft bokeh particles in `gold`/`textHigh` at 10–35% alpha, at 3 parallax depths, drifting upward and reacting slightly to device tilt (accelerometer, optional, ±6 px).
- The sky's hue tint reacts to gameplay: a Prism Clear shifts it toward that color for 1.2 s, and a high streak warms it toward gold.
- Reduce-motion mode freezes the nebula and halves the motes.

### 3.8 Typography
- **Display and score:** **Unbounded** (SIL OFL, bundled as an asset), weights 600 and 800.
- **UI body:** **Outfit** (SIL OFL, bundled), weights 400 and 600.
- **Score digits:** rendered in fixed-width cells (each digit centered in a box of the widest digit's width) so the number never jitters while it counts.
- The score has a 2-layer treatment: a fill gradient from `textHigh` to `gold` at 30%, plus a soft `bgGlow` outer glow.
- Record each font file and license in ASSETS_LICENSES.md.

### 3.9 The "Never" list (visual anti-generic rules)
Never ship any of these:
- Default Material widgets visible: AppBar, ElevatedButton look, blue ripples, Material icons, default dialogs, default switches or sliders.
- Flat single-color squares, or blocks with thin black outlines.
- System or default fonts, or emoji used as icons.
- Pure black or white, or grey UI chrome.
- Hard-cut screen transitions or plain fades.
- Static, lifeless screens: every screen has ambient motion (the sky, at minimum).
- Clip-art or stock icon packs: all icons are custom `CustomPainter` glyphs in the glass style.
- Text-only buttons: buttons are glass pills (§6.1).

### 3.10 Skins (cosmetics, all procedural; Phase 8)
Each `BlockSkin` defines a layer recipe like §3.4, including its own 4 hand-made variants and the cast light, and must stay readable (the color hue stays the dominant signal). The launch set is **4 skins that are different materials**, not 8 recolors of one idea:
| ID | Name | Look |
|---|---|---|
| `candyGlass` | Candied Glass | Default (§3.4) |
| `ceramicGlaze` | Ceramic Glaze | Opaque glossy porcelain, crackle-glaze pattern, soft wide specular. Variants differ in the crackle pattern and glaze pooling |
| `paperCraft` | Paper Craft | Layered folded paper with soft paper grain and fold shadows. Variants differ in fold lines and slightly uneven cut edges; on clear, blocks flutter away as paper scraps instead of shards |
| `starlight` | Starlight (premium) | Deep-space body with a parallax starfield inside each block, constellation lines on Gems |

Moved to Phase 12 (post-launch): `neonCircuit`, `auroraIce`, `moltenMetal`, `pixelArcade`.

**Board themes** (`BoardTheme`, each with its own sky shader parameters):
| ID | Name | Look |
|---|---|---|
| `nightAtelier` | Night Atelier | Default |
| `sunkenReef` | Sunken Reef | Teal depths, light god-rays from the top-left (the lamp becomes sunlight through water), bubbles, a pale driftwood ledge |

Moved to Phase 12 (post-launch): `desertObservatory`, `cherryDusk`, `voidRift`.

---

## §4 Motion, VFX & Feel Spec (`Motion`)
All durations are in ms. Curves use Flutter `Curves` names.

### 4.1 Drag & place
| Moment | Spec |
|---|---|
| Pickup | The tray piece scales from 0.62 to 1.0 in 90 ms (`easeOutCubic`), lifts with a shadow growing from 0.06·s to 0.18·s offset, and plays a light haptic |
| Finger offset | The piece is drawn 1.6 cell sizes above the touch point |
| Drag follow | Critically damped spring (stiffness 900, damping 60); never stiff and 1:1 |
| Snap preview | The ghost appears when the piece is within 0.5 cell of a valid spot, then lerps in over 60 ms |
| Drop | 120 ms `easeOutBack` into place, then cells squash 1.0 → 0.88 → 1.06 → 1.0 over 160 ms with a 12 ms ripple stagger outward from the drop center, a light haptic and the `place` sfx |
| Invalid drop | Returns to its tray slot along an arc in 220 ms (`easeOutQuart`) with a soft "tuk" sfx |
| Tray deal | New pieces pop in with a 70 ms stagger, scaling from 0 to 0.62 with `elasticOut` over 380 ms |

### 4.2 Line clear
- **Stagger:** cells clear outward from the placement's center cell at 18 ms per cell distance.
- **Per cell:** a flash to `light` + `textHigh` at 60% for 40 ms, scale to 1.18 and rotate ±6° randomly while fading out over 200 ms (`easeInCubic`). At the same time it emits 6–10 **glass shards** (small triangles in the cell's color with additive glow, gravity 1400 px/s², random spin, lifetime 600–900 ms) and 4 soft glow sparks.
- **Line beam:** a thin horizontal or vertical light beam of the line's dominant color sweeps across the line in 160 ms.
- **Screen shake** by lines cleared: 1 → 0 px, 2 → 3 px, 3 → 5 px, 4+ → 8 px; decays over 220 ms.
- **Haptic:** medium. Sfx as in §5.

### 4.3 Color Alchemy VFX
| Event | Spec |
|---|---|
| **Gem Fusion** | The 4 blocks slide 6% toward the 2×2 center (100 ms), flash white, become the Gem crystal (scale 0.8 → 1.08 → 1.0 over 280 ms with `elasticOut`), send a ring shockwave in `glow`, and play the `fuse` sfx and a medium haptic |
| **Prism Clear** | Hitstop (freeze-frame) for 50 ms (S24b pacing pass, D058; was 70 ms). Then a **spectral beam** sweeps the line over 260 ms: a white core that splits into 5 chroma bands, like dispersion through a prism. Cells shatter into rainbow shards. The sky tints toward the line color (§3.7). Floating text "PRISM ×4" in the line color with a gold outline, plus the `prism` sfx and a heavy haptic |
| **Gem Burst** | Hitstop for 50 ms (plus 10 ms per extra chain depth, capped at 90 ms; S24b, D058: was 90 ms + 30 ms, capped at 180 ms). A **screen-space ripple distortion** shader centered on the gem (radius expanding to 1.5 board widths over 450 ms, strength 0.025). 4 light beams fire along the gem's 2 rows and 2 columns (200 ms). Chromatic aberration of 3 px decays over 250 ms. The first wave goes off 80 ms after the line clear reaches the gem, and each later wave 80 ms after the previous one (S24b: 120 ms after the line had finished clearing); each wave's sfx is pitched up 2 semitones. Heavy haptic |
| **Prism Meter charge** | A spark flies from the charge source (the Prism line, the burst Gem, or the center of a 3-line clear) to the meter crystal along a bezier curve (280 ms; S24b: 420 ms), and the facet lights up with a ping |
| **Prism Piece arrival** | The tray slot opens with a light burst, and the piece descends rotating while rainbow dust trails behind it (400 ms; S24b: 600 ms). A meter that was already full discharges as the piece is dropped |
| **Pristine** | The whole board flashes gold, a slow-motion shockwave plays, and "PRISTINE" is lettered in gold glass over 1.2 s |

### 4.4 Streak / combo
- A combo badge appears at streak 2 or more: "COMBO ×{streak}" in Unbounded 800, with a scale punch from 1.3 to 1.0 over 180 ms.
- **Board rim intensity** rises with streak: rim light from 20% up to 100% gold, then at streak 4+ an animated **ember-fire flow** travels around the rim (a shader that flows clockwise).
- On a streak break, the rim cools down over 600 ms and the badge cracks and falls apart. This is subtle, not punishing.

### 4.5 Score & feedback text
- The score counts up over `min(600, 120 + delta/4)` ms with `easeOutCubic`, and each digit ticks with a tiny vertical scale.
- Floating score text ("+240") rises 60 px and fades over 700 ms in the clear's dominant color. Bigger events use bigger text (3 sizes).
- **Purity callout:** a cleared line with purity 6 or 7 shows a small tag beside its score text, "6/8" or "7/8" in the dominant color, and at 7 the one odd cell flashes `textHigh` for 120 ms before it clears, so the player sees exactly which cell cost them the Prism line. Purity 5 and below shows no tag. This is the game's main near-miss signal; keep it quick and never in the way.
- **Best-score chase:** within 10% of the best score, a thin gold "ghost line" bar appears under the score. Passing the best triggers a confetti glass burst and "NEW BEST" (once per run).
- **Danger state:** when fewer than 2 tray pieces fit, empty wells pulse faintly in `danger` at 8% on a 1.2 s cycle and the music filters down.

### 4.6 Game over
The board desaturates over 600 ms, then the blocks fall away one by one, row by row from the bottom (40 ms stagger, gravity), and the results card slides up with a spring. Never show the result abruptly.

### 4.7 Screen transitions
- **Prism Wipe** (default): a diagonal band of refracted light sweeps across the screen in 420 ms and reveals the next screen.
- **Modals:** scale from 0.92 to 1.0 plus a fade over 220 ms, with a backdrop blur of 12 sigma over the dimmed scene.

### 4.8 Haptics
| Event | Haptic |
|---|---|
| pickup | `selectionClick` |
| place | `lightImpact` |
| clear | `mediumImpact` |
| prism / burst | `heavyImpact` |
| UI tap | `selectionClick` |

All haptics can be turned off in settings.

### 4.9 Performance budget
- 60 fps on a mid-range Android device (target: an emulator profile with 4 GB RAM, Snapdragon 7-class equivalent).
- No frame over 16.6 ms during a 3-depth Gem chain.
- ≤ 400 live particles, using one pooled particle system.
- Impeller is on. All shaders are precompiled. The atlas is baked once per skin change.

---

## §5 Audio Direction
- **Palette:** crystalline glass and soft marimba/celesta tones over a warm ambient pad. Calm and premium, never harsh.
- **Musical combo:** clear sounds are notes in the **C major pentatonic** scale. Each streak level plays one step higher (C D E G A C' D' …), so a chain of combos plays a rising melody.
- **SFX list:** `pickup`, `place` (soft glass tap with 3 random variations), `invalid`, `clear1`..`clear4` (chimes that grow with the line count), `prism` (shimmering upward glass gliss), `fuse` (resonant crystal "shing"), `burst` (deep glass bell plus a shatter shimmer), `meter`, `prismArrive`, `pristine`, `newBest`, `gameOver` (soft descending), `uiTap`, `uiBack`, `purchase`.
- **Music:** 2 generative ambient loops (menu and game), each 90–120 s and seamless. In-game music low-pass filters in the danger state.
- **Production:** synthesize every sound with a Node script (`tool/audio/synth.mjs`: additive and FM synthesis, envelopes, reverb, output 44.1 kHz OGG/WAV). A CC0 source may be used instead if it's clearly better, logged in ASSETS_LICENSES.md. Normalize the mix to −16 LUFS for music and −12 LUFS peak-safe for SFX.
- Separate SFX and Music volume sliders. Audio ducks for ads and follows the device's silent mode.

---

## §6 UI / Screen Spec

### 6.1 UI kit (`lib/ui/kit/`), with no Material visuals
- **GlassButton:** a pill (radius = height / 2) with a translucent `bgGlow` fill and a top specular line. A primary variant has a gold gradient fill and dark text. Pressing it sinks it 3 dp with the shadow shrinking (80 ms), and releasing springs it back.
- **GlassPanel:** a rounded 24 dp panel with 20 sigma backdrop blur, a 1 dp `boardRim` gradient border and an inner top highlight.
- **ChromaIcon:** custom-painted icons (pause, gear, shop bag, trophy, calendar, map, coin, power-ups, sound, haptic, close, back), each with a slight glass shading.
- **CoinCounter:** a spinning gold glass coin icon with fixed-width digits; it pulses when the amount changes.
- **Toggle / Slider:** custom glass pieces with gem-shaped knobs.

### 6.2 Game screen (portrait, safe-area aware)
- **Top HUD (12% of height):** pause on the left; center shows the score (Unbounded 800, 44 sp) with the best score below it (crown glyph, 14 sp, `textMid`); coins on the right.
- **Prism Meter:** 3 crystal facets in an arc centered on the top edge of the board, which fill with spectral light.
- **Board:** width = screen width − 2×18 dp (max 520 dp), centered.
- **Combo badge:** floats at the upper-right corner of the board.
- **Tray (bottom 24%):** 3 equal slots, pieces at 0.62 scale, resting on the **workbench ledge**: a `benchWood` plank across the full width with subtle `benchWoodLight` grain, a 3 dp `goldDeep` brass strip along its top edge, and `lampWarm` light falling on its left side. Pieces cast their colored light (§3.4 layer 0) onto the wood. Power-up buttons sit in a row of 4 small glass circles above the tray, each with a count badge.
- **Left-handed option** mirrors the HUD; the tray stays as it is.

### 6.3 Home screen
- **Logo:** "CHROMATILE" built from glass block letters (each letter a polyomino of chroma cells), with a light sweep every 5 s and gentle bob.
- **Attract mode:** behind the menu, a bot plays a real Classic game on a blurred (sigma 6), dimmed (60%) board, so VFX keep happening in the background.
- A big primary **PLAY** button (gold, with a subtle breathing glow), then **Journey** and **Daily** buttons with an inline streak flame count.
- **Bottom dock:** Shop, Skins, Trophies, Settings.
- A daily reward chest appears with a bounce when a reward is available.

### 6.4 Other screens
- **Journey map:** a vertical winding path through constellation nodes on the sky. Node states: locked (dim star), current (pulsing), completed (1–3 gold stars). Parallax scroll.
- **Daily:** a month calendar of gem tokens (earned days glow), today's challenge card (with today's medal once earned), a streak counter, and the Share button for the `DailyShareCard` (§2.9).
- **Shop:** tabs for Skins, Themes, Coins and Remove Ads. Each skin shows a **live preview mini-board** running a looped clear animation in that skin. Real-money prices come from the store, never hard-coded.
- **Results:** score count-up, best-score comparison, coins earned (with a rewarded "×2" option), stats (lines, prism lines, 7/8 near-misses, gems burst, best streak), Replay (primary) and Home. When the run ended within 15% of the best score, say how close ("312 short of your best"). Replay starts a new run in under 1 second with no extra screens.
- **Settings:** sound, music, haptics, colorblind glyphs, reduce motion, left-handed, hints (the idle hint, P6.5: on for the first 3 runs, then off unless the player turns it on), language, restore purchases, privacy, credits and licenses.
- **Tutorial:** see Phase 6.

---

## §7 Monetization Spec (`MonetizationConfig`)

### 7.1 IAP products (IDs are final; these prices are the defaults, and the user can change them via FEEDBACK.md)
| Product ID | Type | Contents | Default price |
|---|---|---|---|
| `remove_ads` | non-consumable | Removes all interstitials | $3.99 |
| `starter_pack` | non-consumable | remove_ads + 1500 coins + `ceramicGlaze` skin | $4.99 |
| `coins_s` | consumable | 500 coins | $0.99 |
| `coins_m` | consumable | 3,000 coins | $4.99 |
| `coins_l` | consumable | 7,000 coins | $9.99 |
| `coins_xl` | consumable | 16,000 coins | $19.99 |
| `skin_starlight` | non-consumable | Starlight skin | $2.99 |

(`theme_void` returns with the Void Rift theme in Phase 12.)

The starter pack is offered once, on the results screen of the first run on day 2 or later, and is then always available in the shop for 72 h.

### 7.2 Ads
| Placement | Rule |
|---|---|
| `rewarded_continue` | Classic game over, once per run: clears 3 random full-ish rows/cols (the 3 lines with the most filled cells) and re-deals the tray |
| `rewarded_double` | Doubles the coins on the results screen |
| `rewarded_powerup` | One free power-up, at most 3 per day |
| `interstitial` | Only between the results screen and the next run. Never in the first 3 sessions or the first 10 minutes of lifetime play, at most once per 3 completed runs, at least 180 s apart, and never for `remove_ads` owners |
| Banner | None, ever |

- Consent: Google UMP before any ad request. Use Google's official test IDs until the user adds real ones (USER_ACTIONS).
- Rewarded ads are always optional, with a clear value and a skip option.

### 7.3 Coin economy (initial values; tuned in Phase 8)
- Classic run: `floor(score / 50)` coins, capped at 300.
- Journey stars: 20 coins per new star. Daily first run: 50. Daily streak: +10 per streak day, capped at 100.
- Power-up prices: rotate 100, hammer 150, shuffle 120, undo 80.
- Skin prices: `ceramicGlaze` 2,000 coins, `paperCraft` 4,000 coins (`starlight` is IAP only). Theme price: `sunkenReef` 3,000 coins.
- New players start with 2 of each power-up.
- **Daily login 7-day cycle:**

| Day | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| Reward | 100 coins | 1 rotate | 150 coins | 1 hammer | 200 coins | 1 shuffle + 1 undo | 500 coins |

  Missing a day **pauses** the cycle; it doesn't reset it (the fair-and-generous pillar). After day 7, the cycle restarts at day 1.

---

## §8 Tech Architecture & Glossary

### 8.1 Stack
- **Flutter** (latest stable) and **Flame** (latest stable compatible version).
- **Riverpod** for app state. **Fragment shaders** via `FragmentProgram` (`shaders/*.frag`, declared in pubspec).
- **Storage:** `shared_preferences` plus a JSON save file (`SaveData`, with schema `version` and migrations).
- **IAP:** `in_app_purchase`. **Ads:** `google_mobile_ads` with UMP.
- **Firebase:** Analytics, Crashlytics, Remote Config (Phase 10).
- **Audio:** `flame_audio`. **Haptics:** `HapticFeedback`. **Sensors:** `sensors_plus` (optional sky tilt). **Sharing:** `share_plus` (Daily share card).
- **Tooling:** Node with Playwright for screenshots and the audio synth.
- **Targets:** Android first (minSdk 23, target latest), web for previews and screenshots, iOS later.

### 8.2 Folder layout
```
lib/
  main.dart, app.dart
  core/            # PURE DART ONLY
    config/game_config.dart
    model/         # board_state.dart, cell.dart, piece.dart, piece_shape.dart, gem.dart, chroma_color.dart
    engine/        # game_engine.dart, resolution_result.dart, score_calculator.dart, streak_tracker.dart, prism_meter.dart
    gen/           # rng.dart, piece_generator.dart
    levels/        # level.dart, level_goals.dart, level_loader.dart
    bot/           # bot_player.dart (greedy + heuristic, used by tools, attract mode, validation)
  game/            # Flame: chromatile_game.dart, board_component.dart, tray_component.dart,
                   #        drag_controller.dart, vfx/ (event_player.dart, particles.dart, beams.dart, shake.dart, hitstop.dart)
  theme/           # tokens.dart, motion.dart, typography.dart, skins/ (block_skin.dart, candy_glass.dart, …),
                   # skin_atlas.dart, board_theme.dart
  ui/              # kit/, screens/ (home, game, results, journey, daily, shop, settings, tutorial)
  services/        # save_service, store_service (IStoreService), ad_service (IAdService),
                   # analytics_service, audio_service, haptics_service, remote_config_service, monetization_config.dart
  debug/           # scene_harness.dart (deterministic scenes for screenshots)
shaders/           # sky.frag, caustic.frag, dispersion.frag, ripple.frag, rim_fire.frag, gem_sweep.frag
assets/            # fonts/, audio/, levels/
tool/              # simulate.dart, level_gen.dart, level_validate.dart, economy_sim.dart,
                   # screenshots/ (capture.mjs), audio/ (synth.mjs)
test/              # core/, game/, ui/, spec/spec_conformance_test.dart, arch/pure_core_test.dart
docs/              # screenshots/<phase>/, reports/<phase>.md
```

### 8.3 Glossary (exact names; no synonyms)
`BoardState`, `Cell`, `CellKind`, `ChromaColor`, `PieceShape`, `Piece`, `Tray`, `TraySlot`, `Gem`, `GameEngine`, `GameState`, `ResolutionResult`, `GameEvent`, `ScoreCalculator`, `StreakTracker`, `PrismMeter`, `PrismPiece`, `PieceGenerator`, `Rng`, `GameConfig`, `BotPlayer`, `Level`, `LevelGoal`, `Tokens`, `Motion`, `BlockSkin`, `SkinAtlas`, `BoardTheme`, `EventPlayer`, `SceneHarness`, `SaveData`, `IStoreService`, `IAdService`, `MonetizationConfig`, `DailyShareCard`.

Gameplay terms: **purity**, **placementId**, **Prism line / Prism Clear**, **Gem Fusion**, **Gem Burst**, **chain depth**, **Prism Meter**, **Prism Piece**, **streak**, **Pristine**, **mercy rule**.

### 8.4 Key engineering rules
- `GameState` is immutable. `GameEngine.place(state, slot, row, col)` returns `(newState, ResolutionResult)`.
- Rendering subscribes to the event list, and `EventPlayer` schedules the VFX timeline from §4. Input (dropping) is locked only during a hitstop and, after a clear animation of 200 ms or more, until its last cell has flashed (S24b, D058: until it had faded); the player can pick up the next piece while effects finish, and a block that lands on a still-fading cell replaces it.
- Saves happen after every turn (debounced 300 ms) and on app pause. A killed app resumes the exact board, tray, score, streak and meter.
- **Determinism:** same seed plus the same moves gives an identical event log, which a test verifies.

---

## §9 Visual Quality Protocol
Required for every phase that changes anything visible.

### 9.1 Scene harness
`lib/debug/scene_harness.dart` exposes deterministic scenes on the web build via `?scene=<id>&t=<ms>`. Each scene uses a fixed seed and preset board, and freezes time at `t` (the sky shader and particles use a fixed time and seed).

Required scenes (add each one as soon as its feature exists):
`home`, `board_empty`, `board_midgame`, `drag_preview`, `line_clear_t120`, `prism_clear_t150`, `gem_formed`, `gem_burst_t200`, `combo_streak5`, `danger_state`, `game_over_results`, `shop_skins`, `journey_map`, `daily`, `settings`, `tutorial_step2`, plus `skin_<id>` for each skin and `theme_<id>` for each theme.

### 9.2 Capture
- `tool/screenshots/capture.mjs` builds or serves the web build, then uses Playwright to open each scene at **1080×2400 (DPR 3)** and also at **360×800**. Screenshots save to `docs/screenshots/<phase>/<scene>.png`.
- It also writes a contact sheet (`contact_<phase>.png`) at thumbnail size, used for the "stands out in a store grid" check.
- **Android check:** web and Android render shaders, blur and blending differently, and the game ships on Android. The harness also accepts `--dart-define=SCENE=<id>` and `--dart-define=T=<ms>`, so a scene can be launched on the emulator and captured with the SDK's `adb exec-out screencap -p`. Before the look is locked (S13) and in the final regression (S54), capture the key scenes this way and compare them side by side with the web captures. Fix differences that hurt the look; log the rest in `visual_debt.md`.

### 9.3 Self-review
For each screenshot, **open and view the PNG**, then score it 1–5 on each criterion:

| Criterion | What "5" means |
|---|---|
| Distinctiveness | Unmistakably Chromatile at thumbnail size, judged against the hardest comparison: generated mock thumbnails in the three common store styles (wood-tone, bright flat candy, **dark neon glow**). If it could be mistaken for one of the dark-neon mocks, the score is 3 or lower |
| Hand-made & physical | The three §3.1 signature elements are all visible: light clearly comes from the top-left lamp; warm bench below, cool sky above; no two neighbouring blocks are identical; blocks throw colored light onto the slab |
| Depth & light | Clear layering: sky, then board glow, then slab, then blocks; real-looking glass translucency and specular highlights |
| Color harmony | Jewel tones pop against the deep violet; no muddy or clashing areas; text contrast ≥ 4.5:1 |
| Readability | Board state readable in under 1 s; colors distinct (also tested with a simulated deuteranopia filter in the capture tool) |
| Polish | Aligned spacing, no clipping, no default widgets, crisp at both sizes |
| Spec fidelity | Matches §3/§4/§6 tokens and layouts |

- Any score below 4 must be fixed and recaptured, up to 3 iterations. Report anything still below 4 honestly.
- The phase report includes the score table and the screenshot paths. The user can override any art decision at any time through FEEDBACK.md; this never blocks progress.

### 9.4 Motion review
For motion-heavy phases, also capture a short frame sequence (for example 12 frames at 40 ms steps through `t`) and view it as a strip, to check timing and that the motion reads clearly.

---

## §10 Phases
Each task has an ID (`P<phase>.<n>`). The tasks are carried out through the sessions in **SESSIONS.md**, whose coverage table maps every task ID to its session(s). In S01, copy every session and every task into PROGRESS.md as checkbox lists.

### Phase 0 — Environment, Project & Memory Files
Spec: §0, §8.
- **P0.1** Check the tools: `flutter doctor -v`, Android SDK and emulator, JDK 17, Node ≥ 18, git. Install anything missing using the §0.6 methods. Only a §0.5 hard stop may halt the work.
- **P0.2** Use the §0.6 org (`com.chromatilestudio`). Run `flutter create --org com.chromatilestudio --project-name chromatile --platforms android,ios,web .`
- **P0.3** Add the dependencies from §8.1, the strict `analysis_options.yaml` (flutter_lints plus `always_declare_return_types`, `prefer_final_locals`, `avoid_dynamic_calls`, `unawaited_futures`, `require_trailing_commas`), and the folder layout from §8.2.
- **P0.4** Create `CLAUDE.md`, `PROGRESS.md` (§11.1, with all task IDs from §10), `DECISIONS.md` (§11.2, starting with one `auto` entry per §0.6 default used so far), `USER_ACTIONS.md` (§11.4), `FEEDBACK.md` (§11.5), `ASSETS_LICENSES.md` and `.gitignore` (including key and ID files).
- **P0.5** Write `test/arch/pure_core_test.dart`, which fails if `lib/core/**` imports `package:flutter` or `package:flame`.
- **P0.6** Write a `test/spec/spec_conformance_test.dart` skeleton and fill in the §3.2/§3.3 token asserts once `tokens.dart` exists (Phase 2).
- **P0.7** `npm init` in `tool/` and install Playwright (Chromium only).
- **P0.8** Smoke test: the app runs on Chrome and on the Android emulator showing a `bgDeep` screen with "Chromatile" in a placeholder Text. (This is the only allowed placeholder, and Phase 2 replaces it.)
- **Done when:** both targets launch, analyze and test are clean, and the first commit is made.

### Phase 1 — Core Rules Engine (pure Dart)
Spec: §2 (all of it), §8.3, §8.4.
- **P1.1** Models: `ChromaColor`, `CellKind`, `Cell`, `BoardState`, `PieceShape` (the full catalog from §2.3 as data, each with a tier), `Piece`, `Gem`, `Tray`.
- **P1.2** `Rng` (xorshift128+, serializable state).
- **P1.3** `GameEngine.place` implementing the exact resolution order in §2.4, with `ResolutionResult` and the `GameEvent` list.
- **P1.4** `ScoreCalculator` (§2.5), `StreakTracker` (§2.7), `PrismMeter` and `PrismPiece` (§2.6).
- **P1.5** `PieceGenerator` (§2.8) with the mercy rule and color weighting.
- **P1.6** `GameConfig` with every number from §2. Add the §2 asserts to the spec conformance test.
- **P1.7** `BotPlayer`: `greedy` (best immediate score) and `heuristic` (score plus board-health features: holes, available space, color clusters, near-Gem setups).
- **P1.8** Tests (≥ 70): every resolution step, simultaneous row and column clears, fusion scan order, burst chains of depth 3 or more, Prism recolor tie-breaks, ice and stone transitions, scoring tables, streak edge cases, mercy rule, game over, Undo snapshot, and serialization round-trips.
- **P1.9** Determinism test: the same seed and the same moves produce the same event log hash, across 100 seeded bot games.
- **P1.10** Rules simulation gate (S06b), run **before any visual work** so that a broken core loop is found while it is still cheap to change. `tool/simulate.dart` runs 10,000 seeded games with each bot and reports: median and p90 placements, the score distribution, the purity distribution of cleared lines, Prism lines per run, Prism Meter charges by source, Prism Pieces per run, Gems formed and burst per run, the share of score from each source (line base, purity, bursts, Pristine), and the max chain-depth histogram.
  - **Targets** (heuristic bot): median 45–90 placements; ≥ 1 Prism Clear in 60% of runs; ≥ 1 Prism Piece in 70% of runs; median 2–6 Gems formed per run; ≥ 1 Gem Burst in 70% of runs; no single score source above 50% of the median run's score; ≥ 25% of cleared lines at purity 5 or more.
  - **Color must be strategy:** the heuristic bot with its color weights on must reach a median score at least 25% higher than the same bot with its color weights set to 0. If it doesn't, color is decoration, and that counts as a missed target.
  - **If a target is missed:** first tune numbers with the §0.5 auto-tuning rule. If it is still missed, change one rule at a time from this lever list, in order, re-simulating after each (at most 4 rule changes): (a) color-bias probability, up to 0.55; (b) Prism Meter size or charge sources; (c) the purity factor table; (d) the Gem Burst footprint, from 2 rows + 2 columns down to the 4×4 area around the Gem, when bursts dominate the score or runs are too long; (e) only 4 active colors in the 0–1,499 score band. Each rule change updates §2, the engine, its tests, the conformance test and DECISIONS.md (`auto`).
- **Done when:** all tests are green, the rules simulation meets its targets (or the closest result is applied and the gap recorded), and the report includes sample event logs from a burst-chain turn.

### Phase 2 — Visual Foundation (the look gets locked here)
Spec: §3 (all of it), §4.9, §6.1, §9.
- **P2.1** `tokens.dart`, `motion.dart`, `typography.dart` (bundle Unbounded and Outfit). Complete the conformance test asserts for §3.2 and §3.3.
- **P2.2** `sky.frag` Living Sky background with motes and parallax (§3.7), plus the reduce-motion variant.
- **P2.3** `BlockSkin` interface and the `candyGlass` skin (all 7 layers from §3.4), with `SkinAtlas` baking.
- **P2.4** `caustic.frag` shimmer, `gem_sweep.frag` for the Gem crystal (§3.5), and `dispersion.frag` for the Prism Piece.
- **P2.5** Board slab, rim light, outer glow and empty wells (§3.6). Render ice, stone and cracked stone (§3.5).
- **P2.6** UI kit (§6.1): GlassButton, GlassPanel, ChromaIcon set, CoinCounter, Toggle, Slider.
- **P2.7** `SceneHarness` with the scenes `board_empty`, `board_midgame` (all 5 colors, 2 gems, ice and stone), `gem_formed` and `skin_candyGlass`, plus a "UI kit gallery" scene.
- **P2.8** `capture.mjs` (§9.2), including a deuteranopia simulation pass and the contact sheet.
- **P2.9** Run the §9.3 self-review and iterate until every score is ≥ 4.
- **Done when:** screenshots and scores are in the report. **The look passes Claude's own bar** (every score ≥ 4, or the best version after the cap) **and then GATE-S13** (§0.5). The approved screenshots become the **reference set** in `docs/screenshots/reference/`, and every later phase must match or exceed them.

### Phase 3 — Playable Classic (with real visuals)
Spec: §2.4, §4.1, §4.2, §4.5, §4.6, §6.2.
- **P3.1** `ChromatileGame` (Flame) wiring the engine to `BoardComponent` and `TrayComponent`.
- **P3.2** `DragController`: finger offset, spring follow, snap preview with ghost cells, preview of the lines it would complete, invalid return (§4.1).
- **P3.3** `EventPlayer`: plays `ResolutionResult` events on a timeline, plus place squash and line clear with shards, beam, shake and haptics (§4.2).
- **P3.4** HUD: score count-up with fixed-width digits, best score, floating score text, best-score chase (§4.5).
- **P3.5** Danger state (§4.5) and the game over sequence plus a basic results screen (§4.6).
- **P3.6** Pooled particle system within the budget (§4.9).
- **P3.7** Scenes: `drag_preview`, `line_clear_t120`, `danger_state`, `game_over_results`. Run the §9 protocol, including a motion strip for the line clear.
- **P3.8** A profile build on the emulator: report frame times.
- **Done when:** Classic is fully playable end to end on the emulator and on web, and the automated play-test (§0.6) passes. The phase then waits at **GATE-S18**, where the user plays it.

### Phase 4 — Color Alchemy Mechanics & VFX
Spec: §2.4 steps 3–10, §2.6, §4.3, §4.4.
- **P4.1** Gem Fusion VFX, Prism Clear (with hitstop, spectral beam and sky tint), and Gem Burst (with `ripple.frag`, beams, chromatic aberration, chain timing).
- **P4.2** Prism Meter UI (the 3 facet arc), the spark flight, and Prism Piece arrival and placement.
- **P4.3** Streak: combo badge, rim intensity, `rim_fire.frag` at streak 4 or more, and the streak-break crumble (§4.4).
- **P4.4** Pristine sequence.
- **P4.5** Re-run `tool/simulate.dart` (built in P1.10) with the rules as they now stand, including any changes from GATE-S18 feedback: 10,000 seeded games with each bot, with the same metrics and targets as P1.10. If a target is missed, tune `GameConfig` with the §0.5 auto-tuning rule (numbers only at this stage; logged as `auto` in DECISIONS.md). Also derive the Daily medal thresholds (§2.9) from the heuristic bot's score percentiles.
- **P4.6** Scenes `prism_clear_t150`, `gem_burst_t200`, `combo_streak5`, plus motion strips for each. Run the §9 protocol.
- **P4.7** Profile a 3-depth chain and confirm the §4.9 budget.
- **P4.8** Pacing pass from the GATE-S24 feedback (S24b, D057): cut the waits before the next drop (drop lock, freezes, chain spacing, the Prism Piece's arrival) to about half, measured by a pacing test over seeded bot runs, and add a "CHAIN ×N" callout for chain waves.
- **Done when:** all mechanics are fully juiced, the simulation and tuning are done, performance is within budget, and the automated play-test passes. The phase then waits at **GATE-S24**; its feedback is P4.8 (S24b).

### Phase 5 — Audio
Spec: §5.
- **P5.1** `tool/audio/synth.mjs` generates every SFX from the §5 list, plus the 2 ambient loops.
- **P5.2** `AudioService`: pooled SFX, pentatonic streak note mapping, music low-pass in the danger state, ducking, silent-mode handling, volume settings.
- **P5.3** Wire every game event to its sound.
- **P5.4** Loudness normalization report; licenses logged.
- **Done when:** every event has a sound and the §0.6 objective audio checks pass. The phase then waits at **GATE-S27**, where the user listens.

### Phase 6 — App Shell: Home, Menus, Save, Tutorial
Spec: §4.7, §6.3, §6.4 (results, settings), §8.4.
- **P6.1** Navigation with the Prism Wipe transition, and modals with backdrop blur.
- **P6.2** Home screen: glass block logo, attract-mode bot game behind a blur, buttons, dock, daily chest stub.
- **P6.3** Pause, full Results (with stats), Settings (every option from §6.4, all working), Credits/Licenses.
- **P6.4** `SaveService`: versioned `SaveData`, migrations, corruption fallback (backup file), save after every turn and on pause, exact resume.
- **P6.5** Interactive tutorial in 3 steps on a preset board: (1) drag and clear a line, (2) see a 7/8 near-miss with its tag and odd cell, then complete a single-color line for a Prism Clear, (3) join two same-color pieces to form a Gem, then burst it. The player's hand is guided by a glowing ghost finger. It can be skipped and replayed from Settings. **First-time help** (GATE-S24 feedback, D057): a one-line tip the first time each mechanic appears in a real run (shown once, never blocking input); an **idle hint**: after 8 s without a touch the ghost finger shows one good move (the heuristic bot's choice); on for the player's first 3 runs, then off unless turned on in Settings → Hints; never in the Daily official attempt; and a **How to play** page (from Pause and Settings) with one small live board per rule.
- **P6.6** Scenes `home`, `settings`, `tutorial_step2`, `how_to_play`, `idle_hint`, and the full results screen. Run the §9 protocol.
- **Done when:** a fresh install leads through the tutorial into a game, killing the app at any point resumes exactly, and every screen passes §9. The phase then waits at **GATE-S32**, where someone new plays it.

### Phase 7 — Journey & Daily Puzzle
Spec: §2.9, §6.4 (journey, daily).
- **P7.1** Level JSON schema: `{id, preset: [[cell codes]], goals: [...], moveLimit?, stars: [s1, s2, s3], pieceBag?: {tierWeights?, allowedShapes?}, seed}`, plus `LevelLoader` and validation.
- **P7.2** Level goal tracking and the Journey HUD variant (goal chips with progress rings, moves left).
- **P7.3** `tool/level_gen.dart` (template plus mutation generator) and `tool/level_validate.dart` (the heuristic bot must win ≥ 80% of 200 seeded attempts at 1 star and ≥ 20% at 3 stars; the tool also outputs a difficulty score).
- **P7.4** **40 levels, each built around one idea**, on a smooth difficulty curve. A large set of generated levels is filler, and filler is what makes a game feel machine-made. The plan table gives every level a one-sentence idea (what the player does here that they do in no other level), and no two levels share the same template-and-goal combination. The generator (P7.3) only produces drafts: every level is then edited by hand toward its idea and must pass validation. New mechanics are introduced gradually: L1–4 basics, L5 ice, L9 Gem goals, L13 stone, L18 move limits, L23 Prism-line goals, L30 mixed. Every 5th level is a "showcase" level with a striking preset pattern. Include a difficulty chart (PNG) in the report. More levels arrive in Phase 12.
- **P7.5** Journey map screen (constellation path, parallax, node states) and the level intro and outro cards.
- **P7.6** Daily Puzzle: date seed, official first attempt, medals, the `DailyShareCard` (§2.9), streak calendar screen.
- **P7.7** Scenes `journey_map`, `daily`, and 3 showcase levels. Run the §9 protocol.
- **Done when:** every level passes validation, the chart is in the report, and both screens pass §9.

### Phase 8 — Economy, Power-ups & Cosmetics
Spec: §2.10, §3.10, §7.3.
- **P8.1** Coin wallet (in `SaveData`), coin earning (§7.3), daily login 7-day cycle, achievements (≥ 30, with payouts) and the Trophies screen.
- **P8.2** Power-ups (§2.10) with their UI, targeting modes, VFX and the engine integration (Undo snapshot from Phase 1).
- **P8.3** The 4 skins and 2 board themes from §3.10. Each must pass §9 readability (including the deuteranopia check).
- **P8.4** Shop (coin items) with live preview mini-boards, plus equip and unequip.
- **P8.5** `tool/economy_sim.dart`: casual (2 runs/day) and engaged (10 runs/day) profiles. Report the days to unlock each skin. **Targets:** first skin unlock on day 2–3 for the engaged profile and by day 7 for the casual one.
- **P8.6** Scenes `skin_<id>` ×4, `theme_<id>` ×2 and `shop_skins`, plus a contact sheet of all skins. Run the §9 protocol.
- **Done when:** the economy report is in, every cosmetic passes §9, and every flow is tested.

### Phase 9 — Monetization (IAP + Ads)
Spec: §7.
- **P9.1** `IStoreService`, an `in_app_purchase` implementation and a `FakeStoreService` for debug and tests. Covers the catalog from §7.1, purchase, restore, pending and deferred purchases, consumable delivery exactly once (an idempotency ledger in `SaveData`) and entitlement persistence.
- **P9.2** `IAdService` with a `google_mobile_ads` implementation and `FakeAdService`. Includes UMP consent and every placement and cap from §7.2, enforced in one `AdPolicy` class with unit tests for every rule.
- **P9.3** Real-money shop tab, Remove Ads, the starter-pack trigger and countdown, and rewarded continue (clears the 3 most-filled lines with a special "rewind light" VFX).
- **P9.4** Write `docs/STORE_SETUP.md`: step-by-step instructions for the user to create the Play Console app, IAP products with the exact IDs, license testers, the AdMob app and ad units, and the UMP message. Add it to USER_ACTIONS. The app reads the real IDs from a git-ignored secrets file and falls back to test IDs and the fake store (§0.6).
- **Done when:** every flow works with the fake store and test ads on the emulator. Live verification on the internal track is ⏸ deferred to USER_ACTIONS.

### Phase 10 — Analytics, Crash Reporting & Remote Config
- **P10.1** Write `docs/FIREBASE_SETUP.md` and add it to USER_ACTIONS. Set up Firebase conditionally: it starts only if `google-services.json` is present, and otherwise no-op services run (§0.6).
- **P10.2** Event taxonomy: `tutorial_step`, `tip_shown{id}`, `hint_shown{mode}`, `run_start`, `run_end{score,placements,duration,cause,mode}`, `prism_clear`, `gem_burst{depth}`, `streak_peak`, `level_start/complete/fail{id,stars,moves}`, `daily_play`, `daily_share{medal}`, `shop_view{tab}`, `iap_begin/success/fail{product}`, `ad_offer/ad_complete{placement}`, `powerup_use{type}`, `skin_equip{id}`.
- **P10.3** Remote Config for the generator weights, mercy parameters, ad caps, coin rewards and the starter-pack window. Values are applied only between runs, and every key has a safe default.
- **P10.4** Crashlytics, with non-fatals for save corruption, purchase errors and shader compile failures.
- **Done when:** the no-op and Firebase paths both build, and the events are verified by unit tests using a recording analytics fake. DebugView and Remote Config live checks are ⏸ deferred to USER_ACTIONS.

### Phase 11 — Release Prep (Android)
- **P11.1** App icon: a procedurally rendered Prism Piece crystal plus Gem on the Night Atelier sky, as an adaptive icon with foreground and background layers. Also a splash screen (the Living Sky with the logo assembling).
- **P11.2** Store graphics: a feature graphic (1024×500) and 8 portrait screenshots generated from the scene harness with captioned glass banners (e.g. "Fuse gems. Trigger chains.").
- **P11.3** Store listing copy (title ≤ 30 characters, short description ≤ 80, long description, keywords), a privacy policy as an HTML page, Data Safety answers and content rating answers. Copy is chosen per §0.6, and the contact email stays a placeholder until the user fills it in.
- **P11.4** Release signing (keystore generated per §0.6; `key.properties` git-ignored; backing them up is a USER_ACTIONS item), R8, an AAB build, an APK size report and a low-end device performance pass.
- **P11.5** Final full regression: all tests, all §9 scenes recaptured and compared against the reference set.
- **P11.6** A soft-launch plan: 1–2 test countries, KPI targets (D1 ≥ 40%, D7 ≥ 15%, sessions/day ≥ 3, average session ≥ 4 min (the §1 target is 3–6), payer conversion ≥ 1.5%) and a list of tuning levers.
- **Done when:** the signed release AAB is built, the checklist is complete, and USER_ACTIONS.md holds a complete, ordered launch checklist for the user (accounts, IDs, upload, backups).

### Phase 12 — Post-launch (optional, each item on request)
Season Pass (a 30-tier glass-relic track), weekly events (special board shapes and modifiers), Play Games Services cloud save and leaderboards, an iOS build via Codemagic or a Mac, localization (ES, PT-BR, DE, FR, HI, JA, KO), more Journey levels (each still built around one idea), a timed mode (for example a 2-minute score attack; at GATE-S24 the user agreed to keep Classic and the Journey levels free of a clock, D057), and the cosmetics held back from launch: skins `neonCircuit`, `auroraIce`, `moltenMetal`, `pixelArcade`; themes `desertObservatory`, `cherryDusk`, `voidRift` (with the `theme_void` product).

---

## §11 Templates

### 11.1 `PROGRESS.md`
```markdown
# Progress
**Current session:** S<NN> — <title>   **Phase:** P<N>   **Status:** in progress | done | hard-stopped
**Next action:** <exact, e.g. "Run S16" or "Resume S15 at step 4 (hysteresis threshold)">
**Deferred steps (⏸ waiting on USER_ACTIONS):** <e.g. "S48 step 4 ← UA-003"> or "none"
**Blocked tests (skipped after the cap):** <list or "none">
**Open human gate:** <e.g. "GATE-S13: waiting for the user to tick it in USER_ACTIONS.md"> or "none"

## Session checklist   (✅ done · ⏸ done except deferred user steps · ⚠️ partial · [ ] not started)
- [ ] S01 — Tool check, project creation, memory files (P0.1 P0.2 P0.4)
- [ ] S02 — …
(every session block from SESSIONS.md, in file order, including S06b)

## Last session handoff
S<NN>: step 1 ✅ · step 2 ✅ · step 3 ⚠️ <reason> · …

## Task checklist
### Phase 0
- [ ] P0.1 …
(all phases, all task IDs from §10)

## Session log
| Date | Tasks | Notes |
|---|---|---|
```

### 11.2 `DECISIONS.md`
```markdown
# Decisions
| # | Date | Session | Spec § | Change / choice (old → new) | Reason | By |
|---|---|---|---|---|---|---|
| D001 | YYYY-MM-DD | S01 | §0.6 | Org = com.chromatilestudio | default | auto |
| D002 | YYYY-MM-DD | S24 | §2.8 | T3 weight 0.05 → 0.07 (band 0–1499) | sim median run too long; closest to target | auto |
| D003 | YYYY-MM-DD | S25 | §3.10 | Remove paperCraft skin | FEEDBACK #4 | user |
```

### 11.4 `USER_ACTIONS.md`
```markdown
# Things only you can do
Nothing here blocks development. Do these whenever you can, tick them, and the next session picks them up.

| ID | Added | Priority | Action | Why | Exact steps | Unblocks | Done |
|---|---|---|---|---|---|---|---|
| GATE-S18 | S18 | gate | Play the APK for 10 minutes | Only a person can judge feel | 1. Install build/app-debug.apk … 2. Answer the questions listed here … 3. Write notes in FEEDBACK.md 4. Tick this item | S19 and later | [ ] |
| UA-002 | S48 | needed for launch | Create the Play Console app + IAP products | Real purchases | see docs/STORE_SETUP.md §1–4 | S48 step 4 | [ ] |
```

### 11.5 `FEEDBACK.md`
```markdown
# Feedback & change requests
Write anything here at any time: bugs, "make X bigger", "I don't like skin Y", price changes. Claude processes new items at the start of the next session.

| # | Date | Your note | Status (Claude fills in) |
|---|---|---|---|
| 1 | | | |
```

### 11.3 Phase report (also saved to `docs/reports/P<N>.md`)
1. **Summary:** what was built, as a list of task IDs.
2. **How to run / try it:** exact commands.
3. **Tests:** counts, analyze status, conformance status.
4. **Visual review:** the §9.3 score table and screenshot paths (for phases that change visuals).
5. **Metrics:** simulation, performance or economy results (where relevant).
6. **Auto-decisions taken:** each with its DECISIONS ID and a one-line reason, including any tuning applied.
7. **Known issues:** visual debt, blocked tests, ⚠️ steps.
8. **New USER_ACTIONS items** (none of them block progress).
9. **Next phase preview.**
