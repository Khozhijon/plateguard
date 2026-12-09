"""Check controller.py against the MATLAB code on the worn cell of worn_cell.m.

    python check_port.py

Same loop as src/sim_charge_feedback.m, mode 'observer', no sensor noise. The
reference numbers are the ones MATLAB R2026b wrote to results/worn_cell_*.md.
"""
import re
import sys
from pathlib import Path

import numpy as np

from controller import N, Charger, cell, spm

RESULTS = Path(__file__).resolve().parent.parent / "results"


def worn(p):
    """perturb_cell.m with the multipliers of worn_cell.m."""
    q = {**p, "n": dict(p["n"]), "p": dict(p["p"])}
    q["n"]["D"] *= 0.85
    q["n"]["k"] *= 0.80
    q["Rohm"] *= 1.15
    q["Rsep"] *= 1.15
    q["n"]["eps"] *= 0.94
    q["n"]["S"] = 3 * q["n"]["eps"] / q["n"]["R"] * q["n"]["L"] * q["A"]
    return q


def charge(Tamb_C):
    p = cell(Tamb_C)
    true = worn(p)
    ctl = Charger(p)
    n, q = true["n"], true["p"]
    soc0 = 0.12
    x = np.concatenate([(n["sto0"] + soc0 * (n["sto100"] - n["sto0"])) * n["cmax"] * np.ones(N),
                        (q["sto0"] + soc0 * (q["sto100"] - q["sto0"])) * q["cmax"] * np.ones(N),
                        [p["Tamb"], p["Tamb"]]])
    I, Q, lowest = 0.0, 0.0, np.inf
    for k in range(21600):
        dx, y = spm(x, I, true)
        lowest = min(lowest, y["margin"])
        x = x + dx
        Q += I
        if Q >= 0.7 * p["Q_Ah"] * 3600:
            break
        I = ctl.step(I, y["V"], y["Ts"])
    return (k + 1) / 60, 1000 * lowest


def reference(Tamb_C):
    text = (RESULTS / f"worn_cell_{Tamb_C}C.md").read_text()
    row = re.search(r"Governor on the estimator[^|]*\|\s*([-\d.]+)\s*\|\s*([-\d.]+)", text)
    return float(row[1]), float(row[2])


ok = True
for Tamb in (25, 10):
    got, want = charge(Tamb), reference(Tamb)
    same = abs(got[0] - want[0]) <= 0.1 and abs(got[1] - want[1]) <= 0.1
    ok &= same
    print(f"{Tamb} degC  Python {got[0]:6.1f} min {got[1]:6.1f} mV   MATLAB {want[0]:6.1f} min "
          f"{want[1]:6.1f} mV   {'ok' if same else 'DIFFERENT'}")
sys.exit(0 if ok else 1)
