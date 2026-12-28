# Validation: is the fast model good enough to design a charger with?

The charger is designed on a single particle model (SPM) because it is fast enough for Simulink, the AI loop and `fmincon`. The designed current profiles are then replayed in [PyBaMM](https://pybamm.org)'s Doyle–Fuller–Newman (DFN) model, a separate higher-fidelity open-source solver with the same Chen2020 LG M50 parameters.

| Step | Script | Result |
|---|---|---|
| 1. Constant-current cross-check, 0.5–3C | `export_cc_profiles.m`, `compare_pybamm.py` | `pybamm_crosscheck.md`, `fig_pybamm.png`. Least-squares lumped resistances: Rohm = 14.5 mΩ, Rsep = 9.4 mΩ (design rounds 1–5 used an earlier fit of 9.04). Anode-potential RMS error 5–11 mV up to 1.5C, about 27 mV at 3C |
| 2. Replay the designed profiles in the DFN | `replay_in_dfn.py` | `dfn_round5.md` (round-5 AI winner: −31.2 mV). With the least-squares Rsep, the governor and the AI protocol looked safe in the SPM but fell to about −30 mV in the DFN. Dynamic profiles that start fast are harder than constant current |
| 3. Fixes tried and dropped | `tried/` | An SOC-dependent Rsep fits clearly better at 2–3C (3C: 29 → 15 mV RMS) and slightly worse at 0.5–1.5C; a two-layer anode barely changes the fit (15.5 → 15.4 mV). Neither was adopted |
| 4. Calibration (adopted) | `conservative_sweep.m` + `replay_in_dfn.py` | `conservative/dfn_sweep.md`. Rsep = 14 mΩ is the smallest swept value whose **governor** profile keeps the DFN anode potential ≥ 0 V (+8.8 mV) |
| 5. Replay of all final profiles | `replay_in_dfn.py` | `dfn_replay.md` (nominal), `dfn_stress.md` (cold, weak cooling, no warm credit) |
| 6. Fair constant-current baseline | `cc_baseline_sweep.py` | `cc_baseline_sweep.md`: 0.59C has about the same lowest anode potential in the DFN as the governor |

## Closed loop: the sensors-only charger against a DFN it does not know

`controller.py` is a line-by-line Python copy of the charger; `check_port.py` reproduces the MATLAB numbers of `worn_cell.m` with it. `closed_loop_dfn.py` then runs it once a second against a DFN plant with perturbed parameters and noisy sensors (`dfn_closed_loop_25C.md`, `dfn_closed_loop_10C.md`).

```
python check_port.py
python closed_loop_dfn.py 40 25     # cells, coolant temperature
python closed_loop_dfn.py 20 10
```

## Worn cells: the capacity state against a DFN it does not model

The filter's third state wears a cell in one way only (less anode surface). The DFN cells here are worn by removing active material, adding resistance and losing lithium (`dfn_ageing_25C.md`); `dfn_carry.py` then charges each cell three times with the wear estimate remembered (`dfn_carry_25C.md`), and `dfn_control.py` gives the two-state charger exactly the same charge (`dfn_control_25C.md`). The stop rule was added after the first result, chosen on the design model, and then run once here.

```
python dfn_ageing.py 20 25      # cells, coolant temperature
python dfn_carry.py 3 25        # charges in a row
python dfn_control.py 25
```

The tables below this section are about the **designed current profiles** of the nominal cell, replayed open loop.

## What this does and does not show

- **Governor at 25 °C:** its DFN result was used to choose Rsep, so it is a calibration and not an independent test.
- **CC-CV, AI and `fmincon` profiles:** not used in the calibration.
- **Temperature:** the DFN runs are isothermal at the coolant temperature. PyBaMM's Chen2020 set has temperature dependence for the reaction rates but not for solid or electrolyte diffusivity. The design model also speeds up diffusion and lowers resistance in a warm cell (assumed activation energies). That is why the governor with this "warm credit" gives −9.2 mV in the DFN at 35 °C (−12.1 mV with weak cooling), while with `p.warmCredit = false` it gives +17.5 mV (43.9 min).
- **No experiments.** A DFN is a model too.
