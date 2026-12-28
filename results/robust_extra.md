# Systematic sensor errors and harder worn cells (robust_extra.m)

Computed with MATLAB R2026b (MATLAB Online), 27 Dec 2026, 300 test cells (1481 and up). A charger whose current reads high or low also counts charge wrongly, so "Delivered" moves away from 100 %. "plate" = anode potential below 0 mV.

## Sensor errors, 25 degC, new cells

| Case | Charger | Median time [min] | Delivered | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|---|
| none | two states | 67.3 | 100 % | 0 of 300 | 5.5 |
| none | capacity state | 68.5 | 100 % | 0 of 300 | 11.0 |
| none | capacity state, 2nd charge | 67.3 | 99 % | 0 of 300 | 11.6 |
| current reads 2 % high | two states | 65.8 | 98 % | 0 of 300 | 7.5 |
| current reads 2 % high | capacity state | 66.6 | 98 % | 0 of 300 | 12.3 |
| current reads 2 % high | capacity state, 2nd charge | 65.7 | 97 % | 0 of 300 | 12.6 |
| current reads 2 % low | two states | 69.3 | 102 % | 0 of 300 | 3.5 |
| current reads 2 % low | capacity state | 70.5 | 102 % | 0 of 300 | 9.9 |
| current reads 2 % low | capacity state, 2nd charge | 69.4 | 101 % | 0 of 300 | 10.4 |
| voltage reads 5 mV high | two states | 68.2 | 100 % | 0 of 300 | 6.8 |
| voltage reads 5 mV high | capacity state | 69.1 | 100 % | 0 of 300 | 11.1 |
| voltage reads 5 mV high | capacity state, 2nd charge | 68.4 | 100 % | 0 of 300 | 11.5 |
| voltage reads 5 mV low | two states | 66.5 | 100 % | 0 of 300 | 3.9 |
| voltage reads 5 mV low | capacity state | 67.7 | 100 % | 0 of 300 | 10.7 |
| voltage reads 5 mV low | capacity state, 2nd charge | 66.1 | 98 % | 0 of 300 | 11.8 |
| temperature reads 2 K high | two states | 65.0 | 100 % | 0 of 300 | 2.0 |
| temperature reads 2 K high | capacity state | 65.8 | 100 % | 0 of 300 | 6.2 |
| temperature reads 2 K high | capacity state, 2nd charge | 64.7 | 99 % | 0 of 300 | 6.5 |
| temperature reads 2 K low | two states | 71.6 | 100 % | 0 of 300 | 10.6 |
| temperature reads 2 K low | capacity state | 72.9 | 100 % | 0 of 300 | 15.9 |
| temperature reads 2 K low | capacity state, 2nd charge | 71.5 | 99 % | 0 of 300 | 16.3 |
| all of: current -2 %, voltage -5 mV, temperature +2 K | two states | 66.3 | 102 % | 0 of 300 | 0.6 |
| all of: current -2 %, voltage -5 mV, temperature +2 K | capacity state | 67.5 | 102 % | 0 of 300 | 5.0 |
| all of: current -2 %, voltage -5 mV, temperature +2 K | capacity state, 2nd charge | 65.7 | 100 % | 0 of 300 | 5.7 |
| all of: current -2 %, voltage +5 mV, temperature +2 K | two states | 69.4 | 102 % | 0 of 300 | 4.2 |
| all of: current -2 %, voltage +5 mV, temperature +2 K | capacity state | 70.5 | 102 % | 0 of 300 | 4.9 |
| all of: current -2 %, voltage +5 mV, temperature +2 K | capacity state, 2nd charge | 69.8 | 101 % | 0 of 300 | 5.3 |

## Worn cells (anode surface area lost, on top of the usual 0 to 8 % spread)

| Case | Charger | Median time [min] | Delivered | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|---|
| 0 % lost, 10 degC | two states | 113.2 | 100 % | 0 of 300 | 7.8 |
| 0 % lost, 10 degC | capacity state | 116.6 | 100 % | 0 of 300 | 8.5 |
| 0 % lost, 10 degC | capacity state, 2nd charge | 115.1 | 98 % | 0 of 300 | 9.3 |
| 15 % lost, 10 degC | two states | 118.9 | 100 % | 162 of 300 | -22.3 |
| 15 % lost, 10 degC | capacity state | 132.8 | 100 % | 14 of 300 | -3.8 |
| 15 % lost, 10 degC | capacity state, 2nd charge | 110.7 | 87 % | 0 of 300 | 5.9 |
| 25 % lost, 10 degC | two states | 122.4 | 100 % | 300 of 300 | -276.6 |
| 25 % lost, 10 degC | capacity state | 147.2 | 100 % | 266 of 300 | -273.3 |
| 25 % lost, 10 degC | capacity state, 2nd charge | 104.9 | 78 % | 0 of 300 | 4.3 |
| 25 % lost, 25 degC | two states | 74.6 | 100 % | 294 of 300 | -264.3 |
| 25 % lost, 25 degC | capacity state | 87.2 | 100 % | 219 of 300 | -256.0 |
| 25 % lost, 25 degC | capacity state, 2nd charge | 58.9 | 76 % | 0 of 300 | 8.1 |
