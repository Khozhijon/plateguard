# Closed loop against the DFN, 25 degC (PyBaMM 26.11.0.0)

The unperturbed DFN and 40 DFN cells that differ from the charger's model, noisy sensors, one current update per second. Made by `closed_loop_dfn.py`.

| Charger | Unperturbed cell: time [min] / lowest anode potential [mV] | 40 other cells: median time [min] | median / worst anode potential [mV] | cells that plate |
|---|---|---|---|---|
| estimator, 9 mV + 35 % R | 71.1 / 38.9 | 71.9 | 35.6 / 24.6 | 0 of 40 |
| estimator, 30 mV | 79.3 / 49.0 | 80.4 | 45.6 / 31.7 | 0 of 40 |
| six-stage table, slowed | 83.4 / 45.5 | 83.4 | 41.5 / 25.2 | 0 of 40 |
