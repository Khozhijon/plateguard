# Floor and warm-cell credit (sensitivity_check.m)

Computed with MATLAB (R2026b, MATLAB Online), 27 Dec 2026. 1000 test cells per row. Nothing is re-tuned: the back-off and the constant currents are those of margin_study.m.

| Coolant | Charger | Median time [min] | Cells that plate | Worst anode potential [mV] |
|---|---|---|---|---|
| 25 degC | PlateGuard, floor 5 mV | 63.6 | 4 | -1.8 |
| 25 degC | PlateGuard, floor 10 mV (headline) | 67.6 | 0 | 3.9 |
| 25 degC | PlateGuard, floor 20 mV | 76.8 | 0 | 15.2 |
| 25 degC | PlateGuard, floor 10 mV, no warm-cell credit | 70.3 | 0 | 5.0 |
| 25 degC | constant current 0.39C, no warm-cell credit | 110.5 | 0 | 1.0 |
| 10 degC | PlateGuard, floor 5 mV | 106.5 | 0 | 2.1 |
| 10 degC | PlateGuard, floor 10 mV (headline) | 113.5 | 0 | 6.9 |
| 10 degC | PlateGuard, floor 20 mV | 129.7 | 0 | 16.5 |
| 10 degC | PlateGuard, floor 10 mV, no warm-cell credit | 113.5 | 0 | 6.9 |
| 10 degC | constant current 0.22C, no warm-cell credit | 195.2 | 0 | 3.3 |
