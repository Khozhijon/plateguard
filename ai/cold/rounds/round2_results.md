# Results for round2

Limits: V <= 4.2 V, core T <= 45 degC, anode potential >= +10 mV. Charge 10 -> 80 % SOC.

| rank | id | feasible | worst time [min] | 10 degC: time / Tmax (at SOC) / min margin mV (at SOC) |
|---|---|---|---|---|
| 1 | r2a_interp | yes | 106.6 | 106.6 / 14.6 (0.20) / 10.6 (0.20) |
| 2 | r2d_midpush | no | 83.8 | 83.8 / 14.7 (0.29) / -2.0 (0.68) |
| 3 | r2c_edges | no | 103.8 | 103.8 / 14.3 (0.27) / 7.2 (0.18) |
| 4 | r2b_boost15 | no | 106.7 | 106.7 / 14.7 (0.20) / -45.9 (0.13) |

## Lowest anode potential in each stage [mV] (added after round 2)

- r2a_interp: 10 degC [10.6 10.7 17.7 18.7 20.6 21.0 ]
- r2d_midpush: 10 degC [10.6 0.3 0.9 3.1 -2.0 -1.5 ]
- r2c_edges: 10 degC [7.2 7.3 17.4 17.6 15.2 15.3 ]
- r2b_boost15: 10 degC [-45.9 -45.7 17.3 17.4 20.6 20.6 ]
