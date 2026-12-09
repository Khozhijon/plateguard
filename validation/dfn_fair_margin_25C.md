# One tuning rule for every charger, on the DFN, 25 degC (PyBaMM 26.11.0.0)

Each charger's setting is the fastest one that keeps the anode potential at or above +25 mV, and the voltage at or below 4.21 V, on 12 DFN training cells. Results are on 40 other cells. Made by `dfn_fair.py`.

| Charger | Chosen setting | lowest on training cells [mV] | test: median time [min] | median / worst anode potential [mV] | cells below the floor | cells that plate | highest voltage [V] |
|---|---|---|---|---|---|---|---|
| PlateGuard | back-off x 0.81 | 25.1 | 68.8 | 32.7 / 21.7 | 5 of 40 | 0 of 40 | 4.107 |
| fixed back-off | 16.7 mV | 25.2 | 67.6 | 33.2 / 18.1 | 8 of 40 | 0 of 40 | 4.103 |
