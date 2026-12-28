# Worn cells in Simulink, with and without the capacity state

MATLAB R2026b, `FastChargeObserver.slx`, 27 Dec 2026. One nominal cell with part of its anode area removed, 25 degC, start charge as the charger assumes, sensor noise on, back-off 9 mV + 0.35 R I.

```matlab
m = struct('Dn',1,'Dp',1,'kn',1,'kp',1,'Rohm',1,'Rsep',1,'cap',0.85);   % 0.80 for the second pair
r = sim_observer_simulink(m, 0, 25, 9, true, 0.35, false)   % two states (headline)
r = sim_observer_simulink(m, 0, 25, 9, true, 0.35, true)    % with the capacity state
```

| Anode capacity lost | Estimator | Time [min] | Lowest true anode potential [mV] |
|---|---|---|---|
| 15 % | two states | 69.6 | +1.2 |
| 15 % | with the capacity state | 75.4 | +19.0 |
| 20 % | two states | 71.3 | -4.2 (plates) |
| 20 % | with the capacity state | 79.6 | +13.8 |

Both charge to the same coulomb count (70 % of a new cell's capacity). One cell per row: the 500-cell figures are in `ageing_check.md` and `ageing_capstate.md`.
