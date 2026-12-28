"""Worn cells in the DFN: does the capacity state help against a plant it does not model?

The ageing tests in ageing_capstate.m wear the cell the same way the filter's
third state models it. Here the worn cell is PyBaMM's DFN, with its electrolyte
and through-thickness gradients, and several kinds of wear, some of which the
filter has no state for. Same charger code as closed_loop_dfn.py (controller.py),
noisy sensors, one current update per second, stop after 0.7 of the NEW cell's
capacity.

    python dfn_ageing.py [cells] [ambient_C] [workers]

Cells 1..n carry the parameter spread of closed_loop_dfn.py, except that its
random 0..8 % capacity loss is replaced by the named wear. Writes
dfn_ageing_<T>C.csv and .md.
"""
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import pybamm

from closed_loop_dfn import multipliers, scaled
from controller import Charger, cell

HERE = Path(__file__).resolve().parent
# anode / cathode active material kept, lithium inventory lost (share of the anode window), resistance factor
WEAR = {
    "none": dict(an=1.00, ca=1.00, lli=0.00, res=1.0),
    "15 % anode material lost": dict(an=0.85, ca=1.00, lli=0.00, res=1.0),
    "25 % anode material lost": dict(an=0.75, ca=1.00, lli=0.00, res=1.0),
    "15 % anode lost, 30 % more resistance": dict(an=0.85, ca=1.00, lli=0.00, res=1.3),
    "mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 %": dict(an=0.85, ca=0.90, lli=0.05, res=1.3),
}
CHARGERS = {"two states": False, "with capacity state": True}


def plant(m, wear, amb_C, p):
    pv = pybamm.ParameterValues("Chen2020")
    pv["Upper voltage cut-off [V]"] = 4.6
    soc0 = 0.10 + m["soc"]
    for side, e, key in (("negative", p["n"], "Negative"), ("positive", p["p"], "Positive")):
        sto = e["sto0"] + soc0 * (e["sto100"] - e["sto0"])
        if side == "negative":
            sto = max(sto - wear["lli"] * (e["sto100"] - e["sto0"]), 0.005)
        pv[f"Initial concentration in {side} electrode [mol.m-3]"] = sto * e["cmax"]
        name = f"{key} particle diffusivity [m2.s-1]"
        pv[name] = scaled(pv[name], m["Dn"] if side == "negative" else m["Dp"])
        name = f"{key} electrode exchange-current density [A.m-2]"
        pv[name] = scaled(pv[name], m["kn"] if side == "negative" else m["kp"])
    name = "Electrolyte conductivity [S.m-1]"
    pv[name] = scaled(pv[name], 1 / (m["Rsep"] * wear["res"]))
    pv["Contact resistance [Ohm]"] = (m["Rohm"] * wear["res"] - 1) * p["Rohm"]
    pv["Negative electrode active material volume fraction"] *= wear["an"]
    pv["Positive electrode active material volume fraction"] *= wear["ca"]
    pv["Ambient temperature [K]"] = pv["Initial temperature [K]"] = 273.15 + amb_C
    pv["Current function [A]"] = "[input]"
    model = pybamm.lithium_ion.DFN({"contact resistance": "true"})
    return pybamm.Simulation(model, parameter_values=pv,
                             solver=pybamm.IDAKLUSolver(rtol=1e-6, atol=1e-8))


def charge(job):
    c, amb_C, wear_name, charger, *later = job
    # dfn_carry.py: wear estimate kept from the last charge; by_g = True stops at the target divided by g,
    # a number stops at that share of the target (the control run: same charge, no wear estimate)
    g0, k_charge, by_g = later if later else (1.0, 1, False)
    p = cell(amb_C)
    m = multipliers(c)
    ctl = Charger(p, cap=CHARGERS[charger], g0=g0)
    rng = np.random.default_rng(1000 + c + 100 * (k_charge - 1))
    I, Q, worst, vmax, k = 0.0, 0.0, np.inf, 0.0, 0
    Qend = 0.7 * p["Q_Ah"] * 3600
    try:
        sim = plant(m, WEAR[wear_name], amb_C, p)
        while Q < (Qend / ctl.g if by_g is True else Qend * (by_g or 1.0)) and k < 21600:
            sol = sim.step(1.0, t_eval=[0, 1.0], inputs={"Current function [A]": -I}, save=False)
            an = 1e3 * sol["Negative electrode surface potential difference at separator interface [V]"].entries[-1]
            V = float(sol["Voltage [V]"].entries[-1])
            worst, vmax, Q, k = min(worst, float(an)), max(vmax, V), Q + I, k + 1
            w = rng.standard_normal(3) * [0.02, 0.003, 0.3]
            I = ctl.step(I + w[0], V + w[1], 273.15 + amb_C + w[2])
    except pybamm.SolverError:
        row = (wear_name, charger, c, float("nan"), float("nan"), vmax, ctl.g)
        return row + (Q / Qend,) if later else row
    done = k < 21600
    row = (wear_name, charger, c, k / 60 if done else float("inf"), worst, vmax, ctl.g)
    return row + (Q / Qend,) if later else row


def main():
    cells = int(sys.argv[1]) if len(sys.argv) > 1 else 20
    amb = int(sys.argv[2]) if len(sys.argv) > 2 else 25
    workers = int(sys.argv[3]) if len(sys.argv) > 3 else 2
    jobs = [(c, amb, w, ch) for w in WEAR for c in range(1, cells + 1) for ch in CHARGERS]
    rows = []
    with Pool(workers) as pool:
        for r in pool.imap(charge, jobs):
            rows.append(r)
            print("%-40s %-20s cell %3d  %6.1f min  lowest %6.1f mV  Vmax %.3f  g %.3f" % r, flush=True)
    with open(HERE / f"dfn_ageing_{amb}C.csv", "w") as f:
        f.write("wear,charger,cell,time_min,min_anode_mV,max_V,final_g\n")
        f.writelines('"%s","%s",%d,%.2f,%.2f,%.4f,%.4f\n' % r for r in rows)
    with open(HERE / f"dfn_ageing_{amb}C.md", "w") as f:
        f.write(f"# Worn cells in the DFN, {amb} degC (PyBaMM {pybamm.__version__})\n\n")
        f.write(f"{cells} DFN cells per row with the parameter spread of `closed_loop_dfn.py`, worn as named, "
                "noisy sensors, one current update per second, 70 % of the new cell's capacity delivered. "
                "The DFN is isothermal. Made by `dfn_ageing.py`.\n\n")
        f.write("| Wear | Charger | Median time [min] | Median / worst anode potential [mV] | Cells that plate | "
                "Highest voltage [V] | Median final g |\n|---|---|---|---|---|---|---|\n")
        for w in WEAR:
            for ch in CHARGERS:
                sel = [r for r in rows if r[0] == w and r[1] == ch]
                an = np.array([r[4] for r in sel])
                ok = an[~np.isnan(an)]
                f.write("| %s | %s | %.1f | %.1f / %.1f | %d of %d%s | %.3f | %s |\n" % (
                    w, ch, np.median([r[3] for r in sel]), np.median(ok), ok.min(), (ok < 0).sum(), len(sel),
                    "" if len(ok) == len(sel) else f" ({len(sel) - len(ok)} solver failures)",
                    max(r[5] for r in sel),
                    "%.3f" % np.median([r[6] for r in sel]) if CHARGERS[ch] else "-"))
    print((HERE / f"dfn_ageing_{amb}C.md").read_text())


if __name__ == "__main__":
    main()
