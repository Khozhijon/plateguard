# Cells more worn than assumed (ageing_check.m)

Computed with GNU Octave 11.3.0, 25 degC, 500 cells (1481-1980) per row (the in-spread rows use 1000); every cell loses the same share of anode capacity.

Reading this: "plate" counts simulated cells whose anode potential dropped below 0 mV (a model output). PlateGuard's back-off grows with current; lost anode capacity is a state error that does not grow with current, so that back-off cannot see it. The rows with abs(ds) add a back-off in proportion to how far the estimator has had to move its lithium offset ds.

## Charge target: 70 % of a new cell's capacity (a worn cell then reaches a higher state of charge)

| Anode capacity lost | Back-off rule | Median time [min] | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|
| 8 % | constant 46 mV | 103.2 | 0 of 500 | 7.9 |
| 8 % | PlateGuard (9 mV + 0.35 R I) | 68.5 | 1 of 500 | -0.6 |
| 8 % | PlateGuard + 1 abs(ds) | 82.5 | 0 of 500 | 4.2 |
| 8 % | PlateGuard + 2 abs(ds) | 95.3 | 0 of 500 | 6.8 |
| 10 % | constant 46 mV | 104.4 | 0 of 500 | 7.4 |
| 10 % | PlateGuard (9 mV + 0.35 R I) | 69.0 | 13 of 500 | -6.0 |
| 10 % | PlateGuard + 1 abs(ds) | 85.8 | 2 of 500 | -1.9 |
| 10 % | PlateGuard + 2 abs(ds) | 102.5 | 0 of 500 | 1.8 |
| 12 % | constant 46 mV | 105.4 | 0 of 500 | 4.1 |
| 12 % | PlateGuard (9 mV + 0.35 R I) | 69.5 | 57 of 500 | -11.9 |
| 12 % | PlateGuard + 1 abs(ds) | 89.2 | 2 of 500 | -8.7 |
| 12 % | PlateGuard + 2 abs(ds) | 110.4 | 2 of 500 | -4.4 |
| 15 % | constant 46 mV | 106.7 | 1 of 500 | -1.0 |
| 15 % | PlateGuard (9 mV + 0.35 R I) | 70.2 | 177 of 500 | -18.9 |
| 15 % | PlateGuard + 1 abs(ds) | 94.2 | 16 of 500 | -16.7 |
| 15 % | PlateGuard + 2 abs(ds) | 123.8 | 3 of 500 | -12.3 |
| 20 % | constant 46 mV | 108.4 | 2 of 500 | -1.6 |
| 20 % | PlateGuard (9 mV + 0.35 R I) | 71.6 | 327 of 500 | -24.4 |
| 20 % | PlateGuard + 1 abs(ds) | 103.2 | 31 of 500 | -21.7 |
| 20 % | PlateGuard + 2 abs(ds) | 151.0 | 11 of 500 | -20.4 |

## Charge target: 70 % of the worn cell's own capacity (about; same state of charge as a new cell)

| Anode capacity lost | Back-off rule | Median time [min] | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|
| 10 % | constant 46 mV | 82.0 | 0 of 500 | 7.4 |
| 10 % | PlateGuard (9 mV + 0.35 R I) | 57.2 | 13 of 500 | -6.0 |
| 10 % | PlateGuard + 1 abs(ds) | 68.7 | 2 of 500 | -1.9 |
| 10 % | PlateGuard + 2 abs(ds) | 80.4 | 0 of 500 | 1.8 |
| 15 % | constant 46 mV | 73.5 | 1 of 500 | -1.0 |
| 15 % | PlateGuard (9 mV + 0.35 R I) | 52.8 | 177 of 500 | -18.9 |
| 15 % | PlateGuard + 1 abs(ds) | 66.0 | 16 of 500 | -16.7 |
| 15 % | PlateGuard + 2 abs(ds) | 85.0 | 3 of 500 | -12.3 |

## Cost inside the design spread (the 1000 test cells, 0 to 8 % lost)

| Anode capacity lost | Back-off rule | Median time [min] | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|
| 0-8 % | PlateGuard (9 mV + 0.35 R I) | 67.6 | 0 of 1000 | 3.9 |
| 0-8 % | PlateGuard + 1 abs(ds) | 77.5 | 0 of 1000 | 8.5 |
| 0-8 % | PlateGuard + 2 abs(ds) | 86.5 | 0 of 1000 | 11.8 |

