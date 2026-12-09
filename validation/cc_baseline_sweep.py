"""Which plain CC-CV charge is as safe as the governor, judged by the DFN model?

Charges 10 -> 80 % SOC at constant current in PyBaMM (DFN, Chen2020, 25 degC,
isothermal; 4.2 V is not reached below 1C) and reports the lowest anode
potential at the anode/separator interface for each C-rate.

    python cc_baseline_sweep.py        writes cc_baseline_sweep.md
"""
from pathlib import Path
import numpy as np
import pybamm

STO_N, STO_P = (0.0279, 0.9014), (0.9084, 0.2661)
CMAX_N, CMAX_P = 33133.0, 63104.0
CAPACITY_AH = 5.0899            # usable anode capacity of the design model
RATES = (0.50, 0.55, 0.59, 0.60, 0.65, 0.70)


def run(c_rate):
    pv = pybamm.ParameterValues("Chen2020")
    pv["Initial concentration in negative electrode [mol.m-3]"] = (STO_N[0] + 0.1 * (STO_N[1] - STO_N[0])) * CMAX_N
    pv["Initial concentration in positive electrode [mol.m-3]"] = (STO_P[0] + 0.1 * (STO_P[1] - STO_P[0])) * CMAX_P
    pv["Ambient temperature [K]"] = pv["Initial temperature [K]"] = 298.15
    current = 5.0 * c_rate
    t_end = 0.7 * CAPACITY_AH / current * 3600
    pv["Current function [A]"] = -current
    t = np.linspace(0, t_end, 600)
    sol = pybamm.Simulation(pybamm.lithium_ion.DFN(), parameter_values=pv).solve(t_eval=t, t_interp=t)
    anode = sol["Negative electrode surface potential difference at separator interface [V]"].entries
    return t_end / 60, 1e3 * anode.min(), sol["Voltage [V]"].entries.max()


def main():
    lines = ["# CC-CV rate sweep in the DFN model (25 degC, 10 -> 80 % SOC)", "",
             "The governor's profile reaches a lowest anode potential of +8.8 mV in the same DFN model "
             "(48.7 min), so the matched constant-current charge is the one near +8.8 mV.", "",
             "| C-rate | Time [min] | Lowest anode potential, DFN [mV] | Max voltage [V] |", "|---|---|---|---|"]
    for c in RATES:
        minutes, anode, volts = run(c)
        lines.append(f"| {c:.2f} | {minutes:.1f} | {anode:.1f} | {volts:.3f} |")
        print(lines[-1], flush=True)
    (Path(__file__).resolve().parent / "cc_baseline_sweep.md").write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
