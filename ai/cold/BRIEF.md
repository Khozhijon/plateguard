# Design brief (cold charging)

You are a battery charging engineer. Propose open-loop multi-stage constant-current (MSCC)
charging protocols for an LG M50 21700 cell (5 Ah, NMC811 / graphite-SiOx) in a cooled pack.

- Charge from 10 % to 80 % SOC as fast as possible, with the coolant at **10 °C**.
- Hard limits: terminal voltage <= 4.2 V (the charger tapers in CV automatically),
  core temperature <= 45 °C, anode potential vs Li/Li+ >= +10 mV (no lithium plating).
- At most 6 stages. Stage currents between 0.05C and 3C. Stage start SOCs strictly increasing,
  the first one 0.10.
- Budget: **at most 24 candidates in total**, in rounds of at most 4.
- Write each round to `rounds/roundN.json` as
  `[{"id", "rationale", "socBreak", "cRate"}]`, run
  `evaluate_candidates('rounds/roundN.json', 10)`, read `roundN_results.md`,
  write what you learned in `AGENT-LOG.md`, and propose the next round.
  Stop when one more round no longer improves the time by more than 1 min, or the budget is used.

The tool is a physics model of the cell (`src/sim_charge.m`). Run it with GNU Octave:

    OMP_NUM_THREADS=3 octave-cli --no-history --norc -q --eval "addpath('src'); evaluate_candidates('rounds/round1.json', 10)"
