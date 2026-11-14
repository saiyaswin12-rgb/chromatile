# Phase 1 rules simulation (S06b, P1.10)

The rules gate: before any visual work, 10,000 seeded games per bot check that the core loop meets the P1.10 targets, while a rule change still costs a few lines of pure Dart.

**Result:** 7 of 8 targets met after number tuning (D030), including **"color must be strategy" (+51.5% median score)**. One target is missed and recorded: **median Gems formed per run is 22 against 2–6** (D031); no allowed lever reaches it.

## How to reproduce

```powershell
dart run tool/simulate.dart --bot greedy --label final_greedy            # ~2.5 min
dart run tool/simulate.dart --label final_heuristic                      # ~5 min
dart run tool/simulate.dart --color off --label final_heuristic_nocolor  # ~4 min
dart run tool/sim_report.dart --on final_heuristic --off final_heuristic_nocolor final_greedy=build/sim/final_greedy.json final_heuristic=build/sim/final_heuristic.json final_heuristic_nocolor=build/sim/final_heuristic_nocolor.json
node tool/sim_chart.mjs docs/reports/P1_rules_sim.png greedy=build/sim/final_greedy.json heuristic=build/sim/final_heuristic.json "heuristic, color off"=build/sim/final_heuristic_nocolor.json
dart run tool/simulate.dart --trace 1   # turn-by-turn ASCII log of one game
```

Seeds 1–10,000 for every run. Overrides: `--set key=value` (any `GameConfig` field), `--weights '{...}'` (bot weights). Definitions (median run, score sources, meter sources): D032. Bots: `BotPlayer` greedy, and heuristic with its color weights on and off (`BotWeights.withoutColor`, D028).

## Final rules: results (10,000 games per bot)

![Histograms: placements, score, max chain depth, purity of cleared lines](P1_rules_sim.png)

| Metric | final_greedy | final_heuristic | final_heuristic_nocolor |
|---|---|---|---|
| Games | 10000 | 10000 | 10000 |
| Placements p10 / p50 / p90 | 38 / 80 / 172 | 32 / 82 / 202 | 35 / 74 / 158 |
| Score p10 | 2737 | 2680 | 2323 |
| Score p25 | 4766 | 5533 | 3958 |
| Score p50 | 7841 | 10142 | 6693 |
| Score p75 | 12700 | 17951 | 10941 |
| Score p90 | 19393 | 28163 | 16743 |
| Score p97 | 28141 | 41416 | 23884 |
| Lines cleared per run | 28.3 | 24.0 | 25.1 |
| Purity ≤ 4 | 47.5% | 33.9% | 49.5% |
| Purity 5 | 26.3% | 28.9% | 27.4% |
| Purity 6 | 10.9% | 15.5% | 11.5% |
| Purity 7 | 4.9% | 9.4% | 5.2% |
| Purity 8 (Prism line) | 10.3% | 12.3% | 6.4% |
| Prism lines per run | 2.9 | 2.9 | 1.6 |
| Runs with ≥ 1 Prism Clear | 79.8% | 79.5% | 65.7% |
| Meter charge per run: Prism lines | 2.9 | 2.9 | 1.6 |
| Meter charge per run: bursts | 10.0 | 14.5 | 9.1 |
| Meter charge per run: 3+ line clears | 0.0 | 0.0 | 0.1 |
| Prism Pieces per run | 3.9 | 5.4 | 3.2 |
| Runs with ≥ 1 Prism Piece | 91.1% | 93.2% | 90.1% |
| Gems formed p50 (mean) | 11 (14.0) | 22 (28.1) | 11 (13.3) |
| Gems burst p50 (mean) | 11 (13.2) | 20 (26.1) | 10 (12.4) |
| Runs with ≥ 1 Gem Burst | 98.8% | 98.4% | 98.7% |
| Pristine boards per run | 0.4 | 1.4 | 0.3 |
| Score share, median run: placement | 3.9% | 3.1% | 4.2% |
| Score share, median run: line base | 42.5% | 24.1% | 43.4% |
| Score share, median run: purity | 18.1% | 14.3% | 14.8% |
| Score share, median run: bursts | 29.1% | 41.4% | 31.2% |
| Score share, median run: Pristine | 6.4% | 17.1% | 6.3% |
| Max chain depth 0 (no burst) | 1.2% | 1.6% | 1.3% |
| Max chain depth 1 | 36.1% | 6.9% | 33.1% |
| Max chain depth 2 | 52.2% | 41.9% | 53.6% |
| Max chain depth 3 | 10.3% | 42.9% | 11.5% |
| Max chain depth 4+ | 0.3% | 6.8% | 0.6% |
| Game over with 1 piece left | 73.0% | 70.9% | 73.7% |
| Game over with 2 pieces left | 27.0% | 29.1% | 26.3% |
| Game over with 3 pieces left | 0.0% | 0.0% | 0.0% |
| Deals re-rolled (mercy) | 0.4% | 0.7% | 0.7% |
| Re-rolls per deal | 0.009 | 0.015 | 0.015 |
| Deals out of re-rolls | 0.0% | 0.0% | 0.0% |

