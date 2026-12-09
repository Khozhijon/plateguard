"""Plot the README figures from results/profiles/*.csv and ai/candidates/*.json.

run_all.m draws the same plots in MATLAB; this script needs only numpy and matplotlib.
"""
from pathlib import Path
import json
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

REPO = Path(__file__).resolve().parents[1]
PROF = REPO / "results" / "profiles"
ORDER = [("cc_cv_0_5c", "CC-CV 0.5C"),
         ("cc_cv_0_59c_matched", "CC-CV 0.59C (matched baseline)"),
         ("cc_cv_1c", "CC-CV 1C"),
         ("cc_cv_2c_naive_fast", "CC-CV 2C (naive fast)"),
         ("mscc_ai_designed", "MSCC, AI-designed"),
         ("mscc_ai_sqp_refinement", "MSCC, AI + SQP refinement"),
         ("plating_aware_governor", "Plating-aware governor")]

for amb in (25, 35):
    fig, ax = plt.subplots(2, 2, figsize=(11, 7.5))
    for slug, label in ORDER:
        f = PROF / f"{slug}_{amb}C.csv"
        if not f.exists():
            continue
        d = np.genfromtxt(f, delimiter=",", names=True)
        t = d["t_s"] / 60
        ax[0, 0].plot(t, d["I_A"] / 5.0, lw=1.4, label=label)
        ax[0, 1].plot(t, d["V"], lw=1.4)
        ax[1, 0].plot(t, 1e3 * d["margin_V"], lw=1.4)
        ax[1, 1].plot(t, d["Tcore_C"], lw=1.4)
    ax[1, 0].axhline(10, ls="--", c="k", lw=0.8); ax[1, 0].axhline(0, ls=":", c="r", lw=1)
    ax[1, 0].set_ylim(-70, 80)
    ax[1, 1].axhline(45, ls="--", c="k", lw=0.8)
    for a, yl in zip(ax.flat, ["Current [C-rate]", "Terminal voltage [V]",
                               "Anode potential vs Li/Li$^+$ [mV]", "Core temperature [°C]"]):
        a.set_xlabel("Time [min]"); a.set_ylabel(yl); a.grid(alpha=0.3)
    ax[0, 0].legend(fontsize=7)
    fig.suptitle(f"Charging 10 → 80 % SOC, coolant {amb} °C (LG M50, calibrated SPM)")
    fig.tight_layout()
    fig.savefig(REPO / "results" / f"fig_protocols_{amb}C.png", dpi=130)
    plt.close(fig)

# AI loop: every candidate of every round
import re
rounds = sorted((REPO / "ai" / "candidates").glob("round*_results.json"),
                key=lambda p: int(re.search(r"round(\d+)_", p.name).group(1)))
fig, (a1, a2) = plt.subplots(2, 1, figsize=(8, 6.2), sharex=True)
for p in rounds:
    k = int(re.search(r"round(\d+)_", p.name).group(1))
    R = json.loads(p.read_text()); R = R if isinstance(R, list) else [R]
    for x in R:
        per = x["perAmbient"]; per = per if isinstance(per, list) else [per]
        m25 = min(q["marginMin_mV"] for q in per)
        col = "tab:green" if x["feasibleAll"] else "tab:red"
        jit = (hash(x["id"]) % 7 - 3) * 0.04
        a1.scatter(k + jit, x["worstTime_min"], c=col, s=28, alpha=0.8)
        a2.scatter(k + jit, m25, c=col, s=28, alpha=0.8)
for a in (a1, a2):
    a.axvline(5.5, color="k", ls="--", lw=0.8); a.grid(alpha=0.3)
a2.axhline(10, color="k", ls=":", lw=0.8)
a2.set_ylim(-40, 25)
a1.set_ylabel("Worst-case 10→80 % time [min]")
a2.set_ylabel("Lowest anode potential [mV]")
a2.set_xlabel("AI design round   (green = meets all limits, red = violates)")
a2.set_xticks(range(1, len(rounds) + 1))
a1.text(6.3, 45.5, "model recalibrated against the DFN replay;\nagent re-designs from round 6", fontsize=8, va="center")
a1.set_title("Generative-AI design loop: 37 candidates (scored in Octave, re-scored in MATLAB)")
fig.tight_layout()
fig.savefig(REPO / "results" / "fig_ai_loop.png", dpi=130)
print("figures written")
