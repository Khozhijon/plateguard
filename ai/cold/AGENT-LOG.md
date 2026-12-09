# Design log: MSCC cold charging at 10 degC

Read before starting: BRIEF.md, evaluate_candidates.m, and src/make_protocol, schedule_current,
charger_law, sim_charge, charge_metrics (rules of a run only). No optimiser or sweep code opened or run.
Note: the scorer tolerates 9.5 mV / 45.25 degC. I design to the stated limits (10 mV / 45 degC).

## Round 1 (candidates 1-4)
Plan: map the cell. Flat 1C reference plus gentle / medium / hard falling staircases on the same SOC
bins, so per-stage minima show the current each SOC region tolerates.
Learned: temperature never binds (24.9 degC max even at 2.5C), plating is the only active limit,
about -100 to -175 mV per C. Only the 1.0C first bin passed (10.6 mV). Interpolated 10 mV currents per bin:
1.0 / 0.61 / 0.50 / 0.46 / 0.28 / 0.23 C.

## Round 2 (candidates 5-8)
Plan: run the interpolated staircase; test a short initial boost and different bin edges.
Learned: r2a feasible, 106.6 min, but 18-21 mV slack in later stages (slope at low C is shallower).
1.5C boost for 3 % SOC fails badly (-46 mV): no boost. Limit current vs stage-end SOC looks like:
steep fall to ~28 %, flat shelf ~0.5C to ~53 %, then declining to ~0.26C at 80 %.

## Round 3 (candidates 9-12)
Plan: re-interpolate on the same bins; put breakpoints at the corners of the limit curve so one long
stage covers the shelf and the freed stages resolve the tail.
Learned: r3a feasible 95.9 min, minima [10.6 10.7 11.5 11.8 10.2 10.7]. Correction to my own reading:
across all runs the stage minima come in pairs (stage k+1 = stage k + 0.1..0.7 mV). That is the previous
stage's end point carried through the 10 s ramp, not stage k+1's own limit. So stages 2, 4, 6 were mostly
never binding and my interpolation had underrated them. Corner breakpoints (r3b-d): 95.5-96.0 min, slightly infeasible.

## Round 4 (candidates 13-16)
Plan: hold stages 1, 3, 5 at their measured limits, raise only 2, 4, 6 in steps until each reading
drops below its predecessor (that reveals its true limit).
Learned: the raised stages gave true limits: stage 2 0.649C, stage 4 ~0.51C, stage 6 ~0.279C (slope
-212 mV/C); stage 5 reads 10.2 mV under two different histories. Stage 3 and 4 limits are nearly equal
(0.54 / 0.51), so one stage was wasted there, while the cliff 0.51C@55 % -> 0.31C@70 % had one step.

## Round 5 (candidates 17-20)
Plan: merge stages 3+4 into one shelf stage to ~54 %, spend the freed stage on the cliff (three
placements), plus the refined old-bin staircase as a fallback.
Learned: all four feasible. r5b 92.1 min (old bins 93.2). Cliff stages still have 2-4 mV slack
(about 0.447C at 60 %, 0.362C at 67 %). Stage 1 limit falls only gently with end SOC
(~1.03C at 17 %, 1.004C at 20 %), so a longer stage 1 may pay.

## Round 6 (candidates 21-24, last of budget)
Plan: one low-risk candidate taking the cliff slack; three that also stretch stage 1 to 22 / 24 / 26 %.
Learned: r6a feasible, 91.4 min, min margin 10.1 mV, peak 14.6 degC. Stretching stage 1 failed
(7.9 / 4.1 / 0.6 mV at 22 / 24 / 26 %): its limit falls fast beyond 20 %, my guess of a gentle fall was
wrong. Linear estimate from r6b: 0.96C to 22 % might save ~0.35 min. NOT tested (budget used).

## Result
Best feasible: r6a_cliffpush, 91.4 min (24 of 24 candidates).
socBreak [0.10 0.20 0.32 0.54 0.60 0.67], cRate [1.004 0.647 0.529 0.444 0.359 0.279].
Feasible history: 106.6 (r2a) -> 95.9 (r3a) -> 92.1 (r5b) -> 91.4 (r6a).