**Targets: final_heuristic**

| Target | Goal | Value | Result |
|---|---|---|---|
| Median placements | 45–90 | 82.0 | ✅ met |
| Runs with ≥ 1 Prism Clear | ≥ 60% | 79.5% | ✅ met |
| Runs with ≥ 1 Prism Piece | ≥ 70% | 93.2% | ✅ met |
| Median Gems formed per run | 2–6 | 22.0 | ❌ missed |
| Runs with ≥ 1 Gem Burst | ≥ 70% | 98.4% | ✅ met |
| Largest score source, median run (bursts) | ≤ 50% | 41.4% | ✅ met |
| Cleared lines at purity ≥ 5 | ≥ 25% | 66.1% | ✅ met |
| Color must be strategy: median score vs `final_heuristic_nocolor` | ≥ +25% | 10142 vs 6693 (51.5%) | ✅ met |

**Targets: final_heuristic_nocolor**

| Target | Goal | Value | Result |
|---|---|---|---|
| Median placements | 45–90 | 74.0 | ✅ met |
| Runs with ≥ 1 Prism Clear | ≥ 60% | 65.7% | ✅ met |
| Runs with ≥ 1 Prism Piece | ≥ 70% | 90.1% | ✅ met |
| Median Gems formed per run | 2–6 | 11.0 | ❌ missed |
| Runs with ≥ 1 Gem Burst | ≥ 70% | 98.7% | ✅ met |
| Largest score source, median run (lineBase) | ≤ 50% | 43.4% | ✅ met |
| Cleared lines at purity ≥ 5 | ≥ 25% | 50.5% | ✅ met |

## Before tuning: default §2 numbers (10,000 games per bot)

The heuristic bot missed three targets: median placements 91 (> 90), median Gems 24, and bursts at 52.8% of the median run's score.

| Metric | base_greedy | base_heuristic | base_heuristic_nocolor |
|---|---|---|---|
| Games | 10000 | 10000 | 10000 |
| Placements p10 / p50 / p90 | 41 / 88 / 199 | 34 / 91 / 242 | 38 / 82 / 179 |
| Score p10 | 3279 | 3492 | 2865 |
| Score p25 | 5788 | 7038 | 5127 |
| Score p50 | 9787 | 13588 | 8538 |
| Score p75 | 16382 | 24841 | 14156 |
| Score p90 | 25068 | 40109 | 21443 |
| Score p97 | 36869 | 61600 | 31068 |
| Lines cleared per run | 31.5 | 27.1 | 27.7 |
| Purity ≤ 4 | 48.5% | 34.8% | 50.7% |
| Purity 5 | 25.7% | 28.3% | 26.9% |
| Purity 6 | 10.9% | 15.6% | 11.3% |
| Purity 7 | 4.9% | 9.4% | 5.2% |
| Purity 8 (Prism line) | 9.9% | 11.9% | 5.9% |
| Prism lines per run | 3.1 | 3.2 | 1.6 |
| Runs with ≥ 1 Prism Clear | 80.4% | 80.3% | 65.8% |
| Meter charge per run: Prism lines | 3.1 | 3.2 | 1.6 |
| Meter charge per run: bursts | 11.2 | 16.7 | 10.2 |
| Meter charge per run: 3+ line clears | 0.0 | 0.0 | 0.1 |
| Prism Pieces per run | 4.4 | 6.3 | 3.6 |
| Runs with ≥ 1 Prism Piece | 92.1% | 94.0% | 91.2% |
| Gems formed p50 (mean) | 12 (15.6) | 24 (32.5) | 12 (14.8) |
| Gems burst p50 (mean) | 11 (14.8) | 22 (30.4) | 11 (13.8) |
| Runs with ≥ 1 Gem Burst | 99.2% | 99.0% | 99.2% |
| Pristine boards per run | 0.4 | 1.7 | 0.3 |
| Score share, median run: placement | 3.4% | 2.5% | 3.6% |
| Score share, median run: line base | 36.7% | 19.3% | 36.9% |
| Score share, median run: purity | 15.4% | 11.1% | 12.2% |
| Score share, median run: bursts | 38.5% | 52.8% | 42.0% |
| Score share, median run: Pristine | 6.0% | 14.3% | 5.3% |
| Max chain depth 0 (no burst) | 0.8% | 1.0% | 0.8% |
| Max chain depth 1 | 33.5% | 6.6% | 30.6% |
| Max chain depth 2 | 54.4% | 37.9% | 55.6% |
| Max chain depth 3 | 10.9% | 45.6% | 12.3% |
| Max chain depth 4+ | 0.5% | 8.9% | 0.7% |
| Game over with 1 piece left | 73.9% | 71.7% | 73.8% |
| Game over with 2 pieces left | 26.1% | 28.3% | 26.2% |
| Game over with 3 pieces left | 0.0% | 0.0% | 0.0% |
| Deals re-rolled (mercy) | 0.3% | 0.5% | 0.5% |
| Re-rolls per deal | 0.006 | 0.010 | 0.010 |
| Deals out of re-rolls | 0.0% | 0.0% | 0.0% |

