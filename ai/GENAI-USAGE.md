# How generative AI was used

Tool: **Claude Code** (Anthropic), an agentic coding assistant that reads and writes files, runs GNU Octave and Python on the laptop, and operates MATLAB Online in the browser. Lead developer: Khozhijon. I led the project from idea to submission and directed an AI pair-programmer (Claude Code) that helped write the code, which I reviewed and tested.

Generative AI played three roles. Each one is backed by files in this repository.

## 1. Co-engineer for the model and code (development workflow)
- Wrote the first versions of the finite-volume single particle model (`src/spm_cell.m`) from the Chen 2020 equations, the governor (`src/charger_law.m`) and the script that builds the Simulink model (`simulink/build_fastcharge_model.m`).
- Wrote the physics tests in `tests/run_tests.m` (lithium conservation, OCV window, coulomb counting, limits) and ran them after every change.
- Built the validation chain (`validation/`): a PyBaMM DFN cross-check, then a **replay of the designed profiles of the nominal cell in the DFN** (the many-cell studies were not replayed this way; their DFN check is the closed loop below). That replay showed the first designs plated in the DFN although the reduced model said they were safe. The AI diagnosed the cause (the separator side of the anode fills first after a fast start). It tried three model upgrades (an electrolyte state, an SOC-dependent Rsep, a two-layer anode), compared them on constant current, dropped them (`validation/pybamm_crosscheck.md`, `validation/tried/`) and recalibrated the model conservatively instead.
- Built the sensors-only version (`src/observer_step.m`, `FastChargeObserver.slx`) and the study on 40 perturbed cells (`robustness_mc.m`).
- Had its own work checked by a second AI reviewer with no knowledge of the first one's opinion. That review found an unfair speed baseline (0.5C), a wrong statement about PyBaMM's temperature dependence and an overstated independence of the DFN check. All three were corrected.
- A later review by another fresh AI agent found that the 1 s sensors-only charger **oscillated in the cold** because it kept the continuous-time gain, that the constant-current baseline of the 40-cell study was searched too coarsely (a finer search made the saving smaller), and that rounds 1–5 had been re-scored with the wrong model constant. All three were checked and fixed (`src/sampled_gains.m`, `loop_stability.m`, `robustness_mc.m`, `ai/rescore_all.m`).
- A further review showed that the comparisons were too kind: a two-step constant current, a slowed-down fixed table and the governor cut into steps come much closer than the single constant current we compared against. These baselines are now in the repository and in the README (`fair_baselines.m`, `validation/two_step_baseline.py`).
- **The main result came last.** The sensors-only charger was held back by its fixed safety margin. The AI traced where the time went, proposed a margin that follows the current, tested it on thousands of new cells in a vectorised simulator (`src/fleet_sim.m`) and logged what failed (`ai/MARGIN-LOG.md`, `margin_study.m`). The same test showed that the first version's "no cell plates" did not hold on 1000 new cells (4 plate). It then closed the loop around a DFN plant with a Python copy of the charger, checked against MATLAB (`validation/check_port.py`, `validation/closed_loop_dfn.py`).
- **Checking its own headline.** After a review said the opponents had never been tuned in the DFN, the AI gave every charger the same tuning rule inside the DFN (`validation/dfn_fair.py`). Feedback on the estimate stayed the quickest, but the current-following margin did no better there than a fixed one. The README says so.
- **A panel of AI reviewers (27 Dec)** found that six of the worn-cell scripts used Octave-only commands (`printf`, `fflush`) and would have stopped with an error in MATLAB, and that the fix for worn cells could not be run in Simulink. Both were fixed. The Simulink change and two of the six scripts were then run in MATLAB R2026b (`results/simulink_worn.md`, `results/ageing_oracle.md`, `results/robust_extra.md`).

## 2. Design agent in the loop with MATLAB (the main gen-AI demo)
`ai/REQUIREMENTS.md` gives the agent only the goal and the hard limits. The loop is:

```
          +--------------------------------------------------------+
          |  Claude Code reads requirements + last leaderboard     |
          |  -> writes ai/candidates/roundN.json                   |
          |     (protocols + a physical rationale for each one)    |
          +--------------------------+-----------------------------+
                                     v
          +--------------------------------------------------------+
          |  evaluate_candidates.m (the agent's scoring tool)       |
          |  simulates every candidate at 25 degC and 35 degC      |
          |  checks V, core T and lithium-plating margin           |
          |  -> roundN_results.md (ranked leaderboard)             |
          +--------------------------+-----------------------------+
                                     v
                      the agent explains what it learned
                      (ai/AGENT-LOG.md), then the next round
```

The agent never sees an optimal answer. It reasons from the simulated metrics, for example "the minimum moved to SOC 0.35, the end of the 1.6C stage" or "stage 5's minimum sits at its start, so its own current hardly matters". When the model was made conservative after the DFN check, the agent re-designed the protocol (rounds 6–11) instead of starting over. After the loop, `fmincon` refines the AI's best design (`src/optimize_mscc.m`). That lets us measure how close the AI got to a numerical optimiser.

**Where it ran.** The project used free MATLAB Online (basic). Rounds 1–11 were scored with the same `.m` files in GNU Octave on the laptop, where the agent can run them itself, and were re-scored in MATLAB R2026b (`ai/rescore_all.m`, `ai/rescored/comparison.md`). Round 12, a demo round, and the `bayesopt` baselines ran in MATLAB R2026b; the cold-task agent scored its rounds in Octave. The MATLAB MCP Server was not used.

**A clean-room repeat on a new question.** `ai/cold/` records a second design agent that started in an empty folder and designed a 10 °C protocol (91.4 min after 24 candidates). `compare_bayesopt.m` gives MATLAB's Bayesian optimiser the same task and budget (116.7 min at best), and four times the budget (97.7 min at best). The prompt, the agent's own notes and the limits of the comparison are in that folder. A later review showed that cutting the governor's current into six steps gets within 3 minutes of the agent in one try (`fair_baselines.m`), so the agent's advantage over a good engineering shortcut is small. A second review showed that a plain stage-by-stage search reading the same per-stage margins needs no language model to get within 2 to 3 minutes of the agent on both tasks (`stage_search.m`); most of the gap to `bayesopt` is that information.

## 3. Documentation and video
The AI drafted this README, the video script and the captions. The narration uses a synthetic voice (Chatterbox default voice).

## What was kept out of the AI's hands during the loop
- The goal comes from the MathWorks project hub, not from the model.
- The limits in the agent's brief (4.2 V, the cell's rated charge voltage; 45 °C core temperature and +10 mV anode potential, chosen safety margins) were fixed before the design loop started and did not change during it.
- A number counts only if a script in this repository reproduces it. The agent's own estimates are not reported as results.
