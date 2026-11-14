# Things only you can do
Nothing here blocks development. Do these whenever you can, tick them, and the next session picks them up.

| ID | Added | Priority | Action | Why | Exact steps | Unblocks | Done |
|---|---|---|---|---|---|---|---|
| UA-001 | 2026-11-14 (S08) | optional | Run the sky frame-cost benchmark on a real Android phone | The emulator on this laptop can't hold 60 fps even for a plain gradient, so §4.9 is judged on the web profile build (§0.7 rule 5). A real mid-range phone gives the true number | 1. Enable USB debugging on the phone and connect it. 2. In `D:\dev\Chromatile`: `flutter run --profile --dart-define=SCENE=sky_bench` (pick the phone). 3. Wait ~30 s; copy the two lines starting `SKY_BENCH` and `BASE_BENCH` from the console into FEEDBACK.md | Confirms the §4.9 budget on hardware (nothing is blocked) | [ ] |
