# Same charge without the wear estimate, DFN, 25 degC

Two-state charger stopped, cell by cell, at the charge the capacity-state charger delivered on charge 3 of `dfn_carry.py`. Same cells and sensor noise. Made by `dfn_control.py`.

| Wear | Charger | Median time [min] | Delivered | Median / worst anode potential [mV] | Cells that plate |
|---|---|---|---|---|---|
| 25 % anode material lost | two states, same charge | 59.5 | 85 % | 4.9 / -7.4 | 5 of 20 |
| 25 % anode material lost | capacity state, remembered | 68.5 | 85 % | 25.8 / 16.3 | 0 of 20 |
| mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 % | two states, same charge | 65.1 | 79 % | 41.2 / 27.3 | 0 of 20 |
| mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 % | capacity state, remembered | 74.9 | 79 % | 48.8 / 32.1 | 0 of 20 |
