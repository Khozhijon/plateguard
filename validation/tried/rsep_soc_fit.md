# Rsep(SOC) fitted to the PyBaMM DFN

PyBaMM 26.11.0.0, Chen2020, 25 degC, CC charges at [0.5, 1, 1.5, 2, 2.5, 3] C from 10 % SOC.

Rohm (constant) = 14.48 mOhm

| SOC | 0.1 | 0.2 | 0.3 | 0.4 | 0.5 | 0.6 | 0.7 | 0.8 |
|---|---|---|---|---|---|---|---|---|
| Rsep [mOhm] | 5.06 | 10.87 | 9.33 | 9.82 | 10.44 | 11.51 | 6.41 | 8.44 |

| C-rate | SOC range | anode RMSE, constant Rsep 9 mOhm [mV] | anode RMSE, Rsep(SOC) [mV] | worst case: SPM above DFN by [mV] |
|---|---|---|---|---|
| 0.5C | 0.11-0.80 | 4.4 | 5.2 | 3.8 |
| 1C | 0.11-0.80 | 7.4 | 8.1 | 5.9 |
| 1.5C | 0.11-0.70 | 9.6 | 9.8 | 10.8 |
| 2C | 0.11-0.58 | 14.6 | 8.7 | 8.1 |
| 2.5C | 0.11-0.47 | 18.4 | 8.0 | 19.7 |
| 3C | 0.11-0.37 | 29.0 | 15.2 | 29.8 |
