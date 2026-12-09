# One tuning rule for every charger, on the DFN, 25 degC (PyBaMM 26.11.0.0)

Each charger's setting is the fastest one that keeps the anode potential at or above +10 mV, and the voltage at or below 4.21 V, on 12 DFN training cells. Results are on 40 other cells. Made by `dfn_fair.py`.

| Charger | Chosen setting | lowest on training cells [mV] | test: median time [min] | median / worst anode potential [mV] | cells below the floor | cells that plate | highest voltage [V] |
|---|---|---|---|---|---|---|---|
| PlateGuard | back-off x -0.03 | 10.6 | 54.9 | 17.0 / 5.5 | 8 of 40 | 0 of 40 | 4.140 |
| constant current | 0.46C | 10.6 | 93.0 | 20.1 / 7.0 | 4 of 40 | 0 of 40 | 4.142 |
| two-step | 0.76C to 50 %, then 0.46C | 11.3 | 72.7 | 20.9 / 7.7 | 4 of 40 | 0 of 40 | 4.140 |
| six-stage table | table x 0.82 | 10.9 | 63.6 | 23.7 / 6.8 | 4 of 40 | 0 of 40 | 4.122 |
