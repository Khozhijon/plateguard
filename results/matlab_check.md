# Fixed AI protocols scored in MATLAB R2026b (MATLAB Online, 7 Dec 2026)

Transcribed from the command window; `sim_charge(make_protocol('mscc', socBreak, cRate), cell_params(T))`.

| Design | Coolant [degC] | Time [min] | Lowest anode potential [mV] | Meets all limits |
|---|---|---|---|---|
| Cold-task agent (`ai/cold/`) | 10 | 91.36 | 10.08 | yes |
| Rounds 1-11 agent (`ai/best_ai_protocol.json`) | 25 | 52.66 | 9.63 | yes |
| Rounds 1-11 agent (`ai/best_ai_protocol.json`) | 35 | 52.66 | 30.24 | yes |

The pass line is 9.5 mV (10 mV target, 0.5 mV tolerance for solver noise).
