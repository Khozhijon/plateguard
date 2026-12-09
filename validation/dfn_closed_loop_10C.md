# Closed loop against the DFN, 10 degC (PyBaMM 26.11.0.0)

The unperturbed DFN and 20 DFN cells that differ from the charger's model, noisy sensors, one current update per second. Made by `closed_loop_dfn.py`.

| Charger | Unperturbed cell: time [min] / lowest anode potential [mV] | 20 other cells: median time [min] | median / worst anode potential [mV] | cells that plate |
|---|---|---|---|---|
| estimator, 9 mV + 35 % R | 113.3 / 37.4 | 114.4 | 34.6 / 23.5 | 0 of 20 |
| estimator, 30 mV | 130.0 / 47.7 | 131.4 | 45.0 / 35.2 | 0 of 20 |
| six-stage table, slowed | 130.2 / 41.3 | 130.2 | 37.6 / 22.8 | 0 of 20 |
