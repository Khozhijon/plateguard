# Wear estimate carried from charge to charge, DFN, 25 degC (PyBaMM 26.11.0.0)

Charger with the capacity state; each charge starts from the g the same cell ended the previous one with and stops at the usual target divided by g. 20 DFN cells per row, the same as in `dfn_ageing.py`, new sensor noise each charge. "Delivered" is the share of 0.7 of a new cell's capacity. The DFN is isothermal. Made by `dfn_carry.py`.

| Wear | Charge | Median time [min] | Delivered | Median / worst anode potential [mV] | Cells that plate | Median final g |
|---|---|---|---|---|---|---|
| none | 1 | 71.3 | 98 % | 39.2 / 31.7 | 0 of 20 | 1.024 |
| none | 2 | 71.8 | 99 % | 39.4 / 31.5 | 0 of 20 | 1.015 |
| none | 3 | 71.7 | 98 % | 39.3 / 31.8 | 0 of 20 | 1.022 |
| 25 % anode material lost | 1 | 70.0 | 89 % | 17.6 / 8.1 | 0 of 20 | 1.128 |
| 25 % anode material lost | 2 | 68.9 | 86 % | 23.7 / 15.0 | 0 of 20 | 1.163 |
| 25 % anode material lost | 3 | 68.5 | 85 % | 25.8 / 16.3 | 0 of 20 | 1.179 |
| mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 % | 1 | 81.2 | 89 % | 40.4 / 28.2 | 0 of 20 | 1.129 |
| mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 % | 2 | 77.9 | 83 % | 45.8 / 32.5 | 0 of 20 | 1.201 |
| mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 % | 3 | 74.9 | 79 % | 48.8 / 32.1 | 0 of 20 | 1.260 |
