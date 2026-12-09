# AI design-loop log (Claude Code as design agent, the project model as evaluator)

Rounds 1–11 were scored with the project's `.m` files in GNU Octave and re-scored in MATLAB R2026b (`ai/rescored/comparison.md`). Round 12 ran in MATLAB.

Requirements: `ai/REQUIREMENTS.md`. The candidates and the evaluator's ranked results for every round are in `ai/candidates/roundN.json` and `roundN_results.md`.
Each candidate is simulated at 25 °C and 35 °C coolant. "Worst time" is the slower of the two.

## Round 0: rehearsal on the uncalibrated model v1 (kept in `ai/rehearsal-uncalibrated/`)
The loop was first run on the model before its PyBaMM DFN calibration. It reached a feasible 29.8 min protocol, limited by **heat at 35 °C**. The DFN cross-check then showed that the uncalibrated model was too optimistic about the anode potential at the separator: its assumed Rsep of 4 mOhm was less than half the DFN-fitted 9 mOhm, an error of about 50–75 mV at 2–3C. After calibration, the problem changes from "thermal" to "plating". So the whole loop was rerun from scratch. This rehearsal is the reason validation comes **before** optimisation in this repository.

## Round 1 (model v2: least-squares DFN calibration): what limits the cell?
- Six physically motivated shapes: taper, burst, few-stage, conservative anchor.
- **Result:** none feasible. At 35 °C everything passes with ≥15 mV margin and ≤43 °C. **At 25 °C plating is the only active limit.**
- The best (36.2 min) dips to −3.4 mV at SOC 0.70. The 2.5C burst dips to −10.8 mV at SOC 0.15. So even an early burst is limited, and 2.5C is too much at 25 °C.
- **Learned:** ignore heat, design for the 25 °C anode potential. The weak point is the end of the stage that runs into SOC 0.70.

## Round 2: fix the 0.62–0.70 stage
- Cut that stage 0.9 → 0.72C, plus variants.
- **Result:** the minimum **moved** to SOC 0.35, the end of the 1.6C stage. Margin −2.8 mV, still infeasible.
- **Learned:** each stage has its own limit, but the evaluator only reported the single worst point, so fixing one stage reveals the next (whack-a-mole).
- **Tool change made by the agent:** `evaluate_candidates.m` now also reports the **lowest anode potential inside each stage**.

## Round 3: per-stage view
- r3-six-c gave per-stage margins at 25 °C of [18.1 9.6 7.0 7.4 8.3 6.8] mV.
- Stage 1 has ~8 mV slack. Stages 3–6 lack ~3 mV each.
- **Learned:** margin sensitivity is ~0.02 V per A (Rsep plus the kinetic slope), so 3 mV ≈ 0.03C.

## Round 4: first feasible design
- Applied the per-stage trims: stage 1 up to 2.1C, stages 3–6 down 0.05C.
- **Result:** r4-a is feasible at **39.8 min** (stage margins [12.2 11.5 9.7 10.1 11.1 11.2] mV).
- Moving the breakpoints instead of the currents (r4-c) failed, at 6.9 mV.

## Round 5: polish, then stop
- r5-c (stage 1 extended to SOC 0.21) is feasible at **39.7 min**.
- Raising the tail by just +0.02C fails at SOC 0.80 (9.3 mV), so the tail is already at its limit.
- The improvement over round 4 was 0.1 min, below the 0.3 min stopping rule. **Stop.**

## Verification gap: the round-5 winner plates in the DFN
The final current profiles were replayed in PyBaMM's full DFN model (`validation/replay_in_dfn.py`). r5-c fell to **−31 mV** in the DFN at 25 °C (reproducible: `validation/export_round5.m`, `validation/dfn_round5.md`), and the governor of that model version fell to −34 mV (the committed sweep, `validation/conservative/dfn_sweep.md`, shows −28.1 mV for the same Rsep with the current code), although the SPM said +10 mV.

Constant-current tests at 0.5–2C had matched well (4–15 mV RMS). Dynamic profiles that start fast leave the anode side next to the separator fuller than the mean particle, and the SPM cannot see that. Two fixes were tried and dropped (`validation/tried/`, which keeps their constant-current fits): an SOC-dependent Rsep and a two-layer anode.

