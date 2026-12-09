# PlateGuard: plating-aware fast charging with an estimated anode potential

**MathWorks Global Student Challenge 2026** · Category: Sustainability and Renewable Energy · Hub project: [Battery Fast Charging Optimization](https://github.com/mathworks/MATLAB-Simulink-Challenge-Project-Hub/tree/main/projects/Battery%20Fast%20Charging%20Optimization)

<!-- VIDEO: https://youtu.be/... (added at submission) -->

Charge a battery too fast and metal lithium grows inside it (**lithium plating**). PlateGuard is a simulated charger that **estimates** when that is about to happen, from current, voltage and temperature, and eases off only then. It is shown in Simulink (the cell and the estimator run as MATLAB Function blocks). In simulation it charges 39 to 42 % faster than the safest constant current, and none of 1000 test cells plates. **It is not yet safe for worn cells** (see below).

*Words used on this page:* **anode potential** = the danger signal (plating starts below 0 mV); **back-off** = the safety distance kept above the floor; **DFN** = a more detailed physics model used as an independent check; **plate** = a simulated cell that goes below 0 mV.

**The main idea: the safety margin should follow the current.** What a charger does not know about a cell (its resistance, how fast lithium moves in it) distorts the anode potential, in our simulated cells, in proportion to the current (lost capacity and a wrong starting charge do not: see [section 6](#6-limits)). So instead of a fixed margin we keep

`required anode potential = 10 mV (floor) + back-off`, with `back-off = 9 mV + 0.35 × (modelled anode resistance) × current`

When this page says a "fixed 30 mV" or "46 mV" margin, it means the back-off: the floor comes on top for every estimator-based charger.

**How far this holds:** the gain over a fixed margin is measured on the design model with changed parameters. In the independent physics model (DFN) the two margin shapes come out about equal ([section 3.2](#32-against-a-physics-model-the-charger-does-not-know)). **And it is not yet safe for aged cells:** with 15 % of the anode capacity lost, 353 of 1000 plate ([section 6](#6-limits)).

**1000 simulated cells that played no part in tuning** (LG M50, noisy sensors, median time to add 70 % of a new cell's capacity: 10 → 80 % when new):

| Charger | 25 °C | Cells that plate | 10 °C | Cells that plate |
|---|---|---|---|---|
| Constant current, as fast as is safe | 110.5 min | 0 | 195.2 min | 0 |
| A step table made for that temperature, slowed until safe on the tuning cells | 83.4 min | 2 | 130.2 min | 0 |
| Estimator with a fixed 46 mV back-off (as safe on the tuning cells) | 101.5 min | 0 | 177.4 min | 0 |
| **PlateGuard** | **67.6 min** | **0** | **113.5 min** | **0** |

*Lower minutes are faster; "cells that plate" is out of 1000.* This holds for cells inside the tested spread (up to about 8 % lost anode capacity); beyond that see the worn-cell table in section 3.1.

That is **39 to 42 % quicker than safe constant current** and **13 to 19 % quicker than a table built for each temperature**, from one charger with one setting. All of this is simulation; nothing has been tested on a real cell.

![Simulink Scope: sensors-only charging of a worn cell](docs/observer_scope.jpg)

*`FastChargeObserver.slx` charging a worn cell the charger knows nothing about. Third plot: the estimated anode potential and the true one. The gap is the estimation error that the margin has to cover.*

**Where to look, by judging criterion**

| Criterion | Start here |
|---|---|
| MATLAB and Simulink | `simulink/build_observer_model.m`, `src/fleet_sim.m`, `src/charger_law.m`, `loop_stability.m`, `tests/run_tests.m` |
| Real-world relevance | section 3.2 (physics-model check) and section 6 (limits, worn cells) |
| Novelty | section 5 (a measured comparison, including a null result) |
| Code and documentation | `tests/run_tests.m` (24 checks), `results/`, `validation/README.md` |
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

1. **Cell model** (`src/spm_cell.m`): single particle model, finite-volume diffusion, Butler–Volmer kinetics, core/surface thermal model, parameters of Chen et al. 2020. Written from the equations.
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

The last row is the limit of the method: the margin covers the spread it was designed for.

**Worn cells are the serious case** ([`results/ageing_check.md`](results/ageing_check.md)). The tuning cells lost 0 to 8 % of their anode capacity. When every cell loses more, the current-proportional margin fails and the large fixed one mostly holds:

| 1000 cells that plate, 25 °C | 8 % lost | 10 % lost | 15 % lost |
|---|---|---|---|
| PlateGuard (68 to 70 min) | 2 | 28 | **353** |
| Fixed 46 mV (104 to 107 min) | 1 | 1 | 2 |

Lost capacity is an error in the cell's state, not one that grows with current, so this margin cannot see it. The charge also adds 70 % of a *new* cell's capacity, which takes a worn cell past 80 %.

**Other sensor noise** ([`results/noise_check.md`](results/noise_check.md)): 200 further cells with eight other noise sequences at 25 and 10 °C, 3200 runs, none plates.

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

Fed with the model state instead of an estimate, the same governor charges the nominal cell at 25 °C in **48.7 min**, against 72.6 min for the constant current matched to its time (it dips 3.6 mV below zero at 25 °C in MATLAB, so it is not quite safe, `results/summary.md`) and 55.3 min for the best two-step charge found in the DFN. A generative-AI agent designed a fixed six-stage table that reaches **52.7 min** (section 4). These times are for the one nominal cell: they leave no room for cells that differ, so they cannot be compared with the 67.6 min above. Cold, weak-cooling and DFN replay tables: [`docs/DETAILS.md`](docs/DETAILS.md).

A digital charger also needs smaller gains than the continuous one: `loop_stability.m` finds the largest stable gain (38.6 at 25 °C, 13.4 at 0 °C) with the Control System Toolbox, and the 1 s charger uses 10 ([plot](docs/loop_nyquist.png)).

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
- **Reviewer:** separate AI sessions attacked the results and found real errors (a 1 s loop that oscillated in the cold, a weak baseline), which were fixed. Every headline was attacked: the first version's "no cell plates" failed on 1000 new cells (4 plate at 25 °C), the agent's round-5 winner plated in the DFN, and in the DFN the current-following margin did no better than a fixed one. All three are reported here.

Full account: [`ai/GENAI-USAGE.md`](ai/GENAI-USAGE.md).

![AI design loop](results/fig_ai_loop.png)

## 5. What is new, and what is not

Charging that holds an estimated anode potential is established research (Chu et al., *Applied Energy* 204, 2017; Couto et al., *IEEE TCST* 30, 2022), and a safety margin that grows with current is ordinary engineering reasoning about model error. What this project adds is a complete, scriptable Simulink build that runs in **free MATLAB Online**, a measured comparison of margin shapes on thousands of cells against fair opponents (with an honest null result in the physics model and a failure on worn cells), and a logged account of generative AI doing engineering work, including its failures.

## 6. Limits

- Simulation only, one cell type; thermal and activation-energy values are assumed (marked ASSUMED in `src/cell_params.m`).
- The 1000-cell studies use the design model with changed parameters as the "real" cell. Section 3.2 is the check with a different model.
- One of the design model's resistances was calibrated so that the governor stays safe in the DFN, so that agreement is not an independent test.
- **Not safe for aged cells yet** (section 3.1): the charger does not estimate capacity. That is the first thing to fix, by estimating capacity or by widening the margin when the estimator is unsure. No pack effects.
- In the Simulink models the governor is a continuous integrator and only the estimator is sampled; the fully digital 1 s loop is in `src/fleet_sim.m` and the DFN check.
- Simscape Battery is not part of the free plan used here. It is the next step as an independent plant, then hardware.

## 7. Run it

MATLAB with Simulink; `fmincon`, `bayesopt` and one column of `loop_stability` need their toolboxes. MATLAB Online basic has all of them.

```matlab
addpath(genpath(pwd))
run_tests                          % 24 checks, incl. Simulink vs MATLAB agreement (19 in Octave, which has no Simulink)
build_observer_model               % FastChargeObserver.slx (worn cell, sensors only)
open_system('FastChargeObserver'); observer_setup(); sim('FastChargeObserver');
margin_study                       % the headline table (about 20 minutes)
margin_stress, noise_check         % where it was not tuned; other noise
worn_cell, worn_cell(10)           % one worn cell, warm and cold
build_fastcharge_model             % FastChargeSPM.slx (governor sees the model state)
run_all(true), stress_cases        % nominal and stress tables
evaluate_candidates('ai/candidates/round11.json')   % the agent's scoring tool
compare_bayesopt('cold'), stage_search, fair_baselines, ageing_check
```

The DFN checks need Python 3.12 and `pip install -r validation/requirements.txt`: `python validation/check_port.py`, `python validation/closed_loop_dfn.py 40 25`, `python validation/closed_loop_dfn.py 20 10`, `python validation/dfn_fair.py 25`, `python validation/dfn_fair.py 25 3 margin 25`, `python validation/replay_in_dfn.py`.

```
src/ cell model, governor law, estimator, simulators     simulink/ model build scripts
ai/ agent briefs, candidates, logs                        validation/ PyBaMM checks
tests/ run_tests.m    results/ tables and figures         docs/ details and screenshots
```

## Credits

Lead developer: Khozhijon. I led the project from idea to submission and directed an AI pair-programmer (Claude Code) that helped write the code, which I reviewed and tested.

Parameters: Chen et al., *J. Electrochem. Soc.* 167 (2020) 080534. Validation: PyBaMM (BSD-3). License: MIT.
