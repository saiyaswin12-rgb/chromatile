# Phase 4 balancing re-run (S23, P4.5)

The rules as they stand after Phase 4, re-simulated with the P1.10 metrics and targets. This session proposes; **S24 applies** (SESSIONS S23 step 6: `GameConfig` is not changed here).

**Result in one paragraph:** the rules and numbers are exactly the S06b set (D030), so the 10,000-game runs reproduce the S06b numbers to the last digit. **7 of 8 targets met**; the one miss is the known D031 gap (median Gems formed 22 against 2–6). A 6-set number sweep shows the Gem rate per placement is **fixed at one Gem per 3.7–4.0 placements** whatever the numbers do; Gems per run only fall when runs get shorter. No number set can reach 2–6. **Ranked winner for S24: c4** (harder tier table only; median Gems 22 → 16, placements 80 → 61, every other target still met). **Daily medals (current config): bronze 10,100 · silver 18,000 · gold 28,200 · prism 41,400.**

## 1. GATE-S18 feedback that touches rules or numbers

| Feedback | Content | Rules / numbers changed | Applied in |
|---|---|---|---|
| FEEDBACK #2 (GATE-S18, 2026-11-20) | "You can close S18": gate passed, questions (a)–(e) not answered, no play notes | none | S19 start ritual, D049 (no change) |
| FEEDBACK #1 (GATE-S13) | look approval only | none (visual) | S14, D043 |

`git diff 7b04e5a HEAD -- lib/core` (S06b → now) shows only the new `RunStats` (S17, display statistics). The engine, scoring, generator and bot are byte-identical to the S06b rules gate, so the event logs and the S06 determinism hashes are unchanged.

## 2. Results with the current config (10,000 games per bot, seeds 1–10,000)

![Histograms: placements, score, max chain depth, purity of cleared lines](P4_sim_default.png)

| Metric | greedy | heuristic | heuristic, color off | S06b heuristic (D030) |
|---|---|---|---|---|
| Games | 10000 | 10000 | 10000 | 10000 |
| Placements p10 / p50 / p90 | 38 / 80 / 172 | 32 / 82 / 202 | 35 / 74 / 158 | 32 / 82 / 202 |
| Score p10 | 2737 | 2680 | 2323 | 2680 |
| Score p25 | 4766 | 5533 | 3958 | 5533 |
| Score p50 | 7841 | 10142 | 6693 | 10142 |
| Score p75 | 12700 | 17951 | 10941 | 17951 |
| Score p90 | 19393 | 28163 | 16743 | 28163 |
| Score p97 | 28141 | 41416 | 23884 | 41416 |
| Lines cleared per run | 28.3 | 24.0 | 25.1 | 24.0 |
| Purity ≤ 4 | 47.5% | 33.9% | 49.5% | 33.9% |
| Purity 5 | 26.3% | 28.9% | 27.4% | 28.9% |
| Purity 6 | 10.9% | 15.5% | 11.5% | 15.5% |
| Purity 7 | 4.9% | 9.4% | 5.2% | 9.4% |
| Purity 8 (Prism line) | 10.3% | 12.3% | 6.4% | 12.3% |
| Prism lines per run | 2.9 | 2.9 | 1.6 | 2.9 |
| Runs with ≥ 1 Prism Clear | 79.8% | 79.5% | 65.7% | 79.5% |
| Meter charge per run: Prism lines | 2.9 | 2.9 | 1.6 | 2.9 |
| Meter charge per run: bursts | 10.0 | 14.5 | 9.1 | 14.5 |
| Meter charge per run: 3+ line clears | 0.0 | 0.0 | 0.1 | 0.0 |
| Prism Pieces per run | 3.9 | 5.4 | 3.2 | 5.4 |
| Runs with ≥ 1 Prism Piece | 91.1% | 93.2% | 90.1% | 93.2% |
| Gems formed p50 (mean) | 11 (14.0) | 22 (28.1) | 11 (13.3) | 22 (28.1) |
| Gems burst p50 (mean) | 11 (13.2) | 20 (26.1) | 10 (12.4) | 20 (26.1) |
| Runs with ≥ 1 Gem Burst | 98.8% | 98.4% | 98.7% | 98.4% |
| Pristine boards per run | 0.4 | 1.4 | 0.3 | 1.4 |
| Score share, median run: placement | 3.9% | 3.1% | 4.2% | 3.1% |
| Score share, median run: line base | 42.5% | 24.1% | 43.4% | 24.1% |
| Score share, median run: purity | 18.1% | 14.3% | 14.8% | 14.3% |
| Score share, median run: bursts | 29.1% | 41.4% | 31.2% | 41.4% |
| Score share, median run: Pristine | 6.4% | 17.1% | 6.3% | 17.1% |
| Max chain depth 0 (no burst) | 1.2% | 1.6% | 1.3% | 1.6% |
| Max chain depth 1 | 36.1% | 6.9% | 33.1% | 6.9% |
| Max chain depth 2 | 52.2% | 41.9% | 53.6% | 41.9% |
| Max chain depth 3 | 10.3% | 42.9% | 11.5% | 42.9% |
| Max chain depth 4+ | 0.3% | 6.8% | 0.6% | 6.8% |
| Game over with 1 / 2 / 3 pieces left | 73.0% / 27.0% / 0% | 70.9% / 29.1% / 0% | 73.7% / 26.3% / 0% | 70.9% / 29.1% / 0% |
| Deals re-rolled (mercy) | 0.4% | 0.7% | 0.7% | 0.7% |
| Deals out of re-rolls | 0.0% | 0.0% | 0.0% | 0.0% |

