"""Grey-box correction of the SPM plating indicator, fitted to the PyBaMM DFN.

Why: replaying the final protocols in the DFN (dfn_replay.md, first version)
showed that a constant Rsep underestimates the plating risk around 45-65 % SOC.
There the graphite OCP moves between staging plateaus, and the DFN's uneven
reaction across the electrode thickness pulls the separator-side potential down
more than a single mean particle can show.

Model: anode potential at separator = SPM(mean particle) - I * Rsep(SOC),
with Rsep(SOC) piecewise linear on breakpoints 0.1, 0.2, ..., 0.8.
Fitted by non-negative least squares on constant-current charges at
0.5, 1, 1.5, 2, 2.5 and 3C (run `export_cc_profiles([0.5 1 1.5 2 2.5 3])` first).
The terminal-voltage resistance Rohm stays a single constant.

Writes rsep_soc_fit.md and rsep_soc_fit.json (values for src/cell_params.m).
"""
from pathlib import Path
import json
import numpy as np
from scipy.optimize import nnls
import pybamm
from compare_pybamm import run_pybamm, I1C

HERE = Path(__file__).resolve().parent
RATES = [0.5, 1, 1.5, 2, 2.5, 3]
BP = np.round(np.arange(0.1, 0.81, 0.1), 2)
Q = 5.0904  # usable capacity of the model [Ah] (cell_params: p.Q_Ah)


def hat(soc):
    """Piecewise-linear interpolation basis on BP (clipped at the ends)."""
    s = np.clip(soc, BP[0], BP[-1])
    B = np.zeros((s.size, BP.size))
    for j in range(BP.size):
        if j > 0:
            m = (s >= BP[j - 1]) & (s <= BP[j])
            B[m, j] = (s[m] - BP[j - 1]) / (BP[j] - BP[j - 1])
        if j < BP.size - 1:
            m = (s >= BP[j]) & (s < BP[j + 1])
            B[m, j] = (BP[j + 1] - s[m]) / (BP[j + 1] - BP[j])
    return B


def main():
    data = []
    for c in RATES:
        d = np.genfromtxt(HERE / f"spm_cc_{c:g}C.csv", delimiter=",", names=True)
        ah_s = d["t_s"] * c * I1C / 3600
        ah_p, v_p, an_p = run_pybamm(pybamm.lithium_ion.DFN(), c)
        hi = min(ah_s.max(), ah_p.max())
        g = np.linspace(0.02 * hi, hi, 250)
        soc = 0.1 + g / Q
        I = c * I1C
        ga = np.interp(g, ah_s, d["anode_V"]) - np.interp(g, ah_p, an_p)   # = I*Rsep(SOC)
        gv = np.interp(g, ah_p, v_p) - np.interp(g, ah_s, d["V"])           # = I*Rohm
        data.append((c, I, soc, ga, gv))

    A = np.vstack([I * hat(s) for _, I, s, _, _ in data])
    b = np.concatenate([ga for *_, ga, _ in data])
    w, _ = nnls(A, b)
    Rohm = sum(I * gv.sum() for _, I, _, _, gv in data) / sum(I * I * gv.size for _, I, _, _, gv in data)

    lines = ["# Rsep(SOC) fitted to the PyBaMM DFN\n",
             f"PyBaMM {pybamm.__version__}, Chen2020, 25 degC, CC charges at {RATES} C from 10 % SOC.\n",
             f"Rohm (constant) = {1e3*Rohm:.2f} mOhm\n",
             "| SOC | " + " | ".join(f"{s:.1f}" for s in BP) + " |",
             "|---|" + "---|" * BP.size,
             "| Rsep [mOhm] | " + " | ".join(f"{1e3*x:.2f}" for x in w) + " |\n",
             "| C-rate | SOC range | anode RMSE, constant Rsep 9 mOhm [mV] | anode RMSE, Rsep(SOC) [mV] | worst case: SPM above DFN by [mV] |",
             "|---|---|---|---|---|"]
    for c, I, s, ga, gv in data:
        r_const = ga - I * 0.009
        r_soc = ga - I * hat(s) @ w
        lines.append(f"| {c:g}C | {s.min():.2f}-{s.max():.2f} | {1e3*np.sqrt(np.mean(r_const**2)):.1f} | "
                     f"{1e3*np.sqrt(np.mean(r_soc**2)):.1f} | {1e3*r_soc.max():.1f} |")
    (HERE / "rsep_soc_fit.md").write_text("\n".join(lines) + "\n")
    (HERE / "rsep_soc_fit.json").write_text(json.dumps(
        {"Rohm": Rohm, "RsepBreak": BP.tolist(), "RsepTable": w.tolist()}, indent=1))
    print("\n".join(lines))


if __name__ == "__main__":
    main()
