# Clean-room design task: a fixed protocol for the cold

A question the earlier rounds never asked: what is the best six-stage protocol at **10 °C**?
It was given to a **new Claude Code agent** that started in an empty folder with only the
brief, the simulator (`src/`) and the scoring tool (`evaluate_candidates.m`), so it could
not see any earlier protocol or result.

## The prompt, as given

[`BRIEF.md`](BRIEF.md), plus these instructions (folder path shortened):

> Work only inside `<task folder>`. Do not read, list or search anything outside that folder:
> this is a clean-room design experiment and earlier solutions exist elsewhere on this machine,
> which you must not see. Do not use the web, a browser or subagents. The brief is in BRIEF.md
> there; follow it exactly, including the budget of 24 candidates. Do not edit src/ or
> evaluate_candidates.m. Do not call any optimiser or run searches or sweeps of your own: the
> only simulations allowed are the evaluate_candidates calls on your proposed rounds. Before
> each Octave run say in two or three sentences what you are trying and why; after it, say what
> you learned. These notes are the record of the design process, so keep them honest and
> concrete. Finish with a short report.

## What it did

- [`AGENT-LOG.md`](AGENT-LOG.md): its own notes, round by round, unedited.
- [`rounds/`](rounds): every candidate with the reason it was proposed, and every score.
- Result after 24 candidates: **91.4 min**, lowest anode potential 10.1 mV
  (`socBreak = [0.10 0.20 0.32 0.54 0.60 0.67]`, `cRate = [1.004 0.647 0.529 0.444 0.359 0.279]`).

The step that mattered: it noticed that a stage's reported minimum was often only the previous
stage's end value carried through the current ramp, so its own estimates of three stages had been
too low. It then raised those stages until their real limits showed.

## Fine print

- One agent run, so there is no spread to report for it.
- It read the scoring tool's output, which includes the lowest anode potential **per stage**.
  `bayesopt` (below) sees only the charge time and the two limits.
- Its start context held a one-line note that a fast-charging project exists on the machine, with
  no protocol values. It says it did not open anything outside the folder.
- Comments in the scoring files showed that earlier design rounds had happened, without values.
- The agent ran GNU Octave. The baselines below ran in MATLAB.

## Compared with other ways of doing it (10 °C)

| Method | Candidates tried | Charge time |
|---|---|---|
| Fastest constant current that keeps +10 mV (0.28C) | | 152.9 min |
| `bayesopt`, 3 seeds (`compare_bayesopt('cold')`) | 24 | 116.7 / 149.1 / 118.7 min |
| `bayesopt`, 3 seeds, four times the budget | 96 | 97.7 / 99.6 / 98.4 min |
| Plain stage-by-stage search with the same per-stage margins (`stage_search.m`) | 24 | 93.6 / 93.7 min |
| **Claude Code agent** | **24** | **91.4 min** |
| Closed-loop governor (not a fixed protocol, for reference) | | 83.5 min |

A shortcut that needs a governor but no design loop reaches 94.3 min in one try (`results/baseline_staircase.md`). It sits on the limit: 9.7 mV in Octave (passes), 9.4 mV in MATLAB R2026b (misses the 9.5 mV pass line by 0.1 mV).

So most of the agent's lead over `bayesopt` comes from seeing the margin of every stage; its lead over a plain search with the same information is about 2 minutes.

`bayesopt` was given the hint that stage currents only fall. In the DFN model the agent's
protocol keeps the anode potential at +24 mV or more (`validation/dfn_cold.md`). That DFN
parameter set does not slow diffusion in the cold, so this replay is not a cautious check.
