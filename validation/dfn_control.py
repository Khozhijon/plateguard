"""Control for dfn_carry.py: is it the wear estimate, or only that less charge goes in?

The two-state charger (no wear estimate) is stopped, cell by cell, at exactly the
charge the capacity-state charger delivered on its last charge in dfn_carry.py.
Same DFN cells and sensor noise as that charge.

    python dfn_control.py [ambient_C] [workers]      after dfn_carry.py

Writes dfn_control_<T>C.md.
"""
import csv
import sys
from multiprocessing import Pool

import numpy as np

from dfn_ageing import HERE, charge


def main():
    amb = int(sys.argv[1]) if len(sys.argv) > 1 else 25
    workers = int(sys.argv[2]) if len(sys.argv) > 2 else 2
    with open(HERE / f"dfn_carry_{amb}C.csv") as f:
        rows = list(csv.DictReader(f))
    last = max(int(r["charge"]) for r in rows)
    ref = [r for r in rows if int(r["charge"]) == last and r["wear"] != "none"]
    jobs = [(int(r["cell"]), amb, r["wear"], "two states", 1.0, last, float(r["delivered_share"])) for r in ref]
    with Pool(workers) as pool:
        out = []
        for r in pool.imap(charge, jobs):
            out.append(r)
            print("%-40s %-20s cell %3d  %6.1f min  lowest %6.1f mV  Vmax %.3f  g %.3f  share %.3f" % r, flush=True)
    text = [f"# Same charge without the wear estimate, DFN, {amb} degC\n",
            "Two-state charger stopped, cell by cell, at the charge the capacity-state charger delivered on charge "
            f"{last} of `dfn_carry.py`. Same cells and sensor noise. Made by `dfn_control.py`.\n",
            "| Wear | Charger | Median time [min] | Delivered | Median / worst anode potential [mV] | Cells that plate |",
            "|---|---|---|---|---|---|"]
    for w in dict.fromkeys(r["wear"] for r in ref):
        for name, sel in (("two states, same charge", [(x[3], x[4], x[7]) for x in out if x[0] == w]),
                          ("capacity state, remembered", [(float(r["time_min"]), float(r["min_anode_mV"]),
                                                           float(r["delivered_share"])) for r in ref if r["wear"] == w])):
            t, an, share = map(np.array, zip(*sel))
            ok = an[~np.isnan(an)]
            text.append("| %s | %s | %.1f | %.0f %% | %.1f / %.1f | %d of %d |" % (
                w, name, np.median(t), 100 * np.median(share), np.median(ok), ok.min(), (ok < 0).sum(), len(sel)))
    (HERE / f"dfn_control_{amb}C.md").write_text("\n".join(text) + "\n")
    print("\n".join(text))


if __name__ == "__main__":
    main()