**Targets: base_heuristic**

| Target | Goal | Value | Result |
|---|---|---|---|
| Median placements | 45–90 | 91.0 | ❌ missed |
| Runs with ≥ 1 Prism Clear | ≥ 60% | 80.3% | ✅ met |
| Runs with ≥ 1 Prism Piece | ≥ 70% | 94.0% | ✅ met |
| Median Gems formed per run | 2–6 | 24.0 | ❌ missed |
| Runs with ≥ 1 Gem Burst | ≥ 70% | 99.0% | ✅ met |
| Largest score source, median run (bursts) | ≤ 50% | 52.8% | ❌ missed |
| Cleared lines at purity ≥ 5 | ≥ 25% | 65.2% | ✅ met |
| Color must be strategy: median score vs `base_heuristic_nocolor` | ≥ +25% | 13588 vs 8538 (59.1%) | ✅ met |

**Targets: base_heuristic_nocolor**

| Target | Goal | Value | Result |
|---|---|---|---|
| Median placements | 45–90 | 82.0 | ✅ met |
| Runs with ≥ 1 Prism Clear | ≥ 60% | 65.8% | ✅ met |
| Runs with ≥ 1 Prism Piece | ≥ 70% | 91.2% | ✅ met |
| Median Gems formed per run | 2–6 | 12.0 | ❌ missed |
| Runs with ≥ 1 Gem Burst | ≥ 70% | 99.2% | ✅ met |
| Largest score source, median run (bursts) | ≤ 50% | 42.0% | ✅ met |
| Cleared lines at purity ≥ 5 | ≥ 25% | 49.3% | ✅ met |

## Number sweep (§0.5, 6 sets, heuristic bot, 2,000 games, seeds 1–2,000)

Tier table "harder" = 0–1,499 `0.50/0.42/0.08`, 1,500–4,999 `0.30/0.50/0.20`, 5,000+ `0.20/0.50/0.30`.

| Set | Change | Median placements | Median Gems | Bursts' share | Prism Clear runs | Prism Piece runs | Purity ≥ 5 | Median score |
|---|---|---|---|---|---|---|---|---|
| sw0 | none (baseline) | 92 ❌ | 24 ❌ | 52.2% ❌ | 80.4% | 94.1% | 65.4% | 13,562 |
| sw1 | burst 100, cells +3 | 92 ❌ | 24 ❌ | 41.8% | 80.9% | 94.6% | 65.2% | 11,290 |
| sw2 | sw1 + color bias 0.20 | 91 ❌ | 24 ❌ | 42.9% | 76.4% | 94.3% | 61.9% | 10,596 |
| sw3 | sw1 + color bias 0 | 89 | 22 ❌ | 43.3% | 70.8% | 93.0% | 58.1% | 9,751 |
| **sw4** | **sw1 + harder tiers** | **80** | **22 ❌** | **40.5%** | **79.5%** | **93.7%** | **66.1%** | **9,909** |
| sw5 | sw4 + color bias 0.20 | 80 | 21 ❌ | 41.7% | 74.6% | 93.3% | 63.2% | 9,574 |
| sw6 | sw4 + color bias 0, smoothing 3 | 77 | 20 ❌ | 44.1% | 69.6% | 92.9% | 59.3% | 8,765 |

