# Results for round12

Limits: V <= 4.2 V, core T <= 45 degC, anode potential >= +10 mV. Charge 10 -> 80 % SOC.

| rank | id | feasible | worst time [min] | 25 degC: time / Tmax (at SOC) / min margin mV (at SOC) | 35 degC: time / Tmax (at SOC) / min margin mV (at SOC) |
|---|---|---|---|---|---|
| 1 | r12-tail | yes | 52.4 | 52.4 / 31.5 (0.30) / 9.6 (0.50) | 52.4 / 40.4 (0.30) / 29.1 (0.80) |
| 2 | r12-both | no | 52.2 | 52.2 / 31.6 (0.30) / 9.0 (0.70) | 52.2 / 40.5 (0.30) / 29.1 (0.80) |
| 3 | r12-stage2 | no | 52.6 | 52.6 / 31.6 (0.30) / 9.0 (0.30) | 52.6 / 40.5 (0.30) / 30.2 (0.80) |

## Lowest anode potential in each stage [mV] (added after round 2)

- r12-tail: 25 degC [10.1 10.1 9.6 9.6 10.2 9.7 ] 35 degC [45.1 40.3 34.0 34.0 30.4 29.1 ]
- r12-both: 25 degC [10.1 9.0 9.0 9.7 9.0 9.0 ] 35 degC [45.1 38.6 34.0 34.0 29.3 29.1 ]
- r12-stage2: 25 degC [10.1 9.0 9.0 9.7 10.2 10.2 ] 35 degC [45.1 38.6 34.0 34.0 30.4 30.2 ]
