"""Same tuning rule for every charger, on the DFN itself.

closed_loop_dfn.py runs chargers whose settings were chosen on the (pessimistic)
design model. Here each charger gets one setting re-chosen on DFN training cells
by one rule: the fastest setting whose lowest anode potential over the training
cells stays at or above +10 mV with the voltage never above 4.21 V. The chosen
settings are then run on other cells.

    python dfn_fair.py [ambient_C] [workers]             # the four chargers, floor +10 mV
    python dfn_fair.py [ambient_C] [workers] margin 25   # back-off shapes only, floor +25 mV

Training cells are numbers 201..212, test cells 1..40 (see closed_loop_dfn.py).
Writes dfn_fair_<T>C.csv and .md (dfn_fair_margin_<T>C for the second form).
"""
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import pybamm

from closed_loop_dfn import TABLES, multipliers, plant
from controller import Charger, cell

HERE = Path(__file__).resolve().parent
FLOOR_mV = 10.0
VLIMIT = 4.21
TRAIN = list(range(201, 213))
TEST = list(range(1, 41))


def settings(kind, x, shape, amb_C):
    """Charger keyword arguments for a charger of `kind` with free setting x."""
    if kind == "constant current":
        return dict(table=([0.10], [x]))
    if kind == "two-step":
        switch, ratio = shape
        return dict(table=([0.10, switch], [x, ratio * x]))
    if kind == "six-stage table":
        breaks, rates, _ = TABLES[amb_C]
        return dict(table=(breaks, [x * r for r in rates]))
    if kind == "fixed back-off":
        return dict(bo_V=1e-3 * x, bo_frac=0.0)         # x in mV
    return dict(bo_V=0.009 * x, bo_frac=0.35 * x)       # PlateGuard, back-off scaled by x


def charge(job):
    """One closed-loop charge: (time [min], lowest anode potential [mV], highest voltage)."""
    c, amb_C, kw, stop_below = job
    p = cell(amb_C)
    m = multipliers(c)
    ctl, sim = Charger(p, **kw), plant(m, amb_C, p, cutoff_V=4.6)
    rng = np.random.default_rng(1000 + c)
    I, Q, Qend, worst, vmax, k = 0.0, 0.0, 0.7 * p["Q_Ah"] * 3600, np.inf, 0.0, 0
    while Q < Qend and k < 21600:
        try:
            sol = sim.step(1.0, t_eval=[0, 1.0], inputs={"Current function [A]": -I}, save=False)
        except pybamm.SolverError:                      # the DFN broke down: count as unsafe
            return float("nan"), -999.0, 9.9
        an = 1e3 * sol["Negative electrode surface potential difference at separator interface [V]"].entries[-1]
        V = float(sol["Voltage [V]"].entries[-1])
        worst, vmax, Q, k = min(worst, float(an)), max(vmax, V), Q + I, k + 1
        if stop_below > -1e8 and (worst < stop_below or vmax > VLIMIT):
            return float("nan"), worst, vmax
        w = rng.standard_normal(3) * [0.02, 0.003, 0.3]
        I = ctl.step(I + w[0], V + w[1], 273.15 + amb_C + w[2])
    return (k / 60 if Q >= Qend else float("inf")), worst, vmax


def tune(pool, kind, shape, amb_C, cells, safe, unsafe, steps):
    """Bisect between a safe and an unsafe value of the setting; return the safe end.

    Returns None when even the starting safe value breaks the floor.
    """
    def ok(x):
        kw = settings(kind, x, shape, amb_C)
        res = pool.map(charge, [(c, amb_C, kw, FLOOR_mV) for c in cells], chunksize=1)
        return all(w >= FLOOR_mV and v <= VLIMIT for _, w, v in res)

    if not ok(safe):
        return None
    if ok(unsafe):
        return unsafe
    for _ in range(steps):
        mid = 0.5 * (safe + unsafe)
        safe, unsafe = (mid, unsafe) if ok(mid) else (safe, mid)
    return safe


def nominal_time(kind, x, shape, amb_C):
    return charge((0, amb_C, settings(kind, x, shape, amb_C), -1e9))[0]


