# fmincon without the AI's help

Run: `compare_optimizer` in MATLAB R2026b (MATLAB Online), 7 Dec 2026; numbers copied from that run.
Start: 0.4C in six evenly spaced stages (no AI seed, no AI breakpoints). One start, default settings apart from those in `src/optimize_mscc.m`.

| Method | Simulations | Best feasible worst-case time [min] |
|---|---|---|
| AI design loop (rounds 1-11) | 74 | 52.7 |
| fmincon from 0.4C, first 74 simulations | 74 | 106.6 |
| fmincon from 0.4C, to the end | 652 | 54.6 |

Not a general claim that a language model beats an optimiser: a better start, scaling or a global method would help `fmincon`.
