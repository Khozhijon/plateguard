# PlateGuard: details

Background tables for the [main page](../README.md). All results are simulation, LG M50 (5 Ah), 10 to 80 % charge.

## 1. Constant-current baselines in the DFN

The textbook CC-CV charger (constant current, then constant voltage) only watches the terminal voltage. In PyBaMM's DFN model of our cell at 25 °C:

| CC-CV rate | 10→80 % time | Lowest anode potential (DFN) |
|---|---|---|
| 0.5C | 85.5 min | +19.4 mV |
| 0.59C | 72.5 min | +8.5 mV |
| 0.70C | 61.1 min | **−4.0 mV** (plating) |
| 1C | 42.9 min | **−30.3 mV** (plating) |
| 2C | 22.7 min | **−92.4 mV** (plating) |

Times in this table come from the DFN runs; the design model's differ by up to 0.2 min.

One constant current is a weak opponent, so we also searched two-step charges in the same model (`validation/two_step_baseline.py`): the fastest one at least as safe as the governor is 0.95C to 55 % and then 0.58C, **55.3 min** at +8.8 mV.

## 2. The designs at the nominal cell (governor sees the model state)

`run_all` and `stress_cases` reproduce these numbers.

### Nominal cell

| Protocol | Coolant | 10→80 % [min] | Peak core T [°C] | Lowest anode potential, design model [mV] | Lowest anode potential, DFN replay [mV] |
|---|---|---|---|---|---|
| CC-CV 0.59C (baseline) | 25 °C | 72.6 | 27.4 | −3.6 | +8.5 |
| CC-CV 1C | 25 °C | 42.9 | 30.8 | −43.8 | **−30.3** |
| **AI-designed six stages** | 25 °C | **52.7** | 31.5 | 9.6 | +11.9 |
| AI + `fmincon` refinement | 25 °C | 52.4 | 31.5 | 9.6 | +11.8 |
| **Governor** | 25 °C | **48.7** | 32.3 | 10.8 | +8.8 |
| CC-CV 0.59C | 35 °C | 72.6 | 36.8 | 18.0 | +25.6 |
| AI-designed six stages | 35 °C | 52.7 | 40.4 | 30.2 | +29.7 |
| Governor, no credit for a warm cell | 35 °C | **43.9** | 42.2 | 10.7 | +17.5 |
| Governor, with warm-cell credit | 35 °C | 35.2 | 43.5 | 10.9 | **−9.2** (not confirmed) |

Reading the table honestly:
- **The baseline** is matched on the DFN result, not on the design model. By the design model's own +10 mV rule, 0.59C would fail and the safe constant current would be slower. So the comparison favours the baseline.
- **35 °C.** The design model assumes a warm cell diffuses faster. The DFN parameter set has no temperature dependence in diffusion, and it does **not** confirm the 35.2 min charge. The number to quote at 35 °C is **43.9 min** (`p.warmCredit = false`), which the DFN does confirm. `warmCredit` is on by default in `src/cell_params.m`.
- The AI protocol passes the 10 mV rule within the 0.5 mV solver tolerance (9.6 mV).
- **Warm credit at 25 °C.** The cell warms itself to about 32 °C and the design model then lets lithium diffuse faster. Without that assumption the governor needs 51.9 min instead of 48.7, so a good part of its lead over the fixed table depends on it. The 48.7 min current profile itself stays at +8.8 mV in the DFN, whose diffusivity does not change with temperature.

![Simulink Scope: the governor on the nominal cell, 25 °C](simulink_scope.jpg)

*`FastChargeSPM.slx`, 25 °C: the current eases down so that the anode potential (third plot) stays on its limit.*

![Protocols at 25 °C](../results/fig_protocols_25C.png)

### Cold cell and weak cooling

| Scenario | Protocol | Time [min] | Peak core T [°C] | Design model [mV] | DFN [mV] |
|---|---|---|---|---|---|
| 10 °C | CC-CV 0.59C | 72.7 | 13.4 | −43.9 | **−20.7** |
| 10 °C | AI six stages | 52.7 | 18.5 | −54.1 | **−18.0** |
| 10 °C | Governor | 83.5 | 15.6 | +11.4 | +25.1 |
| 35 °C, weak cooling | Governor, with warm credit | 38.5 | 44.5 | +10.9 | **−12.1** (not confirmed) |

In the cold, both fixed protocols tuned for room temperature plate. The governor slows down by itself. (This is again the governor that sees the model state; the sensors-only charger is on the [main page](../README.md), including a table made for each temperature.) The DFN parameter set does not slow diffusion in the cold, so its 10 °C values are optimistic. With weak cooling the temperature loop takes over and holds the core below 45 °C (see the 35 °C warm-credit note above for the DFN value).

## 3. A digital charger needs smaller gains

The governor of section 2 runs in continuous time. A real charger updates its current in steps (here once a second), and then the same gain can make a limit loop oscillate: one step multiplies the error by `1 - kP * Ts * S`, where `S` is how far the anode potential moves per ampere. `S` grows in the cold.

An AI review of this repository found that the first sensors-only version, which still used the continuous-time gain `kP = 50`, did oscillate and let the cold worn cell plate. `loop_stability.m` shows why, from the poles of the linearised loop and again as a gain margin with the Control System Toolbox:

| Coolant | Largest stable `kP` [A/(V s)] |
|---|---|
| 25 °C | 38.6 |
| 10 °C | 21.1 |
| 0 °C | 13.4 |