def choose(pool, kind, amb_C, hard, margin=False):
    """Best (setting, shape) of one charger on the training cells."""
    span = {"constant current": (0.2, 1.5), "two-step": (0.3, 2.4),
            "six-stage table": (0.3, 1.5), "PlateGuard": (2.5, -0.5) if margin else (1.5, -0.5),
            "fixed back-off": (80.0, -10.0)}[kind]
    shapes = ([(s, r) for s in (0.3, 0.4, 0.5, 0.6) for r in (0.45, 0.6, 0.75)]
              if kind == "two-step" else [None])
    hard = list(hard)
    while True:
        found = []
        for shape in shapes:
            x = tune(pool, kind, shape, amb_C, hard, *span, steps=7 if margin else 6)
            if x is not None:
                t = nominal_time(kind, x, shape, amb_C)
                found.append((t, x, shape))
                print(f"  {kind} {shape or ''}: setting {x:.3f}, unperturbed cell {t:.1f} min", flush=True)
        _, x, shape = min(found, key=lambda f: f[0])
        kw = settings(kind, x, shape, amb_C)
        res = pool.map(charge, [(c, amb_C, kw, -1e9) for c in TRAIN], chunksize=1)
        broke = [c for c, (_, w, v) in zip(TRAIN, res) if (w < FLOOR_mV or v > VLIMIT) and c not in hard]
        if not broke:
            return x, shape, min(r[1] for r in res)
        print(f"  {kind}: training cells {broke} break the floor, adding them", flush=True)
        hard += broke


def main():
    global FLOOR_mV
    margin = len(sys.argv) > 3 and sys.argv[3] == "margin"
    if len(sys.argv) > 4:
        FLOOR_mV = float(sys.argv[4])
    stem = "dfn_fair_margin" if margin else "dfn_fair"
    amb = int(sys.argv[1]) if len(sys.argv) > 1 else 25
    workers = int(sys.argv[2]) if len(sys.argv) > 2 else 3
    kinds = (["PlateGuard", "fixed back-off"] if margin
             else ["PlateGuard", "constant current", "two-step", "six-stage table"])
    with Pool(workers) as pool:
        probe = settings("constant current", 0.8 if amb >= 25 else 0.45, None, amb)
        res = pool.map(charge, [(c, amb, probe, -1e9) for c in TRAIN], chunksize=1)
        hard = [c for _, c in sorted(zip((r[1] for r in res), TRAIN))][:4]
        print("hardest training cells:", hard, flush=True)
        rows, summary = [], []
        for kind in kinds:
            x, shape, train_worst = choose(pool, kind, amb, hard, margin)
            kw = settings(kind, x, shape, amb)
            res = pool.map(charge, [(c, amb, kw, -1e9) for c in TEST], chunksize=1)
            t = np.array([r[0] for r in res])
            an = np.array([r[1] for r in res])
            v = np.array([r[2] for r in res])
            rows += [(c, kind, *r) for c, r in zip(TEST, res)]
            what = {"constant current": f"{x:.2f}C",
                    "two-step": f"{x:.2f}C to {100 * (shape or (0, 0))[0]:.0f} %, then {x * (shape or (0, 0))[1]:.2f}C",
                    "six-stage table": f"table x {x:.2f}",
                    "fixed back-off": f"{x:.1f} mV",
                    "PlateGuard": f"back-off x {x:.2f}"}[kind]
            summary.append((kind, what, train_worst, np.median(t), np.median(an), an.min(),
                            int((an < FLOOR_mV).sum()), int((an < 0).sum()), v.max()))
            print("RESULT", summary[-1], flush=True)
    with open(HERE / f"{stem}_{amb}C.csv", "w") as f:
        f.write("cell,charger,time_min,min_anode_mV,max_V\n")
        f.writelines('%d,"%s",%.2f,%.2f,%.4f\n' % r for r in rows)
    with open(HERE / f"{stem}_{amb}C.md", "w") as f:
        f.write(f"# One tuning rule for every charger, on the DFN, {amb} degC (PyBaMM {pybamm.__version__})\n\n")
        f.write("Each charger's setting is the fastest one that keeps the anode potential at or above "
                f"+{FLOOR_mV:.0f} mV, and the voltage at or below {VLIMIT} V, on {len(TRAIN)} DFN training cells. "
                f"Results are on {len(TEST)} other cells. "
                "Made by `dfn_fair.py`.\n\n")
        f.write("| Charger | Chosen setting | lowest on training cells [mV] | test: median time [min] | "
                "median / worst anode potential [mV] | cells below the floor | cells that plate | highest voltage [V] |\n")
        f.write("|---|---|---|---|---|---|---|---|\n")
        for s in summary:
            f.write("| %s | %s | %.1f | %.1f | %.1f / %.1f | %d of %d | %d of %d | %.3f |\n" % (
                s[0], s[1], s[2], s[3], s[4], s[5], s[6], len(TEST), s[7], len(TEST), s[8]))
    print((HERE / f"{stem}_{amb}C.md").read_text())


if __name__ == "__main__":
    main()
