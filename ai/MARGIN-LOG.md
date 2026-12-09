# How the safety back-off was found (7 December 2026)

Claude Code did this analysis in one session, after the project owner asked for
the weakest part of the project to be fixed: a review had pointed out that the
sensors-only charger needed a 30 mV back-off and so barely beat a slowed table
(and lost to it at 10 degC).

| Step | What was done | What came out |
|---|---|---|
| 1. Diagnosis | Read `observer_step.m` and the cell spread. Most things the charger does not know (interface resistance, diffusion, rate constants) move the true anode potential **in proportion to the current**. The back-off was constant. | Hypothesis: `back-off = b0 + f * R * I` is quicker at equal safety, because the current is small for most of the charge. |
| 2. Fast copy | Wrote a vectorised copy of the closed loop (40 cells in 1 s). | First version disagreed with the `.m` files (75.4 vs 75.8 min). Traced step by step to a wrong concentration in the copy's lithium shift. After the fix all four modes matched to every printed digit. |
| 3. First sweep | 40 original cells. | 61.7 to 64 min instead of 75.8 with no cell plating. |
| 4. Unseen cells | Same settings on new cells. | The attractive setting (6 mV + 0.25 R I) plated 1.5 % of 400 new cells. **The old 30 mV also plated some** (0.2 %): "no cell plates" had been true only for the 80 cells looked at. |
| 5. Estimator instead? | Filter tuning and periodic current rests / dips. | Almost no change in the spread of the true margin (6.6 to about 6 mV). Rests cost time. Dropped: the remaining error is in parameters that the terminal voltage does not show. |
| 6. Fair protocol | Both shapes tuned on cells 1-480 at 25 and 10 degC by one rule (quickest with worst cell >= 2 mV), then tested on cells never used. | `results/margin_study.md` (`margin_study.m`). |
| 7. Outside the tuning | 0 and 35 degC; interface resistance spread doubled. | `results/margin_stress.md`. |
| 8. A plant the charger does not know | The same charger in closed loop with PyBaMM's DFN. | No cell plates and the order stays (71.9 vs 80.4 and 83.4 min at 25 degC). Every charger keeps 20 mV or more in hand there, so the DFN does not show how close to the limit each one runs. `validation/dfn_closed_loop_*.md`. |
| 9. Back into MATLAB | `charger_law.m`, native Simulink blocks, `fleet_sim.m` (vectorised), tests that compare both with the scalar code. | `tests/run_tests.m`. |

What this is not: the form "safety distance that grows with current" is plain
engineering reasoning about model error, not a new theory, and it was only
tested in simulation.
