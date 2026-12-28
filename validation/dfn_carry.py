"""Successive charges in the DFN with the wear estimate carried over (see ageing_carry.m).

The charger with the capacity state remembers g from one charge to the next and
stops at the usual target divided by g (the same share of what the worn cell can
hold). Both rules were chosen on the design model (ageing_carry.m); the DFN here
had no part in choosing them. Each cell is charged several times in a row, and
the DFN cell starts every charge in the same worn, rested state.

    python dfn_carry.py [charges] [ambient_C] [workers] [cells]

Writes dfn_carry_<T>C.csv and .md.
"""
import sys
from multiprocessing import Pool

import numpy as np
import pybamm

from dfn_ageing import HERE, charge

CHARGER = "with capacity state"
CASES = ["none", "25 % anode material lost",
         "mixed: anode 15 %, cathode 10 %, lithium 5 %, resistance +30 %"]


def main():
    charges = int(sys.argv[1]) if len(sys.argv) > 1 else 3
    amb = int(sys.argv[2]) if len(sys.argv) > 2 else 25
    workers = int(sys.argv[3]) if len(sys.argv) > 3 else 2
    cells = int(sys.argv[4]) if len(sys.argv) > 4 else 20
    g = {(w, c): 1.0 for w in CASES for c in range(1, cells + 1)}
    rows = []
    with Pool(workers) as pool:
        for k in range(1, charges + 1):
            jobs = [(c, amb, w, CHARGER, g[w, c], k, True) for w, c in g]
            for r in pool.imap(charge, jobs):
                g[r[0], r[2]] = r[6]
                rows.append((k,) + r)
                print("charge %d" % k, "%-26s %-20s cell %3d  %6.1f min  lowest %6.1f mV  Vmax %.3f  g %.3f  share %.3f" % r,
                      flush=True)
    with open(HERE / f"dfn_carry_{amb}C.csv", "w") as f:
        f.write("charge,wear,charger,cell,time_min,min_anode_mV,max_V,final_g,delivered_share\n")
        f.writelines('%d,"%s","%s",%d,%.2f,%.2f,%.4f,%.4f,%.4f\n' % r for r in rows)
    with open(HERE / f"dfn_carry_{amb}C.md", "w") as f:
        f.write(f"# Wear estimate carried from charge to charge, DFN, {amb} degC (PyBaMM {pybamm.__version__})\n\n"
                f"Charger with the capacity state; each charge starts from the g the same cell ended the previous one "
                f"with and stops at the usual target divided by g. {cells} DFN cells per row, the same as in "
                "`dfn_ageing.py`, new sensor noise each charge. \"Delivered\" is the share of 0.7 of a new cell's "
                "capacity. The DFN is isothermal. Made by `dfn_carry.py`.\n\n"
                "| Wear | Charge | Median time [min] | Delivered | Median / worst anode potential [mV] | "
                "Cells that plate | Median final g |\n|---|---|---|---|---|---|---|\n")
        for w in CASES:
            for k in range(1, charges + 1):
                sel = [r for r in rows if r[0] == k and r[1] == w]
                an = np.array([r[5] for r in sel])
                ok = an[~np.isnan(an)]
                f.write("| %s | %d | %.1f | %.0f %% | %.1f / %.1f | %d of %d%s | %.3f |\n" % (
                    w, k, np.median([r[4] for r in sel]), 100 * np.median([r[8] for r in sel]),
                    np.median(ok), ok.min(), (ok < 0).sum(), len(sel),
                    "" if len(ok) == len(sel) else f" ({len(sel) - len(ok)} solver failures)",
                    np.median([r[7] for r in sel])))
    print((HERE / f"dfn_carry_{amb}C.md").read_text())


if __name__ == "__main__":
    main()