The adopted fix is a **conservative Rsep** (about 9 → 14 mΩ): the smallest value on a sweep whose governor profile keeps the DFN anode potential ≥ 0 V. Rounds 1–5 were designed against the first least-squares fit (v2, Rsep = 9.04 mΩ; the fit script was rerun later and now gives 9.44). Rounds 6–11 use the conservative model (v3).

## Round 6: re-baseline on model v3
- r5-c re-scored at 25 °C gives per-stage margins of [−34.6 −34.5 −20.2 −17.1 −13.3 −2.8] mV.
- The extra resistance (about 5 mΩ) costs I × 5 mΩ, so the agent scaled all stages: ×0.8 → −1.0 mV, ×0.75 → +5.4 mV.
- A non-uniform cut (r6-shape) did not beat uniform scaling.

## Round 7: per-stage correction
- Measured sensitivity is ~17 mV per A (r6-shape vs r6-scaled-75).
- The per-stage deficits of r6-scaled-80 were turned into cuts of [0.13 0.12 0.11 0.10 0.07 0] C (r7-a): stages at [10.1 11.4 9.6 9.9 13.1 9.4] mV, so only the tail is 0.1 mV short.
- The variant that assumed early cuts help later stages (r7-b) was worse in stages 3–4.

## Round 8: first feasible design on model v3
- r8-b is feasible at **54.2 min**: it spends stage 5's slack (0.50C) and trims the tail (0.46C).

## Round 9: the tail is nonlinear
- Raising the tail to 0.50C collapses the margin at SOC 0.80 (8.2 mV), although 0.46C had 13.6 mV.
- Stage 5's minimum sits at its start (set by stage 4), so stage 5's own current hardly matters there.

## Rounds 10–11: polish, then stop
- r10-a is feasible at 53.3 min (tail 0.48C).
- r11-a is feasible at **52.7 min**: stage 2 1.17C, stage 5 0.55C.
- r11-b (stage 5 at 0.60C) broke stage 5 at 25 °C (4.1 mV).
- All six stage margins of r11-a are within 1 mV of the limit ([10.1 10.9 9.6 9.8 10.2 10.5] mV). The fixed-breakpoint family is saturated. **Stop.**

## Later, separately: the cold task
A fresh agent with no access to this log designed a 10 °C protocol: see `ai/cold/`.

## Result
- **AI-designed protocol r11-a:** stage starts at SOC [0.10 0.21 0.30 0.50 0.62 0.70] with currents [1.55 1.17 0.93 0.82 0.55 0.48] C.
- **52.7 min** from 10 to 80 % at both 25 and 35 °C; anode potential ≥ +9.6 mV in the conservative model.
- DFN replay: see `validation/dfn_replay.md`.
- In total: 11 rounds and 37 candidates (21 on model v2, 16 on model v3), i.e. 74 simulations.
- **Check against a numerical optimiser:** `optimize_from_ai.m` in MATLAB R2026b (`fmincon`, SQP, 468 simulations).
  - `fmincon`'s own end point takes 51.40 min but misses the 10 mV anode-potential limit by 1.2 mV: [1.543 1.185 0.940 0.862 0.563 0.497] C. The limits are minima over the whole charge, so they are not smooth in the stage currents.
  - The fastest evaluated point that meets every limit takes **52.41 min** against 52.66 min (−0.5 %): [1.55 1.17 0.93 0.82 0.55 0.49] C, which is r11-a with the last stage 0.01C higher (`results/optimized_mscc.json`).
  - The script now reports that best feasible point instead of the solver's end point.

- **Without the AI's help** (`compare_optimizer.m`): `fmincon` from a slow 0.4C table reached 106.6 min after 74 simulations and 54.6 min after 652 (`results/optimizer_comparison.md`).

## Round 12: demo round for the video (7 Dec 2026, MATLAB R2026b)
One extra round, run after the loop had stopped, to show the loop live. The agent had already seen the `fmincon` result, so this round is a demonstration and not an independent check. Files: `ai/demo/round12.json` and `round12_results.md`.
- **Proposed:** use the leftover slack of r11-a: a higher tail (0.49C), a higher stage 2 (1.19C), or both plus stage 5.
- **Result:** only the tail change passes (52.4 min, the same protocol as `fmincon`'s best feasible point). Both stage-2 variants drop to 9.0 mV: the agent over-estimated that slack.
- **Learned:** the gain is 0.25 min, below the 0.3 min stopping rule. **Stop.**
