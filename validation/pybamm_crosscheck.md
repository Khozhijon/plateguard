# PyBaMM cross-check (PyBaMM 26.11.0.0, Chen2020 parameters, 25 degC, isothermal)

RMS difference between the MATLAB SPM (lumped resistances off) and PyBaMM:

| C-rate | PyBaMM model | Voltage RMSE [mV] | Anode potential RMSE [mV] |
|---|---|---|---|
| 0.5C | SPMe | 33.4 | 20.1 |
| 0.5C | DFN | 32.4 | 19.4 |
| 1C | SPMe | 70.5 | 44.1 |
| 1C | DFN | 67.0 | 41.2 |
| 1.5C | SPMe | 114.8 | 75.5 |
| 1.5C | DFN | 105.2 | 66.5 |
| 2C | SPMe | 198.2 | 146.7 |
| 2C | DFN | 145.5 | 94.0 |
| 2.5C | SPMe | 147.2 | 113.2 |
| 2.5C | DFN | 183.8 | 120.3 |
| 3C | SPMe | 159.5 | 127.6 |
| 3C | DFN | 224.0 | 149.4 |

Least-squares fit to the DFN: **Rohm = 14.48 mOhm**, **Rsep = 9.44 mOhm**.

Remaining RMS difference to the DFN with these two values:

| C-rate | Voltage RMSE [mV] | Anode potential RMSE [mV] |
|---|---|---|
| 0.5C | 4.8 | 5.2 |
| 1C | 8.4 | 8.9 |
| 1.5C | 11.0 | 10.6 |
| 2C | 16.9 | 14.3 |
| 2.5C | 23.4 | 17.2 |
| 3C | 37.2 | 26.8 |

## Tried and NOT used: an extra electrolyte-polarisation state

It adds a state and three parameters. On constant current it helps at 2.5-3C but is worse at 0.5-1C, and no replay of it on the designed dynamic profiles is kept here. The final model keeps the static Rohm and a conservative Rsep instead.

Fit: Rohm = 0.44 mOhm, Rsep = 0.00 mOhm, Re = 9.86 mOhm, tau_e = 29 s, gV = 1.49.

| C-rate | Voltage RMSE [mV] | Anode potential RMSE [mV] | Anode potential max error [mV] |
|---|---|---|---|
| 0.5C | 6.1 | 6.2 | 10.4 |
| 1C | 10.6 | 10.4 | 17.7 |
| 1.5C | 11.9 | 11.7 | 21.1 |
| 2C | 12.9 | 12.5 | 22.3 |
| 2.5C | 9.2 | 8.8 | 24.5 |
| 3C | 11.7 | 11.5 | 27.1 |
