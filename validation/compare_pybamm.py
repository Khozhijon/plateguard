"""Cross-check the MATLAB single particle model against PyBaMM (open source).

1. Run `export_cc_profiles([0.5 1 1.5 2 2.5 3])` in MATLAB or Octave first. It writes spm_cc_<c>C.csv
   (isothermal 25 degC, lumped resistances OFF).
2. python compare_pybamm.py

The script simulates the same constant-current charges with PyBaMM's SPMe and DFN
models and the same Chen2020 (LG M50) parameters. It starts from the same
electrode stoichiometries and compares on the charge-throughput axis:
  * terminal voltage
  * anode potential vs Li/Li+ at the anode/separator interface (plating indicator)
It then fits the two lumped resistances of the MATLAB model, Rohm (voltage) and
Rsep (anode potential), to the DFN by least squares. Results go to
pybamm_crosscheck.md and fig_pybamm.png.
"""
from pathlib import Path

import numpy as np
import pybamm

HERE = Path(__file__).resolve().parent
C_RATES = [0.5, 1, 1.5, 2, 2.5, 3]
SOC0, SOC_END = 0.10, 0.80
STO_N = (0.0279, 0.9014)
STO_P = (0.9084, 0.2661)
CMAX_N, CMAX_P = 33133.0, 63104.0
I1C = 5.0  # A


def load_spm(c):
    d = np.genfromtxt(HERE / f"spm_cc_{c:g}C.csv", delimiter=",", names=True)
    ah = d["t_s"] * c * I1C / 3600
    return ah, d["V"], d["anode_V"]


def run_pybamm(model, c):
    pv = pybamm.ParameterValues("Chen2020")
    pv["Initial concentration in negative electrode [mol.m-3]"] = (
        STO_N[0] + SOC0 * (STO_N[1] - STO_N[0])) * CMAX_N
    pv["Initial concentration in positive electrode [mol.m-3]"] = (
        STO_P[0] + SOC0 * (STO_P[1] - STO_P[0])) * CMAX_P
    minutes = (SOC_END - SOC0) * 5.09 / (c * I1C) * 60
    exp = pybamm.Experiment([f"Charge at {c}C for {minutes:.2f} minutes or until 4.25 V"])
    sim = pybamm.Simulation(model, parameter_values=pv, experiment=exp)
    sol = sim.solve()
    t = sol["Time [s]"].entries
    v = sol["Voltage [V]"].entries
    an = sol["Negative electrode surface potential difference at separator interface [V]"].entries
    ah = t * c * I1C / 3600
    return ah, v, an


