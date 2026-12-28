# PlateGuard: plating-aware fast charging with an estimated anode potential

**MathWorks Global Student Challenge 2026** · Category: Sustainability and Renewable Energy · Hub project: [Battery Fast Charging Optimization](https://github.com/mathworks/MATLAB-Simulink-Challenge-Project-Hub/tree/main/projects/Battery%20Fast%20Charging%20Optimization)

<!-- VIDEO: https://youtu.be/... (added at submission) -->

> **Start here (about 5 minutes):** (1) read the *At a glance* table and the chart below; (2) in MATLAB run `addpath(genpath(pwd)); run_tests` (about 1 to 3 minutes, ends with `24 checks passed`); (3) `build_observer_model; open_system('FastChargeObserver'); observer_setup(); sim('FastChargeObserver'); open_system('FastChargeObserver/Scope')` shows the charger with sensors only on a cell that differs from its model (third plot: estimated and true anode potential). The big tables (`margin_study`, `ageing_capstate`) take 15 to 90 minutes on a desktop; their results are already stored in `results/`.

Charge a battery too fast and metal lithium grows inside it (**lithium plating**). PlateGuard is a simulated charger that **estimates** when that is about to happen, from current, voltage and temperature, and eases off only then. It is shown in Simulink (the cell and the estimator run as MATLAB Function blocks). In simulation, on 1000 new cells inside the spread it was designed for, it needs 39 to 42 % less time than the safest constant current and none plates. **Limits that come with that headline:** in a more detailed physics model the gain from the main idea is not measurable, and **the two-state version is not safe for worn cells** (15 % lost anode capacity: 177 of 500 plate). A third filter state that estimates the lost capacity removes most of this in simulation at 25 °C (0 of 500 plate up to 15 % lost, 3 of 500 at 20 %, about 2 to 9 minutes slower), but not on the first charge of a badly worn or cold cell, and the worn cells in that test are built the way the filter models them. A check in the DFN and a remembered wear estimate are in section 3.1. Nothing was tested on a real cell.

**At a glance**

| | |
|---|---|
| **Claim** | A charger that estimates the anode potential and keeps a margin that follows the current needs 39 to 42 % less time than safe constant current and 13 to 19 % less than a per-temperature step table (simulation, new cells, 1000 cells not used for tuning). |
| **What did not hold up** | In the independent physics model (DFN) the margin that follows the current is not measurably better than a fixed one (section 3.2); with 15 % anode capacity lost the two-state charger plates on the design model (section 3.1). All reported, not hidden. |
| **Worn cells** | A third filter state estimates the lost capacity; the charger remembers it between charges and stops at the same state of charge instead of the same coulombs. No simulated plating from the second charge on the design model (25 % extra loss), and none in the DFN; a worn cell then takes 75 to 90 % of the usual charge. Off by default, not in the headline numbers. |
| **What it is** | A reference implementation and test bench in MATLAB and Simulink, runnable in free MATLAB Online, for the question "what does model uncertainty cost a plating-aware charger?". Not a product; nothing was tested on a real cell. |
| **Generative AI** | Claude Code as design agent, analyst and reviewer, with the log of what it got wrong (section 4, `ai/`). |

*Words used on this page:* **C-rate** = current relative to the cell's capacity (1C would fill it in about an hour); **SOC** = state of charge, how full the cell is; **CC-CV** = the usual charger: constant current, then constant voltage; **governor** = the part that sets the charging current (it takes the smallest of several current limits); **estimator / observer** = a copy of the cell model, corrected by the measured voltage, that guesses the anode potential the charger cannot measure; **anode potential** = the danger signal (plating starts below 0 mV); **floor** = the lowest anode potential the charger accepts (10 mV); **back-off** = the extra safety distance kept above the floor; **DFN** = a more detailed physics model (PyBaMM Doyle-Fuller-Newman) used as an independent check; **design model** = the simplified single particle model the charger is built and tuned on; **tuning cells** = the 480 simulated cells used to choose the settings; **plate** = a simulated cell whose anode potential goes below 0 mV (a model output, not a measurement).

**The main idea: the safety margin should follow the current.** What a charger does not know about a cell (its resistance, how fast lithium moves in it) distorts the anode potential, in our simulated cells, in proportion to the current (lost capacity and a wrong starting charge do not: see [section 6](#6-limits)). So instead of a fixed margin we keep

`required anode potential = 10 mV (floor) + back-off`, with `back-off = 9 mV + 0.35 × (modelled anode resistance) × current`

When this page says a "fixed 30 mV" or "46 mV" margin, it means the back-off: the floor comes on top for every estimator-based charger.

**How far this holds:** the gain over a fixed margin is measured on the design model with changed parameters. In the independent physics model (DFN) the two margin shapes come out about equal ([section 3.2](#32-against-a-physics-model-the-charger-does-not-know)). **And the two-state version is not safe for aged cells:** with 15 % of the anode capacity lost, 177 of 500 plate. A third filter state (lost capacity), remembered from charge to charge, removes this in simulation from the second charge on, see [section 3.1](#31-why-the-margin-shape-matters-on-the-design-model) and [section 6](#6-limits).

![Median charge time, 25 and 10 degC, 1000 cells that played no part in tuning](docs/headline.png)

**1000 simulated cells that played no part in tuning** (LG M50, noisy sensors, median time to add 70 % of a new cell's capacity: 10 → 80 % when new):

| Charger | 25 °C | Cells that plate | 10 °C | Cells that plate |
|---|---|---|---|---|
| Constant current, as fast as is safe | 110.5 min | 0 | 195.2 min | 0 |
| A step table made for that temperature, slowed until safe on the tuning cells | 83.4 min | 2 | 130.2 min | 0 |
| Estimator with a fixed 46 mV back-off (as safe on the tuning cells) | 101.5 min | 0 | 177.4 min | 0 |
| **PlateGuard** | **67.6 min** | **0** | **113.5 min** | **0** |
| PlateGuard with the capacity state (section 3.1) | 68.6 min | 0 | 117.0 min | 0 |

*Lower minutes are faster; "cells that plate" is out of 1000.* This holds for cells inside the tested spread (0 to 8 % lost anode capacity, drawn from a fixed quasi-random Halton sequence; at the 8 % edge alone 2 of 1000 plate); beyond that see the worn-cell table in section 3.1.

That is **39 to 42 % less time than safe constant current** and **13 to 19 % less than a table built for each temperature**, from one charger with one setting. All of this is simulation; nothing has been tested on a real cell.

![Simulink Scope: sensors-only charging of a worn cell](docs/observer_scope.jpg)

*`FastChargeObserver.slx` charging a worn cell the charger knows nothing about. Third plot: the estimated anode potential and the true one. The gap is the estimation error that the margin has to cover. This cell has lost 6 % of its capacity, inside the spread the charger was tuned for; with 15 % lost this two-state charger plates (section 3.1).*

**Where to look, by judging criterion**

| Criterion | Start here |
|---|---|
| MATLAB and Simulink | `simulink/build_observer_model.m`, `src/fleet_sim.m`, `src/charger_law.m`, `loop_stability.m`, `tests/run_tests.m` |
| Real-world relevance | section 3.2 (physics-model check) and section 6 (limits, worn cells) |
| Novelty | section 5 (a measured comparison, including a null result) |
| Code and documentation | `tests/run_tests.m` (24 checks; the count is the number printed by the script, and a few `check(` lines run once per case), `results/`, `validation/README.md` |
| Generative AI | `ai/GENAI-USAGE.md`, `ai/AGENT-LOG.md`, `ai/MARGIN-LOG.md` |
| Video | the link at the top (timestamps are in the video description) |

## 1. The problem

Lithium plates when the graphite anode's potential next to the separator drops below 0 V (vs Li/Li+). It costs capacity and can end in an internal short circuit. The usual CC-CV charger watches only the terminal voltage: at 1C and 25 °C a higher-fidelity model (PyBaMM DFN) of our cell reaches −30 mV, so it plates ([tables](docs/DETAILS.md)).

**Goal:** charge as fast as possible with voltage ≤ 4.2 V, core temperature ≤ 45 °C and no plating.

## 2. How it works

```
 ┌───────────┐  I   ┌──────────┐
 │  Governor ├─────►│  Cell    │   FastChargeObserver.slx
 │ (min of 4 │      │ ("real") │
 │  limits)  │      └────┬─────┘
 └─────▲─────┘           │ current, voltage, surface temperature + noise
       │   ┌───────────┐ │
       └───┤ Estimator │◄┘
           └───────────┘
```

1. **Cell model** (`src/spm_cell.m`): single particle model, finite-volume diffusion, Butler–Volmer kinetics, core/surface thermal model, parameters of Chen et al. 2020. Written by Claude Code from the equations (the checks are in `tests/run_tests.m`, also written with Claude Code); the author chose the model, the limits and the tests to keep, and accepted or rejected results.
2. **Governor** (`src/charger_law.m`, native Simulink blocks): one integrator driven by the **minimum** of four terms (current ceiling, voltage, core temperature, anode potential). One state, so no wind-up. CC-CV and step charging are special cases.
3. **Estimator** (`src/observer_step.m`): its own copy of the model plus a two-state Kalman filter on the voltage (lithium offset and extra resistance).
4. **Current-proportional margin** (`margin_study.m`): the safety distance above.

![Top level of FastChargeObserver.slx](docs/observer_model.jpg)

![Charger subsystem: current ceiling, voltage, temperature and plating loops into one min-select](docs/simulink_charger.jpg)

## 3. Results

### 3.1 Why the margin shape matters (on the design model)

Both margin shapes were tuned by one rule (quickest setting whose worst of 480 cells stays 2 mV above zero at 25 and 10 °C) and then tested on 1000 other cells ([`results/margin_study.md`](results/margin_study.md)). A fixed margin needs 46 mV and 101.5 min. The current-proportional one needs 9 mV + 0.35 R·I and 67.6 min. The reason is simple: most of the charge runs at low current, where a fixed margin protects against errors that are no longer there.

Our own first version used a fixed 30 mV margin, tested on 80 cells where none plated. On 1000 new cells it does plate (4 at 25 °C, 5 at 10 °C), and it is slower (76.0 and 132.8 min).

**Where it was not tuned** ([`results/margin_stress.md`](results/margin_stress.md)):

| 1000 cells | PlateGuard | Fixed 30 mV |
|---|---|---|
| 0 °C coolant | 165.1 min, 0 plate | 197.6 min, 7 plate |
| 35 °C coolant | 49.9 min, 0 plate | 54.9 min, 4 plate |
| Resistance spread twice the assumed one | 67.6 min, **8 plate** (worst −10.5 mV) | 76.0 min, 69 plate (worst −36.3 mV) |

The last row is the limit of the method: the margin covers the spread it was designed for. The 35 °C row also counts on a warm cell diffusing faster (`p.warmCredit`), an assumption the DFN does not confirm at 35 °C ([`docs/DETAILS.md`](docs/DETAILS.md)).

**Worn cells are the serious case** ([`results/ageing_check.md`](results/ageing_check.md)). The tuning cells lost 0 to 8 % of their anode capacity. When every cell loses more, the current-proportional margin fails and the large fixed one mostly holds:

| Cells that plate, 25 °C (500 per column) | 8 % lost | 10 % lost | 12 % lost | 15 % lost | 20 % lost |
|---|---|---|---|---|---|
| PlateGuard (68 to 72 min) | 1 | 13 | 57 | **177** | **327** |
| PlateGuard + 1 × abs(ds) (83 to 103 min) | 0 | 2 | 2 | 16 | 31 |
| PlateGuard + 2 × abs(ds) (95 to 151 min) | 0 | 0 | 2 | 3 | 11 |
| Fixed 46 mV (103 to 108 min) | 0 | 0 | 0 | 1 | 2 |
| **PlateGuard + capacity state** (71 to 80 min; [`results/ageing_capstate.md`](results/ageing_capstate.md)) | 0 | 0 | 0 | **0** | **3** |

**The fix: a third filter state.** Lost capacity is an error in the cell's state, not one that grows with current, so the current-proportional margin cannot see it. The last table row estimates it: the filter gets a gain `g` on the anode surface area (the anode lithium profile moves `g` times further from its start and the current density is `g` times larger), found from the voltage by the same Kalman filter (`pr.capState = 1`, [`ageing_capstate.m`](ageing_capstate.m)). It is off in all headline results (`pr.capState = 0`). It also runs in Simulink: `observer_setup([],[],[],[],[],[],true)`; on one cell with 20 % of its anode capacity lost, the two-state model plates (−4.2 mV) and this one does not (+13.8 mV, [`results/simulink_worn.md`](results/simulink_worn.md)).

- **Worn cells:** 0 of 500 plate from 0 to 15 % lost, 3 of 500 at 20 % (worst −2.1 mV); 2 to 9 minutes slower than the two-state charger.
- **Standard 1000 test cells:** 25 °C 68.6 min against 67.6, 0 of 1000 plate, worst margin +10.8 against +3.9 mV; 10 °C 117.0 against 113.5 min.
- **Before it was built,** a capacity oracle (the model given the true capacity, [`ageing_oracle.m`](ageing_oracle.m)) showed the failure comes from the unknown capacity.
- **Caveat 1:** the worn cells here are made by shrinking the anode surface area, which is exactly what `g` models; real ageing also changes resistance, lithium inventory and kinetics (the DFN check is below).
- **Caveat 2** ([`results/ageing_mixed.md`](results/ageing_mixed.md), 300 cells at 15 % area lost plus another change): with 30 % higher resistance 34 of 300 still plate (two states: 243); with a 5 % wrong start charge 1 (153); with 40 % slower anode diffusion 0 (181); with 40 % slower anode kinetics, outside the ±25 % the charger was tuned for, 200 (295). It fixes lost anode area and protects only partly when the cell is worn in several ways at once.

**Against the DFN, which the filter does not model** ([`validation/dfn_ageing_25C.md`](validation/dfn_ageing_25C.md), 20 cells per case, 25 °C): with 15 % of the anode material lost, or several kinds of wear at once, neither version plates. With 25 % lost, the two-state charger plates 16 of 20 and the capacity state 7 of 20. It helps and does not solve it.

**Remembering the wear.** Capacity does not reset between charges, so the charger can start from its last estimate `g` (`pr.g0`) and stop at the usual target divided by `g` (`pr.stopByG`): the same share of what the worn cell can still hold. Both are off by default, and the rule was added after the result above.

- DFN ([`validation/dfn_carry_25C.md`](validation/dfn_carry_25C.md), three charges in a row): 0 of 20 plate in every case, including 25 % lost, with 79 to 89 % of the usual charge delivered to worn cells (98 to 99 % to new ones).
- Design model ([`results/ageing_carry.md`](results/ageing_carry.md), 300 cells, 25 % extra loss): 99 of 300 plate on the first charge and 0 on the second and third, with 75 to 76 % delivered. Remembering `g` without the new stop rule still leaves 113 of 300: the remaining failures were overfilling. Values near −250 mV mean the simple model's anode surface is full, which is outside its range: read them as "overfilled", not as a potential.
- **Is it only the smaller charge?** No. The two-state charger given, cell by cell, exactly the same charge still plates 168 and 280 of 300 (15 % and 25 % extra loss, design model) and 5 of 20 in the DFN with 25 % lost ([`validation/dfn_control_25C.md`](validation/dfn_control_25C.md)), against 0 with the remembered estimate. With several kinds of wear at once the two-state charger also has no plating in the DFN and is faster for the same charge (65.1 against 74.9 min), and in the DFN the filter reads only part of the wear (median `g` 1.18 after three charges, about 1.33 would be true).
- Sensor gain and offset errors (±2 % current, ±5 mV, ±2 K, also combined): no new cell plates ([`results/robust_extra.md`](results/robust_extra.md)).

**Cold, 10 °C** (same file, 300 cells; "extra loss" is on top of the usual 0 to 8 %):

| Cells that plate (charge delivered) | Two states | Capacity state, first charge | Remembered estimate and stop rule, second charge |
|---|---|---|---|
| New cells | 0 (100 %) | 0 (100 %) | 0 (98 %) |
| 15 % extra loss | 162 (100 %) | 14 (100 %) | **0** (87 %) |
| 25 % extra loss | 300 (100 %) | 266 (100 %) | **0** (78 %) |

Earlier checks on the cause (stop point, offset limit, an extra margin on the lithium offset) are in [`docs/DETAILS.md`](docs/DETAILS.md#worn-cells-earlier-checks-on-the-cause).

**Other sensor noise** ([`results/noise_check.md`](results/noise_check.md)): 200 further cells with eight other noise sequences at 25 and 10 °C, 3200 runs, none plates. With each of the 1000 test cells reading its own part of the noise sequence (not one shared sequence) the result is the same: 0 of 1000 plate at 25 °C (67.6 min) and at 10 °C (113.5 min).

**Two design choices, varied without re-tuning** ([`results/sensitivity_check.md`](results/sensitivity_check.md), 1000 cells): at 25 °C a floor of 5, 10 and 20 mV gives 63.6, 67.6 and 76.8 min with 4, 0 and 0 cells plating, so the headline depends on the choice and 5 mV is not enough. Without the warm-cell credit the headline charger takes 70.3 min instead of 67.6 at 25 °C (113.5 at 10 °C, unchanged), none plates.

The "real" cells differ from the charger's model by: diffusion and rate constants ±25 %, resistances ±20 %, 0 to 8 % lost anode capacity, start SOC ±3 %. A different noisy-sensor study with 40 cells and an open-loop comparison is in [`robustness_mc.m`](robustness_mc.m).

### 3.2 Against a physics model the charger does not know

The same charger (a Python copy, checked against MATLAB by `validation/check_port.py`) runs once a second against PyBaMM's Doyle-Fuller-Newman model with perturbed parameters and noisy sensors. The DFN has electrolyte dynamics that the charger's model does not have.

| Median time, closed loop on the DFN | 25 °C (40 cells) | 10 °C (20 cells) |
|---|---|---|
| **PlateGuard** | **71.9 min** | **114.4 min** |
| Estimator with a fixed 30 mV margin | 80.4 min | 131.4 min |
| Six-stage table made for that temperature, slowed as in 3.1 | 83.4 min | 130.2 min |

No cell plates with any of the three. These settings were all chosen on the design model, which is more cautious than the DFN (even the worst cell stays about 23 mV above zero), so this table is a safety check and not a measure of who is fastest. Tables: [25 °C](validation/dfn_closed_loop_25C.md), [10 °C](validation/dfn_closed_loop_10C.md). These runs are isothermal, and in this DFN parameter set only the reaction rates slow down in the cold, not diffusion, so the 10 °C column flatters every charger.

**The same tuning rule for everyone, inside the DFN** (`validation/dfn_fair.py`). Each charger gets one setting, re-chosen on 12 DFN cells (the fastest that keeps the anode at +10 mV or more), and is then run on 40 other cells ([table](validation/dfn_fair_25C.md)):

| 25 °C, 40 cells | median time | worst anode potential | cells below +10 mV | cells that plate |
|---|---|---|---|---|
| **Feedback on the estimate** (our back-off, re-tuned to about zero) | **54.9 min** | +5.5 mV | 8 | 0 |
| Six-stage table, scaled | 63.6 min | +6.8 mV | 4 | 0 |
| Two-step current, shape and size tuned | 72.7 min | +7.7 mV | 4 | 0 |
| Constant current | 93.0 min | +7.0 mV | 4 | 0 |

Feedback on the estimate stays the quickest, 14 % ahead of the best fixed profile, though not at exactly equal safety: it dips a little lower on the hardest cells. The rule also chose almost **no back-off** for it: in the DFN the 10 mV floor alone is enough, so here the speed comes from the feedback and the back-off is a reserve.

**Does the margin's shape matter in the DFN?** Not measurably. With the floor of the rule raised to +25 mV, so that both need a back-off ([table](validation/dfn_fair_margin_25C.md)):

| 25 °C, 40 cells | median time | worst anode potential | cells below +25 mV |
|---|---|---|---|
| Back-off follows the current (0.81 × ours) | 68.8 min | +21.7 mV | 5 |
| Fixed back-off (16.7 mV) | 67.6 min | +18.1 mV | 8 |

The fixed margin is 1 minute quicker and reaches a little deeper. So the large gain of section 3.1 depends on cells that differ from the model the way ours do there (errors that grow with current). Whether real cells do is something only laboratory data can answer.

### 3.3 When the charger can see inside (design tool, not a product)

Fed with the model state instead of an estimate, the same governor charges the nominal cell at 25 °C in **48.7 min**, against 72.6 min for the constant current that is about as safe in the DFN (it dips 3.6 mV below zero at 25 °C in MATLAB, so it is not quite safe, `results/summary.md`) and 55.3 min for the best two-step charge found in the DFN. A generative-AI agent designed a fixed six-stage table that reaches **52.7 min** (section 4). These times are for the one nominal cell: they leave no room for cells that differ, so they cannot be compared with the 67.6 min above. Cold, weak-cooling and DFN replay tables: [`docs/DETAILS.md`](docs/DETAILS.md).

A digital charger also needs smaller gains than the continuous one: `loop_stability.m` finds the largest stable gain (38.6 at 25 °C, 13.4 at 0 °C) for the plating loop on the true cell state (a pole analysis; the Control System Toolbox column repeats it with `margin`, from the same linearisation; the estimator and the min-select are not in this loop), and the 1 s charger uses 10, which is only 1.3 times below the 0 °C limit ([plot](docs/loop_nyquist.png)).

## 4. How MATLAB, Simulink and generative AI were used

| Tool | Used for |
|---|---|
| **MATLAB** | Cell model, estimator, vectorised 1000-cell studies (`src/fleet_sim.m`), tests |
| **Simulink** | `FastChargeSPM.slx` and `FastChargeObserver.slx`, both built by script |
| **Optimization, Control System, Statistics toolboxes** | `fmincon`, `allmargin` and Nyquist, `bayesopt` |
| **Generative AI (Claude Code)** | Design agent, analyst, reviewer and co-engineer (below) |

- **Analyst** ([`ai/MARGIN-LOG.md`](ai/MARGIN-LOG.md)): asked to fix the weakest part, it traced the cost to the fixed margin, proposed the current-proportional one, and tested it. It also reports what failed: current pulses and filter tuning hardly helped, and its first attractive setting plated 1.5 % of new cells.
- **Design agent in a loop** ([`ai/AGENT-LOG.md`](ai/AGENT-LOG.md)): wrote six-stage protocols with a physical reason for each, the `.m` evaluator scored them, it read the scores and wrote the next round (11 rounds, 37 candidates). It changed its own scoring tool to see every stage, and re-designed after a DFN replay showed that its "safe" tables plated.
- **A fresh agent on a new question** ([`ai/cold/`](ai/cold/README.md)): 91.4 min at 10 °C in 24 tries. `bayesopt` needed 97.7 min or more even with 96. A plain stage-by-stage search that reads the same information reaches 93.6 min, and one try that cuts the governor's own current into six equal steps reaches 94.3 min (on the warm task 54.5 min, just under the safety limit at 9.4 mV, and 53.3 min with the agent's step edges), so most of the gap to `bayesopt` is the information, not the AI, and the agent's edge over simple engineering is small. These are single-nominal-cell tables.
- **Reviewer:** separate AI sessions attacked the results and found real errors (a 1 s loop that oscillated in the cold, a weak baseline), which were fixed. Every headline was attacked: the first version's "no cell plates" failed on 1000 new cells (4 plate at 25 °C), the agent's round-5 winner plated in the DFN, and in the DFN the current-following margin did no better than a fixed one. All three are reported here. In a later review (23 Dec) a panel of AI reviewers suggested that the worn-cell failure came from overcharging a worn cell or from the estimator's offset limit; both were tested and neither was the cause (section 3.1), and the capacity-oracle test then pointed to the real cause, an unknown capacity, which led to the third filter state (section 3.1).

Full account: [`ai/GENAI-USAGE.md`](ai/GENAI-USAGE.md).

![AI design loop](results/fig_ai_loop.png)

## 5. What is new, and what is not

Charging that holds an estimated anode potential is established research (Chu et al., *Applied Energy* 204, 2017; Couto et al., *IEEE TCST* 30, 2022), and a safety margin that grows with current is ordinary engineering reasoning about model error. What this project adds is a complete, scriptable Simulink build that runs in **free MATLAB Online**, a measured comparison of margin shapes on thousands of cells against fair opponents (with an honest null result in the physics model and a failure on worn cells), and a logged account of generative AI doing engineering work, including its failures.

**Related work** (read before judging novelty):

| Work | Relation to PlateGuard |
|---|---|
| Chu et al. 2017; Couto et al. 2022 (above) | Hold an estimated anode potential with a model-based charger: the same basic idea. |
| ["An Algorithmic Safety VEST For Li-ion Batteries During Fast Charging"](https://arxiv.org/abs/2108.07833) (2021) | Adds margins on the plating potential for model and ageing uncertainty. The closest relative of our margin; it handles the ageing case that fails here. |
| Zhang, Wik et al. 2025, ["Machine learning-based lifelong estimation of lithium plating potential"](https://research.chalmers.se/en/publication/544434) | Tracks the plating potential over the whole life of a cell, on three-electrode cells. This is where our worn-cell gap is being closed in research. |
| MathWorks, ["Generating Safe Fast-Charge Profiles for EV Batteries"](https://www.mathworks.com/company/technical-articles/generating-safe-fast-charge-profiles-for-ev-batteries.html) | Derates current at an anode-potential threshold on a Simscape Battery model; it sets the threshold "arbitrarily" to 50 mV. Our floor of 10 mV is also a design choice, not a measured plating onset (how the results change with it: section 3.1). |

## 6. Limits

- Simulation only, one cell type; thermal and activation-energy values are assumed (marked ASSUMED in `src/cell_params.m`).
- The 1000-cell studies use the design model with changed parameters as the "real" cell. Section 3.2 is the check with a different model.
- One of the design model's resistances was calibrated so that the governor stays safe in the DFN, so that agreement is not an independent test.
- **Worn cells:** the headline (two-state) charger is not safe for them (section 3.1). The capacity-state version helps, in simulation, mainly for worn cells built the way its filter models them; on the first charge of a badly worn or cold cell it still plates, and only the remembered estimate removes that (section 3.1). It was tested on cells built that way (anode surface-area loss; with slower anode kinetics on top 200 of 300 still plate), and in the DFN only at 25 °C and for the wear cases in section 3.1; never on a real cell. The headline numbers do not use it. Widening the margin when the estimator is unsure reduces the plating but does not remove it and slows every cell. No pack effects.
- In the Simulink models the governor is a continuous integrator and only the estimator is sampled; the fully digital 1 s loop is in `src/fleet_sim.m` and the DFN check.
- Simscape Battery is not part of the free plan used here. It is the next step as an independent plant, then hardware.
- "Plates" means a simulated anode potential below 0 mV; the 10 mV floor and 0 mV line are design choices, not measured plating onsets. "None of 1000 plates" bounds the plating rate only to about 0.3 % (95 %, rule of three). The test cells were drawn from bounded uniform ranges, so it says nothing about tails beyond them.
- The headline studies use sensor noise only (3 mV, 20 mA, 0.3 K); gain errors and offsets were checked separately on 300 new cells (`results/robust_extra.md`).

**Who could use this, what they must believe, and the gap to a pilot.** A battery or charger team could use it as a reference for how much speed a plating-aware charger gives up when the model is wrong. To use the numbers they would have to believe that the cell model transfers to their cell, that capacity loss can be estimated, and that 0 to 10 mV on the modelled anode potential is the right plating limit. A pilot would first need: parameters identified from real cells and checked against a three-electrode cell or teardown; cycle-life data (only capacity fade over hundreds of cycles shows less plating); an ageing-aware estimator; pack effects (cell spread, thermal gradients); and compute and functional-safety fit on a real battery management system. None of these is done here.

**Size of the estimator.** It carries 27 numbers between steps (22 cell-model states, 2 filter offsets, 3 covariance entries) and evaluates the cell model 4 times in each 1 s step: one prediction, two for the voltage sensitivity, one for the outputs ([`src/observer_step.m`](src/observer_step.m)). The filter uses one voltage measurement, so its update needs a scalar division, no matrix inverse. With the capacity state it is 32 numbers and 5 evaluations. It has not been timed or run on a battery-management processor.

## 7. Run it

MATLAB with Simulink; `fmincon`, `bayesopt` and one column of `loop_stability` need their toolboxes. MATLAB Online basic has all of those toolboxes, but limits a computation to about 15 minutes at a time: `run_tests`, the models and most scripts fit, while `margin_study` (about 15 to 20 minutes) and the 1000-cell studies are best run on a desktop MATLAB or split into steps. The stored results were computed with MATLAB R2026b or Octave 11.3 as each file says; the PyBaMM checks need local Python and cannot run in MATLAB Online. Result files for the MATLAB-only studies (`bayesopt_*`, `optimizer_comparison`, `loop_stability`'s toolbox column) were run in MATLAB Online and their numbers copied by hand into the files, which say so; every other results file is written by its script.

Get the code with `git clone https://github.com/Khozhijon/plateguard` (or "Download ZIP" on GitHub), open MATLAB Online (free with a MathWorks account) and upload or open the folder, then start with the first two lines; `run_tests` ends with `24 checks passed` (`19 checks passed` in Octave).

```matlab
addpath(genpath(pwd))
run_tests                          % 24 checks, incl. Simulink vs MATLAB agreement (19 in Octave, which has no Simulink)
build_observer_model               % FastChargeObserver.slx (worn cell, sensors only)
open_system('FastChargeObserver'); observer_setup(); sim('FastChargeObserver');
open_system('FastChargeObserver/Scope')  % current, voltage, anode potential (true and estimated), core temperature
margin_study                       % the headline table (about 20 minutes)
margin_stress, noise_check         % where it was not tuned; other noise
ageing_capstate, ageing_mixed        % worn cells with the third filter state (about 1 hour and 25 minutes; desktop)
ageing_carry, robust_extra           % remembered wear estimate; sensor errors and cold (about 1 hour; desktop)
sensitivity_check                  % other floors; no warm-cell credit (about 2 minutes)
worn_cell, worn_cell(10)           % one worn cell, warm and cold
build_fastcharge_model             % FastChargeSPM.slx (governor sees the model state)
run_all(true), stress_cases        % nominal and stress tables
evaluate_candidates('ai/candidates/round11.json')   % the agent's scoring tool
compare_bayesopt('cold'), stage_search, fair_baselines, ageing_check
```

The DFN checks need Python 3.12 and `pip install -r validation/requirements.txt`: `python validation/check_port.py`, `python validation/closed_loop_dfn.py 40 25`, `python validation/closed_loop_dfn.py 20 10`, `python validation/dfn_fair.py 25`, `python validation/dfn_fair.py 25 3 margin 25`, `python validation/replay_in_dfn.py`. Worn cells in the DFN: `python validation/dfn_ageing.py 20 25`, then `python validation/dfn_carry.py 3 25`, then `python validation/dfn_control.py 25` (about an hour).

```
src/ cell model, governor law, estimator, simulators     simulink/ model build scripts
ai/ agent briefs, candidates, logs                        validation/ PyBaMM checks
tests/ run_tests.m    results/ tables and figures         docs/ details and screenshots
```

## Credits

Lead developer: Khozhijon. I led the project from idea to submission and directed an AI pair-programmer (Claude Code) that helped write the code, which I reviewed and tested.

Parameters (LG M50, Chen2020 set as distributed in PyBaMM): Chen et al., *J. Electrochem. Soc.* 167 (2020) 080534. Validation: PyBaMM (BSD-3). License: MIT.
