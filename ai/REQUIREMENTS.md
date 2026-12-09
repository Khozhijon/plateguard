# Design brief given to the AI agent

> You are a battery charging engineer. Propose open-loop multi-stage constant-current (MSCC)
> charging protocols for an LG M50 21700 cell (5 Ah, NMC811 / graphite-SiOx) in a cooled pack.
>
> - Charge from 10 % to 80 % SOC as fast as possible.
> - Hard limits, at **both** 25 °C and 35 °C coolant temperature:
>   terminal voltage ≤ 4.2 V (the charger tapers in CV automatically),
>   core temperature ≤ 45 °C, anode potential vs Li/Li+ ≥ +10 mV (no lithium plating).
> - At most 6 stages. Stage currents between 0.2C and 3C. Stage start SOCs strictly increasing,
>   the first one 0.10.
> - Write each round to `ai/candidates/roundN.json` as
>   `[{"id", "rationale", "socBreak", "cRate"}]`, run
>   `evaluate_candidates('ai/candidates/roundN.json')`, read `roundN_results.md`,
>   explain what you learned in `ai/AGENT-LOG.md`, and propose the next round.
>   Stop when one more round no longer improves the worst-case time by more than 0.3 min.

The tool is the physics model (`src/sim_charge.m`, the same equations as in `simulink/FastChargeSPM.slx`).
The agent never sees a "right answer". It only sees simulated metrics.
