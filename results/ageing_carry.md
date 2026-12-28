# Wear estimate carried from charge to charge (ageing_carry.m)

Computed with 11.3.0. 300 test cells (1481 and up, 0 to 8 % capacity spread), 25 degC, charger with the capacity state; each charge starts from the g the previous one ended with. "Extra lost" is taken off every cell on top of the spread, so 25 % means up to 31 % in the worst cell. "Target" is the charge at which it stops (Q = the usual 0.7 of a new cell); "delivered" is the median share of Q actually put in.

| Target | Extra lost | Charge | Median time [min] | Delivered | Cells that plate | Worst anode potential [mV] | Median g at the end |
|---|---|---|---|---|---|---|---|
| 0.7 Q | 0 % | 1 | 68.5 | 100 % | 0 of 300 | 11.0 | 1.025 |
| 0.7 Q | 0 % | 2 | 69.2 | 100 % | 0 of 300 | 11.6 | 1.031 |
| 0.7 Q | 0 % | 3 | 69.3 | 100 % | 0 of 300 | 11.6 | 1.036 |
| 0.7 Q | 15 % | 1 | 78.8 | 100 % | 0 of 300 | 0.8 | 1.159 |
| 0.7 Q | 15 % | 2 | 83.3 | 100 % | 0 of 300 | 7.0 | 1.204 |
| 0.7 Q | 15 % | 3 | 84.0 | 100 % | 0 of 300 | 7.0 | 1.206 |
| 0.7 Q | 25 % | 1 | 87.2 | 100 % | 219 of 300 | -256.0 | 1.242 |
| 0.7 Q | 25 % | 2 | 97.3 | 100 % | 129 of 300 | -256.3 | 1.313 |
| 0.7 Q | 25 % | 3 | 98.9 | 100 % | 113 of 300 | -240.2 | 1.320 |
| 0.7 Q / g | 0 % | 1 | 67.1 | 100 % | 0 of 300 | 11.3 | 1.025 |
| 0.7 Q / g | 0 % | 2 | 67.3 | 99 % | 0 of 300 | 11.6 | 1.031 |
| 0.7 Q / g | 0 % | 3 | 66.9 | 99 % | 0 of 300 | 11.9 | 1.036 |
| 0.7 Q / g | 15 % | 1 | 64.5 | 89 % | 0 of 300 | 0.8 | 1.161 |
| 0.7 Q / g | 15 % | 2 | 62.9 | 85 % | 0 of 300 | 9.7 | 1.207 |
| 0.7 Q / g | 15 % | 3 | 62.8 | 85 % | 0 of 300 | 10.4 | 1.215 |
| 0.7 Q / g | 25 % | 1 | 63.6 | 84 % | 99 of 300 | -12.5 | 1.250 |
| 0.7 Q / g | 25 % | 2 | 58.9 | 76 % | 0 of 300 | 8.1 | 1.348 |
| 0.7 Q / g | 25 % | 3 | 58.8 | 75 % | 0 of 300 | 8.2 | 1.371 |
| two states, same charge as 0.7 Q / g | 0 % | 3 | 65.4 | 99 % | 0 of 300 | 5.0 | - |
| two states, same charge as 0.7 Q / g | 15 % | 3 | 53.7 | 85 % | 168 of 300 | -19.6 | - |
| two states, same charge as 0.7 Q / g | 25 % | 3 | 46.6 | 75 % | 280 of 300 | -31.5 | - |