## 3. Daily medal thresholds (§2.9)

From the heuristic bot's score percentiles (10,000 games), each rounded to the nearest 100:

| Medal | Percentile | Raw score | Threshold | Current `GameConfig` |
|---|---|---|---|---|
| Bronze | p50 | 10,142 | **10,100** | 1,500 |
| Silver | p75 | 17,951 | **18,000** | 3,000 |
| Gold | p90 | 28,163 | **28,200** | 6,000 |
| Prism | p97 | 41,416 | **41,400** | 10,000 |

- **Daily-seed check:** 1,000 heuristic games on seeds 20,260,101–20,261,100 (the size of real `yyyymmdd` seeds) give p50 / p75 / p90 / p97 = 9,709 / 17,129 / 26,716 / 43,064, within sampling noise of the table. The Daily seed doesn't shift the distribution.
- **These thresholds belong to the current config.** Tier weights move every percentile (2,000-game estimates per sweep set in §5: c4 gives about 7,600 / 13,000 / 20,600 / 29,700). **S24 should recompute them from its 10,000-game confirmation run of the applied set**, with the same rule (`dart run tool/sim_rank.dart … --medals build/sim/<confirm>.json`).
- **Observation for GATE-S24:** the spec ties the medals to the heuristic bot, which evaluates every legal placement of all three pieces. If people score well below the bot, bronze (the bot's median) will be rare for them. The human gate and, later, real Daily analytics are the check. This is not changed here (§0.4 rule 2).

## 4. Targets (heuristic, current config)

| Target | Goal | Value | Result |
|---|---|---|---|
| Median placements | 45–90 | 82 | ✅ met |
| Runs with ≥ 1 Prism Clear | ≥ 60% | 79.5% | ✅ met |
| Runs with ≥ 1 Prism Piece | ≥ 70% | 93.2% | ✅ met |
| Median Gems formed per run | 2–6 | 22 | ❌ missed (D031 gap) |
| Runs with ≥ 1 Gem Burst | ≥ 70% | 98.4% | ✅ met |
| Largest score source, median run (bursts) | ≤ 50% | 41.4% | ✅ met |
| Cleared lines at purity ≥ 5 | ≥ 25% | 66.1% | ✅ met |
| Color must be strategy: median vs color off | ≥ +25% | 10,142 vs 6,693 (+51.5%) | ✅ met |

The color-off bot also meets everything but the Gem count (11).

## 5. Number sweep (§0.5 cap: 6 sets), heuristic bot, 2,000 games, seeds 1–2,000

Every set ran twice, color weights on and off, so the "color must be strategy" target is measured per set. S06b already swept burst points and color bias on top of the old tier table (D030). This sweep tries the numbers S06b did not: **heavier tier tables** (shorter runs), **no early all-fit mercy**, and those combined with lower color bias.

| Set | Change |
|---|---|
| c0 | none (current config, baseline at 2,000 games) |
| c1 | tier table "hard": 0–1,499 `0.45/0.42/0.13`, 1,500–4,999 `0.25/0.50/0.25`, 5,000+ `0.15/0.50/0.35` |
| c2 | `allFitScoreLimit` 1,500 → 0 (the early "all 3 must fit" mercy off) |
| c3 | c1 + `colorBiasProbability` 0.35 → 0.20 |
| c4 | tier table "harder": 0–1,499 `0.35/0.45/0.20`, 1,500–4,999 `0.20/0.45/0.35`, 5,000+ `0.10/0.45/0.45` |
| c5 | c4 + `colorBiasProbability` 0.35 → 0.20 |
| c6 | c4 + `colorBiasProbability` 0 and `colorBiasSmoothing` 1 → 3 (the floor the numbers can reach) |

Extra metrics per set (color on):

| Set | Placements p10 / p25 / p50 | Gems mean | Placements per Gem | Prism lines / run | Pristine / run | Score p10 / p50 / p97 | Chain depth ≥ 3 | Medals p50 / p75 / p90 / p97 |
|---|---|---|---|---|---|---|---|---|
| c0 | 32 / 50 / 80 | 27.6 | 3.68 | 2.88 | 1.39 | 2,706 / 9,909 / 39,814 | 49.7% | 9,900 / 17,600 / 27,600 / 39,800 |
| c1 | 29 / 47 / 74 | 24.1 | 3.69 | 2.68 | 1.12 | 2,382 / 8,972 / 35,471 | 45.3% | 9,000 / 15,000 / 24,300 / 35,500 |
| c2 | 28 / 47 / 77 | 26.4 | 3.68 | 2.74 | 1.31 | 2,071 / 9,365 / 38,521 | 47.7% | 9,400 / 16,900 / 26,600 / 38,500 |
| c3 | 29 / 44 / 70 | 22.5 | 3.80 | 2.13 | 1.00 | 2,410 / 8,139 / 32,672 | 43.5% | 8,100 / 14,100 / 21,100 / 32,700 |
| c4 | 23 / 38 / 61 | 20.2 | 3.69 | 2.55 | 0.85 | 1,933 / 7,624 / 29,709 | 38.1% | 7,600 / 13,000 / 20,600 / 29,700 |
| c5 | 23 / 35 / 58 | 18.4 | 3.83 | 2.04 | 0.73 | 1,799 / 6,842 / 28,128 | 36.4% | 6,800 / 12,100 / 18,700 / 28,100 |
| c6 | 25 / 35 / 58 | 17.1 | 3.99 | 1.55 | 0.61 | 1,771 / 6,520 / 24,718 | 34.9% | 6,500 / 10,600 / 16,500 / 24,700 |

**Why Gems can't reach 2–6 with numbers:** placements per Gem stay between 3.68 and 3.99 in all 7 sets, even with the color bias at 0. Fewer Gems per run only come from shorter runs. Reaching a median of 6 at this rate would need a median run of about 22 placements, which breaks the placements target (45–90) and the game. This confirms D031: the Gem rate is set by the two-placement fusion rule (§2.4 step 4), which isn't a number and isn't on the P1.10 lever list.

## 6. Ranked tuning candidates (for S24)

**Ranking rule** (§0.5: "closest to the target centers with the smallest total change", made into one number, `tool/sim_rank.dart`):
- **Distance** = Σ over the 8 P1.10 targets. The range targets count |value − center| / half-width even when met (placements center 67.5 ± 22.5, Gems 4 ± 2). The one-sided targets count their relative shortfall, 0 when met.
- **Change** = Σ over the changed `GameConfig` fields of |new − old| / |old|; a tier table counts Σ|Δweight| / Σweight.
- Sorted by targets missed, then **distance + change**, then change.

### Ranking A: all 8 targets (the rule as written; S24 applies the top row)

| Rank | Set | Change (old → new) | Median placements | Median Gems | Prism Clear runs | Prism Piece runs | Gem Burst runs | Largest source | Purity ≥ 5 | Color on vs off | Median score | Missed | Distance | Change | Distance + change |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **1** | **c4** | tierBands 0.50/0.42/0.08, 0.30/0.50/0.20, 0.20/0.50/0.30 → 0.35/0.45/0.20, 0.20/0.45/0.35, 0.10/0.45/0.45 | 61 | 16 ❌ | 78.0% | 89.3% | 97.4% | bursts 39.1% | 68.9% | +43.6% | 7624 | 1 | 6.29 | 0.30 | **6.59** |
| 2 | c5 | c4; colorBiasProbability 0.35 → 0.2 | 58 | 15 ❌ | 71.2% | 86.9% | 97.0% | bursts 41.1% | 66.4% | +33.6% | 6842 | 1 | 5.92 | 0.73 | 6.65 |
| 3 | c3 | tierBands → 0.45/0.42/0.13, 0.25/0.50/0.25, 0.15/0.50/0.35; colorBiasProbability 0.35 → 0.2 | 70 | 18 ❌ | 73.0% | 92.5% | 98.2% | bursts 41.9% | 63.9% | +39.5% | 8139 | 1 | 7.11 | 0.53 | 7.64 |
| 4 | c1 | tierBands → 0.45/0.42/0.13, 0.25/0.50/0.25, 0.15/0.50/0.35 | 74 | 20 ❌ | 79.7% | 93.0% | 98.0% | bursts 41.2% | 67.0% | +45.3% | 8972 | 1 | 8.29 | 0.10 | 8.39 |
| 5 | c6 | c4; colorBiasProbability 0.35 → 0; colorBiasSmoothing 1 → 3 | 58 | 14 ❌ | 66.5% | 87.4% | 97.5% | bursts 40.7% | 62.6% | +39.0% | 6520 | 1 | 5.42 | 3.30 | 8.72 |
| 6 | c0 | none (current config) | 80 | 22 ❌ | 79.5% | 93.7% | 98.4% | bursts 40.5% | 66.1% | +45.1% | 9909 | 1 | 9.56 | 0.00 | 9.56 |
| 7 | c2 | allFitScoreLimit 1500 → 0 | 77 | 21 ❌ | 76.7% | 90.1% | 97.0% | bursts 40.8% | 65.9% | +39.8% | 9365 | 1 | 8.92 | 1.00 | 9.92 |

### Ranking B: sensitivity, without the unreachable Gem target (`--skip-gems`)

| Rank | Set | Median placements | Missed | Distance | Change | Distance + change |
|---|---|---|---|---|---|---|
| 1 | c1 | 74 | 0 | 0.29 | 0.10 | 0.39 |
| 2 | c0 | 80 | 0 | 0.56 | 0.00 | 0.56 |
| 3 | c4 | 61 | 0 | 0.29 | 0.30 | 0.59 |
| 4 | c3 | 70 | 0 | 0.11 | 0.53 | 0.64 |
| 5 | c5 | 58 | 0 | 0.42 | 0.73 | 1.15 |
| 6 | c2 | 77 | 0 | 0.42 | 1.00 | 1.42 |
| 7 | c6 | 58 | 0 | 0.42 | 3.30 | 3.72 |

### Proposal

- **S24 applies c4** (Ranking A, the §0.5 rule as written): only the tier table changes. Every reachable target stays met with margin (Prism Clear 78%, Prism Piece 89%, color +43.6%). Median Gems fall 22 → 16 per run because runs are shorter, and the median placements move toward the center (80 → 61). The color bias stays at 0.35, so the color pillar is intact; the sets that lower it (c3, c5, c6) cut Prism lines per run by 25–45%.
- c4 vs c5 is within noise on distance (6.59 vs 6.65; one Gem apart); c4 also has the smaller change, so it wins either way.
- **Risk for S24 / GATE-S24:** c4 shortens the short runs too (p10 placements 32 → 23, p25 50 → 38) and lowers every score percentile by about 25%. If the gate says "too hard" or "runs end too fast" (question (e)), the fallback is **c1** (Ranking B winner: a 0.10 change, p10 29, median 74), then c0.
- **The Gem gap stays recorded** (D031): reaching 2–6 would need a rule change (e.g. a stricter fusion rule), which isn't allowed under §0.4 rule 2. Whether Gems still feel special at one per ~4 placements is a GATE-S24 question.
- **Medal thresholds** move with the tier table: S24 writes the p50 / p75 / p90 / p97 of its 10,000-game confirmation run, not the §3 numbers above (which are for the current config).
- Not acted on, but noted again: the "3+ lines in one clear" meter source stays dead (0.0 charges per run); the bot still wastes most Prism Pieces (S06b finding 2), so Prism numbers here are a lower bound for a person.

## How to reproduce

```bash
# Git Bash, repo root (~45 min on this laptop when run in sequence)
dart run tool/simulate.dart --bot greedy --label s23_greedy
dart run tool/simulate.dart --label s23_heuristic
dart run tool/simulate.dart --color off --label s23_heuristic_nocolor
dart run tool/sim_report.dart --on s23_heuristic --off s23_heuristic_nocolor s23_greedy=build/sim/s23_greedy.json s23_heuristic=build/sim/s23_heuristic.json s23_heuristic_nocolor=build/sim/s23_heuristic_nocolor.json
node tool/sim_chart.mjs docs/reports/P4_sim_default.png greedy=build/sim/s23_greedy.json heuristic=build/sim/s23_heuristic.json "heuristic, color off"=build/sim/s23_heuristic_nocolor.json
dart run tool/simulate.dart --games 1000 --seed-start 20260101 --label s23_daily_seeds
bash tool/sim_sweep_s23.sh                     # c0–c6, color on and off
dart run tool/sim_rank.dart [--skip-gems] c0=build/sim/c0_on.json,build/sim/c0_off.json … c6=build/sim/c6_on.json,build/sim/c6_off.json --medals build/sim/s23_heuristic.json
```