def main():
    rows, fits_v, fits_a, curves, dyn = [], [], [], {}, []
    for c in C_RATES:
        ah_s, v_s, an_s = load_spm(c)
        I = c * I1C
        for name, model in [("SPMe", pybamm.lithium_ion.SPMe()), ("DFN", pybamm.lithium_ion.DFN())]:
            ah_p, v_p, an_p = run_pybamm(model, c)
            hi = min(ah_s.max(), ah_p.max())
            grid = np.linspace(0.02 * hi, hi, 300)
            vs, ans_ = np.interp(grid, ah_s, v_s), np.interp(grid, ah_s, an_s)
            vp, anp = np.interp(grid, ah_p, v_p), np.interp(grid, ah_p, an_p)
            curves[(c, name)] = (grid, vp, anp)
            if name == "DFN":
                fits_v.append((I, vp - vs))      # = I * Rohm
                fits_a.append((I, ans_ - anp))   # = I * Rsep
                curves[(c, "SPM")] = (grid, vs, ans_)
                dyn.append((I, grid * 3600 / I, vp - vs, ans_ - anp))
            rows.append((c, name, 1e3 * np.sqrt(np.mean((vp - vs) ** 2)),
                         1e3 * np.sqrt(np.mean((anp - ans_) ** 2))))

    # Least-squares lumped resistances (one value for all C-rates)
    num_v = sum(I * d.sum() for I, d in fits_v); den = sum(I * I * d.size for I, d in fits_v)
    num_a = sum(I * d.sum() for I, d in fits_a)
    Rohm, Rsep = num_v / den, num_a / den
    after = []
    for (I, dv), (_, da) in zip(fits_v, fits_a):
        after.append((I / I1C, 1e3 * np.sqrt(np.mean((dv - I * Rohm) ** 2)),
                      1e3 * np.sqrt(np.mean((da - I * Rsep) ** 2))))

    # Dynamic fit: static resistances + one electrolyte-polarisation state
    #   dV   = I*Rohm + gV * ve(t),   dAn = I*Rsep + ve(t),   ve = I*Re*(1 - exp(-t/tau))
    from scipy.optimize import least_squares

    def resid(q):
        Ro, Rs, Re, tau, gV = q
        out = []
        for I, t, dv, da in dyn:
            ve = I * Re * (1 - np.exp(-t / tau))
            out.append(dv - (I * Ro + gV * ve))
            out.append(da - (I * Rs + ve))
        return np.concatenate(out)

    fit = least_squares(resid, [Rohm, Rsep, 0.003, 300.0, 1.0],
                        bounds=([0, 0, 0, 10, 0], [0.05, 0.05, 0.05, 5000, 3]))
    Ro, Rs, Re, tau, gV = fit.x
    after_dyn = []
    for I, t, dv, da in dyn:
        ve = I * Re * (1 - np.exp(-t / tau))
        after_dyn.append((I / I1C, 1e3 * np.sqrt(np.mean((dv - I * Ro - gV * ve) ** 2)),
                          1e3 * np.sqrt(np.mean((da - I * Rs - ve) ** 2)),
                          1e3 * np.max(np.abs(da - I * Rs - ve))))
    dynfit = dict(Rohm=Ro, Rsep=Rs, Re=Re, tau=tau, gV=gV)

    with open(HERE / "pybamm_crosscheck.md", "w") as f:
        f.write(f"# PyBaMM cross-check (PyBaMM {pybamm.__version__}, Chen2020 parameters, 25 degC, isothermal)\n\n")
        f.write("RMS difference between the MATLAB SPM (lumped resistances off) and PyBaMM:\n\n")
        f.write("| C-rate | PyBaMM model | Voltage RMSE [mV] | Anode potential RMSE [mV] |\n|---|---|---|---|\n")
        for c, n, ev, ea in rows:
            f.write(f"| {c:g}C | {n} | {ev:.1f} | {ea:.1f} |\n")
        f.write(f"\nLeast-squares fit to the DFN: **Rohm = {1e3*Rohm:.2f} mOhm**, **Rsep = {1e3*Rsep:.2f} mOhm**.\n\n")
        f.write("Remaining RMS difference to the DFN with these two values:\n\n")
        f.write("| C-rate | Voltage RMSE [mV] | Anode potential RMSE [mV] |\n|---|---|---|\n")
        for c, ev, ea in after:
            f.write(f"| {c:g}C | {ev:.1f} | {ea:.1f} |\n")
        f.write("\n## Tried and NOT used: an extra electrolyte-polarisation state\n\n"
                "It adds a state and three parameters. On constant current it helps at 2.5-3C but is worse at 0.5-1C, "
                "and no replay of it on the designed dynamic profiles is kept here. "
                "The final model keeps the static Rohm and a conservative Rsep instead.\n\n")
        f.write(f"Fit: Rohm = {1e3*Ro:.2f} mOhm, Rsep = {1e3*Rs:.2f} mOhm, Re = {1e3*Re:.2f} mOhm, "
                f"tau_e = {tau:.0f} s, gV = {gV:.2f}.\n\n")
        f.write("| C-rate | Voltage RMSE [mV] | Anode potential RMSE [mV] | Anode potential max error [mV] |\n|---|---|---|---|\n")
        for c, ev, ea, em in after_dyn:
            f.write(f"| {c:g}C | {ev:.1f} | {ea:.1f} | {em:.1f} |\n")
    print(open(HERE / "pybamm_crosscheck.md").read())

    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
        fig, ax = plt.subplots(1, 2, figsize=(11, 4.2))
        for c in C_RATES:
            for name, ls in [("SPM", "-"), ("SPMe", "--"), ("DFN", ":")]:
                g, v, an = curves[(c, name)]
                I = c * I1C
                shift_v = I * Rohm if name == "SPM" else 0
                shift_a = -I * Rsep if name == "SPM" else 0
                lab = "MATLAB SPM" if name == "SPM" else f"PyBaMM {name}"
                ax[0].plot(g, v + shift_v, ls, label=f"{c:g}C {lab}")
                ax[1].plot(g, 1e3 * (an + shift_a), ls, label=f"{c:g}C {lab}")
        ax[0].set_xlabel("Charge throughput [Ah]"); ax[0].set_ylabel("Voltage [V]")
        ax[1].set_xlabel("Charge throughput [Ah]"); ax[1].set_ylabel("Anode potential vs Li/Li+ [mV]")
        ax[1].axhline(0, color="r", lw=0.8)
        ax[0].legend(fontsize=7, ncol=3)
        fig.suptitle("MATLAB SPM (Rohm, Rsep fitted) vs PyBaMM SPMe / DFN, LG M50, 25 degC")
        fig.tight_layout()
        fig.savefig(HERE / "fig_pybamm.png", dpi=130)
    except ImportError:
        print("matplotlib not installed: skipped the figure")


if __name__ == "__main__":
    main()
