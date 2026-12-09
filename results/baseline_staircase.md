# The governor's current cut into six steps

Computed with GNU Octave.

One governor run at the coldest temperature of the task; each step gets the lowest current the governor used inside it. No search.

| Task | Step edges | Currents [C] | Time [min] | Lowest anode potential [mV] | Meets all limits |
|---|---|---|---|---|---|
| warm task (25 and 35 degC) | equal steps | 1.517 1.059 0.921 0.892 0.584 0.470 | 54.5 | 9.4 | no |
| warm task (25 and 35 degC) | the AI agent's edges | 1.532 1.177 0.908 0.832 0.543 0.470 | 53.3 | 10.2 | yes |
| cold task (10 degC) | equal steps | 0.960 0.625 0.533 0.517 0.327 0.268 | 94.3 | 9.7 | yes |
| cold task (10 degC) | the AI agent's edges | 0.990 0.654 0.522 0.502 0.354 0.268 | 92.1 | 9.4 | no |
