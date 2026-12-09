"""Closed loop against a plant the charger does not know: PyBaMM's DFN model.

The charger (controller.py) gets noisy current, voltage and temperature once a
second and sets the current. The plant is a Doyle-Fuller-Newman cell whose
parameters differ from the charger's model: the same multipliers as
src/test_cells.m (diffusivities and rate constants +/-25 %, electrolyte
conductivity and series resistance +/-20 %, 0..8 % lost anode capacity, start
SOC +/-3 %). The DFN is isothermal at the coolant temperature.

    python closed_loop_dfn.py [cells] [ambient_C] [workers]

Cell 0 is the unperturbed DFN. Writes dfn_closed_loop_<T>C.csv and .md.
"""
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import pybamm

from controller import Charger, cell

HERE = Path(__file__).resolve().parent
TABLES = {25: ([0.10, 0.21, 0.30, 0.50, 0.62, 0.70], [1.55, 1.17, 0.93, 0.82, 0.55, 0.48], 0.63),
          10: ([0.10, 0.20, 0.32, 0.54, 0.60, 0.67], [1.004, 0.647, 0.529, 0.444, 0.359, 0.279], 0.70)}
PRIMES = [2, 3, 5, 7, 11, 13, 17, 19]


def halton(i, base):
    f, r = 1.0, 0.0
    while i > 0:
        f /= base
        r += f * (i % base)
        i //= base
    return r


def multipliers(c):
    if c == 0:
        return dict(Dn=1, Dp=1, kn=1, kp=1, Rohm=1, Rsep=1, cap=1, soc=0.0)
    u = [halton(c, b) for b in PRIMES]
    pm = lambda x, w: 1 + w * (2 * x - 1)
    return dict(Dn=pm(u[0], .25), Dp=pm(u[1], .25), kn=pm(u[2], .25), kp=pm(u[3], .25),
                Rohm=pm(u[4], .20), Rsep=pm(u[5], .20), cap=1 - 0.08 * u[6], soc=0.03 * (2 * u[7] - 1))


def scaled(value, factor):
    return (lambda *a: factor * value(*a)) if callable(value) else factor * value


def plant(m, amb_C, p, cutoff_V=None):
    pv = pybamm.ParameterValues("Chen2020")
    if cutoff_V:
        pv["Upper voltage cut-off [V]"] = cutoff_V
    soc0 = 0.10 + m["soc"]
    for side, e, key in (("negative", p["n"], "Negative"), ("positive", p["p"], "Positive")):
        sto = e["sto0"] + soc0 * (e["sto100"] - e["sto0"])
        pv[f"Initial concentration in {side} electrode [mol.m-3]"] = sto * e["cmax"]
        f = m["Dn"] if side == "negative" else m["Dp"]
        for name in (f"{key} particle diffusivity [m2.s-1]",):
            pv[name] = scaled(pv[name], f)
        name = f"{key} electrode exchange-current density [A.m-2]"
        pv[name] = scaled(pv[name], m["kn"] if side == "negative" else m["kp"])
    name = "Electrolyte conductivity [S.m-1]"
    pv[name] = scaled(pv[name], 1 / m["Rsep"])
    # a difference from the base cell, so negative means less series resistance than it has
    pv["Contact resistance [Ohm]"] = (m["Rohm"] - 1) * p["Rohm"]
    pv["Negative electrode active material volume fraction"] *= m["cap"]
    pv["Ambient temperature [K]"] = pv["Initial temperature [K]"] = 273.15 + amb_C
    pv["Current function [A]"] = "[input]"
    model = pybamm.lithium_ion.DFN({"contact resistance": "true"})
    return pybamm.Simulation(model, parameter_values=pv,
                             solver=pybamm.IDAKLUSolver(rtol=1e-6, atol=1e-8))


def charge(job):
    c, amb_C, name = job
    p = cell(amb_C)
    m = multipliers(c)
    breaks, rates, factor = TABLES[amb_C]
    kw = {"estimator, 30 mV": dict(bo_V=0.030, bo_frac=0.0),
          "estimator, 9 mV + 35 % R": dict(bo_V=0.009, bo_frac=0.35),
          "six-stage table, slowed": dict(table=(breaks, [factor * r for r in rates]))}[name]
    ctl = Charger(p, **kw)
    sim = plant(m, amb_C, p)
    rng = np.random.default_rng(1000 + c)
    I, Q, Qend = 0.0, 0.0, 0.7 * p["Q_Ah"] * 3600
    worst, vmax, k = np.inf, 0.0, 0
    while Q < Qend and k < 21600:
        sol = sim.step(1.0, t_eval=[0, 1.0], inputs={"Current function [A]": -I},
                       save=False)
        an = 1e3 * sol["Negative electrode surface potential difference at separator interface [V]"].entries[-1]
        V = float(sol["Voltage [V]"].entries[-1])
        worst, vmax, Q, k = min(worst, an), max(vmax, V), Q + I, k + 1
        w = rng.standard_normal(3) * [0.02, 0.003, 0.3]
        I = ctl.step(I + w[0], V + w[1], 273.15 + amb_C + w[2])
    return c, name, k / 60 if Q >= Qend else float("inf"), worst, vmax


def main():
    cells = int(sys.argv[1]) if len(sys.argv) > 1 else 20
    amb = int(sys.argv[2]) if len(sys.argv) > 2 else 25
    workers = int(sys.argv[3]) if len(sys.argv) > 3 else 3
    names = ["estimator, 9 mV + 35 % R", "estimator, 30 mV", "six-stage table, slowed"]
    jobs = [(c, amb, n) for c in range(cells + 1) for n in names]
    rows = []
    with Pool(workers) as pool:
        for r in pool.imap_unordered(charge, jobs):
            rows.append(r)
            print("cell %3d  %-26s %6.1f min  lowest anode potential %6.1f mV  Vmax %.3f" % r, flush=True)
    rows.sort()
    with open(HERE / f"dfn_closed_loop_{amb}C.csv", "w") as f:
        f.write("cell,charger,time_min,min_anode_mV,max_V\n")
        f.writelines('%d,"%s",%.2f,%.2f,%.4f\n' % r for r in rows)
    with open(HERE / f"dfn_closed_loop_{amb}C.md", "w") as f:
        f.write(f"# Closed loop against the DFN, {amb} degC (PyBaMM {pybamm.__version__})\n\n")
        f.write(f"The unperturbed DFN and {cells} DFN cells that differ from the charger's model, "
                "noisy sensors, one current update per second. Made by `closed_loop_dfn.py`.\n\n")
        f.write("| Charger | Unperturbed cell: time [min] / lowest anode potential [mV] | "
                f"{cells} other cells: median time [min] | median / worst anode potential [mV] | cells that plate |\n")
        f.write("|---|---|---|---|---|\n")
        for n in names:
            nom = [r for r in rows if r[1] == n and r[0] == 0][0]
            oth = [r for r in rows if r[1] == n and r[0] > 0]
            an = np.array([r[3] for r in oth])
            f.write("| %s | %.1f / %.1f | %.1f | %.1f / %.1f | %d of %d |\n" % (
                n, nom[2], nom[3], np.median([r[2] for r in oth]), np.median(an), an.min(),
                (an < 0).sum(), len(oth)))
    print((HERE / f"dfn_closed_loop_{amb}C.md").read_text())


if __name__ == "__main__":
    main()
