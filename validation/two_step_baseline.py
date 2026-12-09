"""A stronger simple baseline: the best two-step constant-current charge in the DFN.

Charges 10 -> 80 % SOC at c1 until the switch point, then at c2 (25 degC,
isothermal, PyBaMM DFN, Chen2020) over a grid of the three numbers, and keeps the fastest one
that is at least as safe as the governor's own profile (+8.8 mV) without
exceeding 4.2 V.

    python two_step_baseline.py        writes two_step_baseline.md
"""
from pathlib import Path
import numpy as np
import pybamm

STO_N, STO_P = (0.0279, 0.9014), (0.9084, 0.2661)
CMAX_N, CMAX_P = 33133.0, 63104.0
CAPACITY_AH = 5.0899            # usable anode capacity of the design model
C1 = tuple(round(0.80 + 0.05 * i, 2) for i in range(11))          # 0.80 .. 1.30C
SWITCH = tuple(round(0.35 + 0.025 * i, 3) for i in range(13))      # 35 .. 65 % SOC
C2_STEP, C2_MAX = 0.005, 0.75
MIN_PER_C = CAPACITY_AH / 5.0 * 60                                 # minutes for SOC 0..1 at 1C
FLOOR_MV = 8.8                  # the governor's lowest anode potential in this model


def run(c1, switch, c2):
    pv = pybamm.ParameterValues("Chen2020")
    pv["Initial concentration in negative electrode [mol.m-3]"] = (STO_N[0] + 0.1 * (STO_N[1] - STO_N[0])) * CMAX_N
    pv["Initial concentration in positive electrode [mol.m-3]"] = (STO_P[0] + 0.1 * (STO_P[1] - STO_P[0])) * CMAX_P
    pv["Ambient temperature [K]"] = pv["Initial temperature [K]"] = 298.15
    t1 = (switch - 0.1) * CAPACITY_AH / (5.0 * c1) * 3600
    t2 = t1 + (0.8 - switch) * CAPACITY_AH / (5.0 * c2) * 3600
    knots = np.array([0.0, t1, t1 + 1.0, t2])
    amps = -5.0 * np.array([c1, c1, c2, c2])
    pv["Current function [A]"] = pybamm.Interpolant(knots, amps, pybamm.t, interpolator="linear")
    t = np.unique(np.concatenate([np.linspace(0, t2, 600), knots]))
    sol = pybamm.Simulation(pybamm.lithium_ion.DFN(), parameter_values=pv).solve(t_eval=t, t_interp=t)
    anode = sol["Negative electrode surface potential difference at separator interface [V]"].entries
    return t2 / 60, 1e3 * anode.min(), sol["Voltage [V]"].entries.max()


def passes(c1, switch, c2):
    try:
        minutes, anode, volts = run(c1, switch, c2)
    except Exception:           # a solve that stops early does not count
        return None
    return (c1, switch, c2, minutes, anode, volts) if anode >= FLOOR_MV and volts <= 4.2 else None


def main():
    best = passes(1.0, 0.5, 0.55)
    for c1 in C1:
        for s in SWITCH:
            # slowest second step that would still beat the best time found so far
            left = best[3] - MIN_PER_C * (s - 0.1) / c1
            if left <= 0:
                continue
            c2 = C2_STEP * np.ceil(MIN_PER_C * (0.8 - s) / left / C2_STEP)
            while c2 <= min(c1, C2_MAX) + 1e-9:
                hit = passes(c1, s, round(float(c2), 3))
                if hit is None:
                    break
                if hit[3] < best[3]:
                    best = hit
                c2 += C2_STEP
        print("first step", c1, "best so far %.1f min" % best[3], flush=True)
    c1, s, c2, minutes, anode, volts = best
    lines = ["# Best two-step constant current in the DFN model (25 degC, 10 -> 80 % SOC)", "",
             f"Search: first step {C1[0]}-{C1[-1]}C in steps of 0.05, switch at {100 * SWITCH[0]:.0f}-{100 * SWITCH[-1]:.0f} % SOC "
             f"in steps of 2.5, second step in steps of {C2_STEP}C. Fastest combination with at least +{FLOOR_MV} mV and at most 4.2 V:", "",
             "| First step | Switch at SOC | Second step | Time [min] | Lowest anode potential, DFN [mV] | Max voltage [V] |",
             "|---|---|---|---|---|---|",
             f"| {c1:.2f}C | {s:.3f} | {c2:.3f}C | {minutes:.1f} | {anode:.1f} | {volts:.3f} |", "",
             "The governor's profile takes 48.7 min at +8.8 mV in the same model."]
    (Path(__file__).resolve().parent / "two_step_baseline.md").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
