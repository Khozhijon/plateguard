# Two-layer anode: calibration against the PyBaMM DFN

PyBaMM 26.11.0.0, Chen2020, 25 degC, CC charges at [0.5, 1, 1.5, 2, 2.5, 3] C from 10 % SOC.

| Rint [mOhm] | fitted Rohm [mOhm] | fitted Rsep [mOhm] | anode-potential RMSE, all rates [mV] |
|---|---|---|---|
| 0 (plain SPM) | 14.48 | 9.44 | 15.5 |
| 2 | 14.02 | 8.98 | 15.5 |
| 4 | 13.64 | 8.60 | 15.4 |
| 6 **(chosen)** | 13.31 | 8.26 | 15.4 |
| 8 | 13.02 | 7.97 | 15.5 |
| 12 | 12.54 | 7.49 | 16.0 |

Per C-rate with Rint = 6 mOhm:

| C-rate | anode RMSE [mV] | worst case: model above DFN by [mV] | voltage RMSE [mV] |
|---|---|---|---|
| 0.5C | 5.5 | 0.8 | 5.0 |
| 1C | 8.8 | 2.8 | 8.2 |
| 1.5C | 9.8 | 6.1 | 9.8 |
| 2C | 12.5 | 14.1 | 15.1 |
| 2.5C | 17.6 | 31.8 | 23.8 |
| 3C | 27.3 | 38.5 | 37.4 |
