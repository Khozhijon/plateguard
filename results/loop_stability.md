# Largest stable plating-loop gain of a 1 s charger

The continuous-time governor uses kP = 50 A/(V s); the 1 s charger uses 10 (`src/sampled_gains.m`).

| Coolant | Largest stable kP (poles) | Gain margin of the loop (Control System Toolbox) |
|---|---|---|
| 25 degC | 38.6 | 38.6 |
| 10 degC | 21.1 | 21.1 |
| 0 degC | 13.4 | 13.4 |

The toolbox column was copied from a MATLAB R2026b run of `loop_stability`.
