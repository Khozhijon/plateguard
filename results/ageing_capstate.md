# Charger with a third filter state: anode capacity (ageing_capstate.m)

Computed with 11.3.0. Estimator charger with the PlateGuard back-off (9 mV + 0.35 R I); "capacity state" = the filter also estimates a gain on the anode surface area. Same cells as ageing_check.md (500 per row, 25 degC), charge target = model capacity.

## Worn cells (every cell loses the same share of anode capacity)

| Anode capacity lost | Filter | Median time [min] | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|
| 0 % | two states (headline) | 66.2 | 0 of 500 | 13.0 |
| 0 % | two states + capacity state | 66.5 | 0 of 500 | 12.9 |
| 8 % | two states (headline) | 68.5 | 1 of 500 | -0.6 |
| 8 % | two states + capacity state | 70.9 | 0 of 500 | 9.0 |
| 10 % | two states (headline) | 69.0 | 13 of 500 | -6.0 |
| 10 % | two states + capacity state | 72.3 | 0 of 500 | 7.9 |
| 12 % | two states (headline) | 69.5 | 57 of 500 | -11.9 |
| 12 % | two states + capacity state | 73.8 | 0 of 500 | 6.4 |
| 15 % | two states (headline) | 70.2 | 177 of 500 | -18.9 |
| 15 % | two states + capacity state | 76.2 | 0 of 500 | 3.7 |
| 20 % | two states (headline) | 71.6 | 327 of 500 | -24.4 |
| 20 % | two states + capacity state | 80.3 | 3 of 500 | -2.1 |

## The standard 1000 test cells (0 to 8 % lost capacity, as in the headline table)

| Coolant | Filter | Median time [min] | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|
| 25 degC | two states (headline) | 67.6 | 0 of 1000 | 3.9 |
| 25 degC | two states + capacity state | 68.6 | 0 of 1000 | 10.8 |
| 10 degC | two states (headline) | 113.5 | 0 of 1000 | 6.9 |
| 10 degC | two states + capacity state | 117.0 | 0 of 1000 | 8.3 |
