"""Replay the charging current profiles from run_all.m in PyBaMM's DFN model.

The MATLAB model is a calibrated single particle model. This script checks the
final protocols with the higher-fidelity Doyle-Fuller-Newman model (PyBaMM,
Chen2020 parameters). It reports the lowest anode potential at the
anode/separator interface, which is negative when lithium plating is possible.

The DFN run is isothermal at the coolant temperature. Around 25 degC this leans
cautious (a real cell warms up). It is NOT a cautious check in the cold: the
Chen2020 parameter set does not slow solid diffusion at low temperature.

    python replay_in_dfn.py [profile_dir] [out.md]   (default: results/profiles -> dfn_replay.md)
"""
from pathlib import Path
import csv
import numpy as np
import pybamm

HERE = Path(__file__).resolve().parent
PROF = HERE.parent / "results" / "profiles"
STO_N, STO_P = (0.0279, 0.9014), (0.9084, 0.2661)
CMAX_N, CMAX_P = 33133.0, 63104.0
SOC0 = 0.10


def replay(path, amb_C):
    d = np.genfromtxt(path, delimiter=",", names=True)
    t, I = d["t_s"], d["I_A"]
    t, idx = np.unique(t, return_index=True)
    I = I[idx]
    pv = pybamm.ParameterValues("Chen2020")
    pv["Initial concentration in negative electrode [mol.m-3]"] = (STO_N[0] + SOC0 * (STO_N[1] - STO_N[0])) * CMAX_N
    pv["Initial concentration in positive electrode [mol.m-3]"] = (STO_P[0] + SOC0 * (STO_P[1] - STO_P[0])) * CMAX_P
    pv["Ambient temperature [K]"] = 273.15 + amb_C
    pv["Initial temperature [K]"] = 273.15 + amb_C
    # PyBaMM: positive current = discharge
    pv["Current function [A]"] = pybamm.Interpolant(t, -I, pybamm.t, interpolator="linear")
    sim = pybamm.Simulation(pybamm.lithium_ion.DFN(), parameter_values=pv)
    sol = sim.solve(t_eval=np.linspace(0, t[-1], 600), t_interp=np.linspace(0, t[-1], 600))
    an = sol["Negative electrode surface potential difference at separator interface [V]"].entries
    v = sol["Voltage [V]"].entries
    return 1e3 * an.min(), v.max(), 1e3 * d["margin_V"].min(), t[-1] / 60


def main():
    import sys
    prof = Path(sys.argv[1]) if len(sys.argv) > 1 else PROF
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else HERE / "dfn_replay.md"
    rows = []
    for f in sorted(prof.glob("*.csv")):
        amb = int(f.stem.rsplit("_", 1)[1].rstrip("C"))
        try:
            rows.append((f.stem, *replay(f, amb)))
        except Exception as e:  # report and keep going
            rows.append((f.stem, float("nan"), float("nan"), float("nan"), float("nan")))
            print("failed", f.stem, e)
        print(rows[-1])
    with open(out, "w") as fh:
        fh.write(f"# DFN replay (PyBaMM {pybamm.__version__}, Chen2020, isothermal at coolant temperature)\n\n")
        fh.write("| Profile | Time [min] | Min anode potential, design model (SPM) [mV] | Min anode potential, PyBaMM DFN [mV] | Max voltage, DFN [V] |\n|---|---|---|---|---|\n")
        for name, an, vmax, an_spm, tmin in rows:
            fh.write(f"| {name} | {tmin:.1f} | {an_spm:.1f} | {an:.1f} | {vmax:.3f} |\n")
    print(out.read_text())


if __name__ == "__main__":
    main()