**Applied: sw4** (D030). It meets every target the numbers can reach with the smallest change. Lowering the color bias (sw2/3/5/6) removes only 1–2 Gems and weakens the color mechanic (fewer Prism Clears, lower purity).

## Rule levers (P1.10 order, on top of sw4, 2,000 games)

| Lever | Variant | Median placements | Median Gems | Bursts' share | Prism Piece runs | Verdict |
|---|---|---|---|---|---|---|
| (a) color bias up to 0.55 | 0.55 | 89 | 25 | 41.0% | 93.3% | Gems move away from target; not applied |
| (b) meter size / charge sources | no burst charge | 74 | 20 | 42.8% | **33.7% ❌** | breaks the Prism Piece target; not applied |
| (b) | meter size 5 | 80 | 21 | 42.1% | 83.6% | no real change; not applied |
| (c) purity factor table | `[…, 1.5, 2, 3, 5]` for p 5–8 | 77 | 21 | 36.8% | 93.5% | no real change to Gems; not applied |
| (d) burst footprint 4×4 | — | — | — | — | — | its condition (bursts dominate or runs too long) no longer holds after sw4 |
| (e) 4 colors in 0–1,499 | — | — | — | — | — | raises same-color odds, so Gems would rise |

**No rule change applied (D031).** Gems are common because the two-placement fusion rule (§2.4 step 4) is easy to meet: even the color-blind bot, which never aims for Gems, forms 11 per run. Reaching 2–6 would need a stricter fusion rule, which is outside the P1.10 lever list (§0.4 rule 2). The gap goes to S23/S24 (balancing) and GATE-S24, where a human judges whether Gems still feel special at about one per 4 placements.

## What a typical run looks like

Read turn by turn from `dart run tool/simulate.dart --trace 1|2|3` (final rules; 40, 53 and 26 placements). The first trays go down in clusters by color, because the bot keeps same-color pieces together. Around placements 7–8 the first line clears: in seed 1 it is a full amber column, a Prism line worth 484 (4 + 80 × 4 × 1.5), and a tide Gem fuses from placements 3 and 8, **two different pieces**. A few turns later a purity-4 column runs through two Gems, and both burst at depth 1. Their rows and columns empty a large part of the board, so the score jumps by about 480 and the meter charges. Clears at **purity 6 and 7** are routine (seed 1: column 5 at p7, a 3-row clear at p6 each, which also filled the meter). A **Prism Piece arrives** after 12–21 placements (seeds 3, 1 and 2). Runs end with 1–2 pieces left in the tray, after the board fragments under T2/T3 pieces (final scores 2,243–5,866 in these three seeds, below the 10,142 median).

## Findings for later sessions

1. **Gems are too common** (target gap, D031): about 1 Gem per 4 placements for the heuristic bot. S23/S24 should re-check whether Gem Fusion still reads as an achievement in a human play-test (GATE-S24).
2. **The bot wastes Prism Pieces.** In seeds 1 and 2, every Prism Piece was placed on a row with nothing to recolor ("recolored … (0 cells)"). The 1-ply bot doesn't plan for the Prism Piece, so Prism Clear numbers here are a **lower bound** for a human. A Prism-aware bot feature would sharpen S23.
3. **The "3+ lines in one clear" meter source almost never fires** (0.0–0.1 charges per run). Nearly all meter charge comes from bursts (14.5 per run) and Prism lines (2.9). The source is harmless but is effectively dead under these rules; S23 may re-weight it.
4. **Mercy rule:** 0.4–0.7% of deals need a re-roll and none run out, and no run ends with all 3 pieces unplaceable. The mercy rule works as a safety net and doesn't shape the game.
5. **Color is strategy:** the color-aware bot scores +51.5% (median) over the same bot with its color weights at 0. It clears more high-purity lines (66% at purity ≥ 5 vs 51%), almost twice the Prism lines (2.9 vs 1.6 per run), and twice the Gems.