These limits are for the governor loop alone: the analysis feeds it the true state and leaves the estimator's own dynamics out, so with sensors only it is a guide, backed by the time simulations, not a stability proof.

The current-proportional back-off adds about 9 % to `S`, so `kP = 10` stays well inside these limits. The 1 s charger now uses `kP = 10` and a one-minute soft start (`src/sampled_gains.m`). On the nominal cell it charges in 48.9 min at 25 °C and 83.7 min at 10 °C (48.7 and 83.5 min in continuous time), with the anode potential no lower than 9 mV, and `run_tests` checks for a smooth current and no plating at 10 and 0 °C.

![Nyquist plot of the plating loop](loop_nyquist.png)

*Loop transfer function at the worst operating point. With `kP = 50` the curve passes to the left of −1 (unstable); with `kP = 10` it stays to the right.*

## 4. The design agent and the optimisers

**What the agent did in the loop** ([`ai/AGENT-LOG.md`](../ai/AGENT-LOG.md)):
- Saw that fixing one stage only moved the problem to the next, and **changed its own evaluation tool** to report every stage.
- After the DFN failure and recalibration, re-designed from round 6.
- Reached 52.7 min. `fmincon` seeded with that design found 52.4 min. `fmincon` started from a slow 0.4C table reached only 106.6 min within the same 74 simulations and 54.6 min after 652 ([`results/optimizer_comparison.md`](../results/optimizer_comparison.md); one start, so not a general verdict on optimisers).

**A harder test: a new question, a fresh agent** ([`ai/cold/`](../ai/cold/README.md)). A new Claude Code agent started in an empty folder with only the brief and the simulator, and was asked for something no earlier round had tried: the best six-stage protocol at **10 °C**.

| At 10 °C | Candidates tried | Charge time |
|---|---|---|
| Fastest constant current that keeps +10 mV (0.28C) | | 152.9 min |
| `bayesopt`, 3 seeds | 24 | 116.7 / 149.1 / 118.7 min |
| `bayesopt`, 3 seeds, four times the budget | 96 | 97.7 / 99.6 / 98.4 min |
| Plain stage-by-stage search, reading the same per-stage margins (`stage_search.m`) | 24 | 93.6 / 93.7 min |
| **Claude Code agent** | **24** | **91.4 min** |
| Closed-loop governor, for reference (not a fixed protocol) | | 83.5 min |

**A simple trick comes close, and that matters.** If the governor can be simulated, cutting its current into six equal steps and taking the lowest current of each gives a table without any design loop (`fair_baselines('staircase')`): **94.3 min** on the cold task in one try (agent: 91.4 min) and about 54.5 min on the warm task (agent: 52.7 min). Both sit right on the limit: the lowest anode potential is 9.4 to 10.2 mV against a 10 mV target, so a small numerical difference decides whether they pass the 9.5 mV line (Octave values: [`results/baseline_staircase.md`](../results/baseline_staircase.md)). With the agent's step edges the warm table gives about 53.3 min, within limits. The agent's own designs pass in both tools ([`results/matlab_check.md`](../results/matlab_check.md)). The agent's remaining edge is small. Its value here is a design with written reasons from a scoring tool alone, not a better optimum than control theory already gives.

On the warm task of rounds 1–11, `bayesopt` reached 62.1–70.9 min with the same 37 candidates and 56.5–58.1 min with 148, against 52.7 min for the agent (`results/bayesopt_*.md`). This is one agent run per task and one `bayesopt` set-up, and the agent also reads the lowest anode potential of every stage, which `bayesopt` does not. **Most of the gap to `bayesopt` is that information, not AI reasoning:** a plain stage-by-stage secant search that reads the same margins (`stage_search.m`, `results/stage_search.md`, 24 tries) reaches 54.2 to 54.6 min on the warm task and 93.6 to 93.7 min on the cold one. The agent is 2 to 3 minutes better than that, from one run each. What it adds beyond the search is the diagnosis along the way: changing its own scoring tool, and re-designing after the DFN replay.

Rounds 1–11 were scored in GNU Octave (same `.m` files) and re-scored in MATLAB R2026b: times agree within 0.003 min and every pass or fail is the same ([`ai/rescored/comparison.md`](../ai/rescored/comparison.md)). Full account: [`ai/GENAI-USAGE.md`](../ai/GENAI-USAGE.md).

## Worn cells: earlier checks on the cause

Done before the capacity state was built (README section 3.1).

Two checks on the cause: stopping at 70 % of the *worn* cell's own capacity instead of a new cell's does not change a single plating count (the plating happens earlier in the charge), and widening the estimator's offset limit from 8 % to 15 % changed nothing either (not kept as a script; the `abs(ds)` rows of the README table were run with the limit at 8 %). An extra margin proportional to the estimated lithium offset `ds` (the `abs(ds)` rows, option `boD`) helps, but it is a partial mitigation: it costs 10 to 19 minutes (15 to 28 %) *inside* the design spread (1000 cells: 67.6, 77.5 and 86.5 min for gains 0, 1 and 2) and at 20 % lost it still plates 31 and 11 of 500 cells (fixed 46 mV: 2), with gain 2 slower than the fixed rule (151 against 108 min). The fixed 46 mV rule is much safer on worn cells (1 and 2 of 500 plate at 15 and 20 %) but about 50 % slower on healthy ones (103 against 68 min at 8 % lost), and it is not immune either (8 of 1000 plate with ±40 % interface resistance, [`results/margin_stress.md`](../results/margin_stress.md)). The `abs(ds)` option is off in all headline results.
