# Shape of the safety back-off (margin_study.m)

Computed with MATLAB 2026b.

Tuned on cells 1-480 at 25 and 10 degC (quickest setting whose worst cell stays >= 2 mV), then tested on cells 1481-2480.

## Tuning

| Back-off | 25 degC median [min] / worst [mV] | 10 degC median [min] / worst [mV] |
|---|---|---|
| 38 mV | 86.9 / -4.7 | 151.8 / -3.2 |
| 40 mV | 90.1 / -2.6 | 157.5 / -1.1 |
| 42 mV | 93.5 / -0.5 | 163.5 / 1.1 |
| 44 mV | 97.2 / 1.6 | 169.9 / 3.3 |
| 46 mV | 101.3 / 3.7 | 176.7 / 5.4 |
| 6 mV + 0.25 R I | 61.8 / -5.5 | 104.2 / -3.3 |
| 6 mV + 0.30 R I | 63.4 / -3.2 | 106.6 / 1.9 |
| 6 mV + 0.35 R I | 64.9 / -1.0 | 108.9 / 2.9 |
| 6 mV + 0.40 R I | 66.5 / 1.2 | 111.2 / 3.6 |
| 6 mV + 0.45 R I | 68.1 / 3.3 | 113.5 / 4.8 |
| 9 mV + 0.25 R I | 64.1 / -2.6 | 108.4 / -0.3 |
| 9 mV + 0.30 R I | 65.7 / 0.1 | 110.8 / 4.5 |
| 9 mV + 0.35 R I | 67.4 / 2.4 | 113.2 / 5.7 |
| 9 mV + 0.40 R I | 69.0 / 4.5 | 115.5 / 6.7 |
| 9 mV + 0.45 R I | 70.6 / 6.6 | 117.8 / 7.5 |
| 12 mV + 0.25 R I | 66.6 / 0.2 | 112.8 / 2.8 |
| 12 mV + 0.30 R I | 68.3 / 3.5 | 115.3 / 7.8 |
| 12 mV + 0.35 R I | 70.0 / 5.8 | 117.7 / 8.5 |
| 12 mV + 0.40 R I | 71.6 / 7.9 | 120.1 / 9.6 |
| 12 mV + 0.45 R I | 73.2 / 9.9 | 122.4 / 10.3 |
| 15 mV + 0.25 R I | 69.3 / 3.1 | 117.6 / 5.8 |
| 15 mV + 0.30 R I | 71.0 / 7.1 | 120.0 / 10.7 |
| 15 mV + 0.35 R I | 72.7 / 9.2 | 122.5 / 11.5 |
| 15 mV + 0.40 R I | 74.3 / 11.3 | 124.9 / 12.6 |
| 15 mV + 0.45 R I | 76.0 / 12.7 | 127.3 / 13.4 |

Chosen: constant **46 mV**; current-proportional **9 mV + 0.35 R I**.

## 1000 unseen cells

| Coolant | Charger | Median time [min] | Slowest [min] | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|---|
| 25 degC | constant current 0.39C | 110.5 | 110.5 | 0 | 1.9 |
| 25 degC | six-stage table x 0.63 | 83.4 | 83.4 | 2 | -3.4 |
| 25 degC | estimator, constant 30 mV (our first version) | 76.0 | 94.0 | 4 | -11.5 |
| 25 degC | estimator, constant 46 mV | 101.5 | 122.6 | 0 | 5.3 |
| 25 degC | **estimator, 9 mV + 0.35 R I** | 67.6 | 82.2 | 0 | 3.9 |
| 10 degC | constant current 0.22C | 195.2 | 195.2 | 0 | 3.3 |
| 10 degC | six-stage table x 0.70 | 130.2 | 130.2 | 0 | 1.8 |
| 10 degC | estimator, constant 30 mV (our first version) | 132.8 | 156.2 | 5 | -12.6 |
| 10 degC | estimator, constant 46 mV | 177.4 | 208.6 | 0 | 5.4 |
| 10 degC | **estimator, 9 mV + 0.35 R I** | 113.5 | 131.2 | 0 | 6.9 |
