# Decisions
| # | Date | Session | Spec § | Change / choice (old → new) | Reason | By |
|---|---|---|---|---|---|---|
| D001 | 2026-11-13 | S01 | §0.6 | Missing tools: none — pre-installed toolchain (§0.7) verified with `flutter doctor -v`; no reinstall needed. `flutter config --jdk-dir D:\dev\jdk-17 --android-sdk D:\dev\android-sdk` re-applied | default | auto |
| D002 | 2026-11-13 | S01 | §0.6 | Org = `com.chromatilestudio`, application ID = `com.chromatilestudio.chromatile` | default | auto |
| D003 | 2026-11-13 | S01 | §0.6 | Title = "Chromatile" (working title; S52 checks store conflicts) | default | auto |
| D004 | 2026-11-13 | S01 | §0.6 | Emulator = existing AVD `chromatile_pixel` (Pixel 7, android-36 google_apis x86_64) | default | auto |
| D005 | 2026-11-13 | S01 | §0.5 | No git identity was configured on the machine → set a repo-local `user.name`/`user.email` (local `.git/config` only, global config untouched) so session commits can be made | commits are required by the end ritual; repo-local is the most reversible option | auto |
| D006 | 2026-11-13 | S01 | §0.5 | `.gitignore` also ignores `.session-logs/` (output of `run-sessions.ps1`) and `android/keys/` (future upload keystore folder, §0.6) | keep runner logs and key material out of git | auto |
