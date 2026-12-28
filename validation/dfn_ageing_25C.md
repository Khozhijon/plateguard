# Worn cells in the DFN, 25 degC (PyBaMM 26.11.0.0)

20 DFN cells per row with the parameter spread of `closed_loop_dfn.py`, worn as named, noisy sensors, one current update per second, 70 % of the new cell's capacity delivered. The DFN is isothermal. Made by `dfn_ageing.py`.

| Wear | Charger | Median time [min] | Median / worst anode potential [mV] | Cells that plate | Highest voltage [V] | Median final g |
|---|---|---|---|---|---|---|
| none | two states | 71.3 | 38.1 / 29.7 | 0 of 20 | 4.097 | - |
| none | with capacity state | 73.7 | 39.0 / 31.1 | 0 of 20 | 4.097 | 1.022 |
| 15 % anode material lost | two states | 74.0 | 21.6 / 11.6 | 0 of 20 | 4.112 | - |
| 15 % anode material lost | with capacity state | 79.3 | 26.2 / 17.7 | 0 of 20 | 4.107 | 1.064 |
| 25 % anode material lost | two states | 75.8 | -6.8 / -21.9 | 16 of 20 | 4.149 | - |
| 25 % anode material lost | with capacity state | 85.0 | 4.7 / -8.1 | 7 of 20 | 4.119 | 1.120 |
| 15 % anode lost, 30 % more resistance | two states | 78.0 | 21.0 / 12.6 | 0 of 20 | 4.121 | - |
| 15 % anode lost, 30 % more resistance | with capacity state | 83.9 | 25.7 / 17.7 | 0 of 20 | 4.112 | 1.074 |
| mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 % | two states | 88.1 | 33.4 / 21.0 | 0 of 20 | 4.147 | - |
| mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 % | with capacity state | 99.4 | 38.2 / 28.2 | 0 of 20 | 4.142 | 1.138 |
