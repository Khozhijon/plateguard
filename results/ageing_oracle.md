# Capacity oracle (ageing_oracle.m)

200 test cells (1481 to 1680), 25 degC, estimator charger with the PlateGuard back-off, noisy sensors, charge target scaled to the true capacity in both cases.
Run in Octave on 23 Dec 2026 and again in MATLAB R2026b on 27 Dec 2026 with the same numbers; the lines below are copied from the log (the script only prints).

| Anode capacity lost | Model of the charger | Median minutes | Cells that plate (of 200) | Worst margin (mV) |
|---|---|---|---|---|
| 10 % | keeps new-cell capacity | 57.2 | 7 | -6.0 |
| 10 % | given the true capacity (oracle) | 62.5 | 0 | +12.6 |
| 15 % | keeps new-cell capacity | 52.7 | 72 | -18.5 |
| 15 % | given the true capacity (oracle) | 60.7 | 0 | +12.3 |

The times are not comparable with `ageing_check.md` (different cells and charge target). The oracle is not available to a real charger; it shows how much a capacity estimate could buy.
