"""Calibrate the two-layer-anode SPM against the PyBaMM DFN.

For each inter-layer resistance Rint on a grid (exported by
`export_cc_profiles(rates, Rint, tag)` into rint_scan/), fit the two lumped
resistances Rohm (terminal voltage) and Rsep (anode potential at the separator)
by least squares to DFN constant-current charges at 0.5-3C. Then pick the Rint
with the smallest anode-potential error. Rint = 0 is the plain single-particle model.

Writes two_layer_fit.md and two_layer_fit.json.
"""
from pathlib import Path
import json
import numpy as np
import pybamm
from compare_pybamm import run_pybamm, I1C

HERE = Path(__file__).resolve().parent
SCAN = HERE / "rint_scan"
RATES = [0.5, 1, 1.5, 2, 2.5, 3]
RINTS = [0, 2, 4, 6, 8, 12]   # mOhm


def main():
    dfn = {c: run_pybamm(pybamm.lithium_ion.DFN(), c) for c in RATES}
    res = []
    for R in RINTS:
        gv, ga = [], []
        for c in RATES:
            d = np.genfromtxt(SCAN / f"spm_cc_{c:g}C_Rint{R:g}.csv", delimiter=",", names=True)
            ah_s = d["t_s"] * c * I1C / 3600
            ah_p, v_p, an_p = dfn[c]
            hi = min(ah_s.max(), ah_p.max())
            g = np.linspace(0.02 * hi, hi, 250)
            I = c * I1C
            gv.append((I, np.interp(g, ah_p, v_p) - np.interp(g, ah_s, d["V"])))
            ga.append((I, np.interp(g, ah_s, d["anode_V"]) - np.interp(g, ah_p, an_p)))
        den = sum(I * I * x.size for I, x in ga)
        Rohm = sum(I * x.sum() for I, x in gv) / den
        Rsep = sum(I * x.sum() for I, x in ga) / den
        per = [(I / I1C, 1e3 * np.sqrt(np.mean((a - I * Rsep) ** 2)), 1e3 * np.max(a - I * Rsep),
                1e3 * np.sqrt(np.mean((v - I * Rohm) ** 2)))
               for (I, a), (_, v) in zip(ga, gv)]
        tot = np.sqrt(np.mean([r[1] ** 2 for r in per]))
        res.append((R, Rohm, Rsep, tot, per))

    best = min(res, key=lambda r: r[3])
    out = ["# Two-layer anode: calibration against the PyBaMM DFN\n",
           f"PyBaMM {pybamm.__version__}, Chen2020, 25 degC, CC charges at {RATES} C from 10 % SOC.\n",
           "| Rint [mOhm] | fitted Rohm [mOhm] | fitted Rsep [mOhm] | anode-potential RMSE, all rates [mV] |",
           "|---|---|---|---|"]
    for R, Ro, Rs, tot, _ in res:
        mark = " **(chosen)**" if R == best[0] else (" (plain SPM)" if R == 0 else "")
        out.append(f"| {R:g}{mark} | {1e3*Ro:.2f} | {1e3*Rs:.2f} | {tot:.1f} |")
    out += ["", f"Per C-rate with Rint = {best[0]:g} mOhm:", "",
            "| C-rate | anode RMSE [mV] | worst case: model above DFN by [mV] | voltage RMSE [mV] |",
            "|---|---|---|---|"]
    for c, a, amax, v in best[4]:
        out.append(f"| {c:g}C | {a:.1f} | {amax:.1f} | {v:.1f} |")
    (HERE / "two_layer_fit.md").write_text("\n".join(out) + "\n")
    (HERE / "two_layer_fit.json").write_text(json.dumps(
        {"Rint": best[0] / 1e3, "Rohm": best[1], "Rsep": best[2]}, indent=1))
    print("\n".join(out))


if __name__ == "__main__":
    main()
