# Best two-step constant current in the DFN model (25 degC, 10 -> 80 % SOC)

Search: first step 0.8-1.3C in steps of 0.05, switch at 35-65 % SOC in steps of 2.5, second step in steps of 0.005C. Fastest combination with at least +8.8 mV and at most 4.2 V:

| First step | Switch at SOC | Second step | Time [min] | Lowest anode potential, DFN [mV] | Max voltage [V] |
|---|---|---|---|---|---|
| 0.95C | 0.550 | 0.580C | 55.3 | 8.8 | 4.129 |

The governor's profile takes 48.7 min at +8.8 mV in the same model.
