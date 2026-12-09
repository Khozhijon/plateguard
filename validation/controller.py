"""The sensors-only charger in Python, for closed-loop tests against PyBaMM.

Line-by-line copy of src/spm_cell.m, src/observer_step.m and src/charger_law.m
with the 1 s gains of src/sampled_gains.m. check_port.py compares it with
numbers computed by the .m files.
"""
import numpy as np

F, Rg, Tref, N = 96485.33212, 8.314462618, 298.15, 10


def cell(Tamb_C=25.0):
    """Nominal parameters of src/cell_params.m (LG M50)."""
    A = 0.065 * 1.58
    p = dict(A=A, ce=1000.0, Rohm=0.01448, Rsep=0.01400, EaR=1.5e4, Cc=62.0, Cs=6.0, Rc=1.9, Ru=6.0,
             Tamb=273.15 + Tamb_C, C1=5.0, Vmax=4.2, Tmax=318.15, margin=0.010, Imax=15.0,
             n=dict(L=85.2e-6, R=5.86e-6, eps=0.75, cmax=33133.0, D=3.3e-14, k=6.48e-7,
                    sto0=0.0279, sto100=0.9014, EaD=3.0e4, Eak=3.5e4),
             p=dict(L=75.6e-6, R=5.22e-6, eps=0.665, cmax=63104.0, D=4.0e-15, k=3.42e-6,
                    sto0=0.9084, sto100=0.2661, EaD=2.5e4, Eak=1.78e4))
    for s in "np":
        e = p[s]
        e["dr"] = e["R"] / N
        rf = np.arange(N + 1) * e["dr"]
        e["V"] = (rf[1:] ** 3 - rf[:-1] ** 3) / 3
        e["Af"] = rf ** 2
        e["S"] = 3 * e["eps"] / e["R"] * e["L"] * A
    n = p["n"]
    p["Q_Ah"] = n["eps"] * n["L"] * A * n["cmax"] * F * (n["sto100"] - n["sto0"]) / 3600
    return p


def ocp_neg(s):
    return (1.9793 * np.exp(-39.3631 * s) + 0.2482 - 0.0909 * np.tanh(29.8538 * (s - 0.1234))
            - 0.04478 * np.tanh(14.9159 * (s - 0.2769)) - 0.0205 * np.tanh(30.4444 * (s - 0.6103)))


def ocp_pos(s):
    return (-0.8090 * s + 4.4875 - 0.0428 * np.tanh(18.5138 * (s - 0.5542))
            - 17.7326 * np.tanh(15.7890 * (s - 0.3117)) + 17.5842 * np.tanh(15.9308 * (s - 0.3120)))


def arrh(Ea, T):
    return np.exp(Ea / Rg * (1 / Tref - 1 / T))


def _diffuse(c, Nin, D, e):
    flux = np.zeros(N + 1)
    flux[1:N] = D * (c[1:] - c[:-1]) / e["dr"] * e["Af"][1:N]
    flux[N] = Nin * e["Af"][N]
    return (flux[1:] - flux[:-1]) / e["V"]


def spm(x, I, p, rates=True):
    """x = [cn(10), cp(10), Tc, Ts]; I > 0 charges. Returns (dx, outputs)."""
    n, q = p["n"], p["p"]
    cn, cp, Tc, Ts = x[:N], x[N:2 * N], x[2 * N], x[2 * N + 1]
    Dn = n["D"] * arrh(n["EaD"], Tc)
    Dp = q["D"] * arrh(q["EaD"], Tc)
    fr = arrh(-p["EaR"], Tc)
    Nn, Np = I / (n["S"] * F), -I / (q["S"] * F)
    sn = min(max((cn[-1] + 0.5 * n["dr"] * Nn / Dn) / n["cmax"], 1e-6), 1 - 1e-6)
    sp = min(max((cp[-1] + 0.5 * q["dr"] * Np / Dp) / q["cmax"], 1e-6), 1 - 1e-6)
    j0n = n["k"] * arrh(n["Eak"], Tc) * np.sqrt(p["ce"] * sn * n["cmax"] * (1 - sn) * n["cmax"])
    j0p = q["k"] * arrh(q["Eak"], Tc) * np.sqrt(p["ce"] * sp * q["cmax"] * (1 - sp) * q["cmax"])
    VT2 = 2 * Rg * Tc / F
    eta_n = -VT2 * np.arcsinh((I / n["S"]) / (2 * j0n))
    eta_p = VT2 * np.arcsinh((I / q["S"]) / (2 * j0p))
    Un, Up = ocp_neg(sn), ocp_pos(sp)
    V = Up - Un + eta_p - eta_n + I * p["Rohm"] * fr
    y = dict(V=V, margin=Un + eta_n - I * p["Rsep"] * fr, Tc=Tc, Ts=Ts)
    if not rates:
        return None, y
    heat = I * (V - (Up - Un))
    dTc = (heat + (Ts - Tc) / p["Rc"]) / p["Cc"]
    dTs = ((p["Tamb"] - Ts) / p["Ru"] - (Ts - Tc) / p["Rc"]) / p["Cs"]
    dx = np.concatenate([_diffuse(cn, Nn, Dn, n), _diffuse(cp, Np, Dp, q), [dTc, dTs]])
    return dx, y


class Charger:
    """Estimator + plating-aware governor, one call per second.

    back-off = bo_V + bo_frac * (modelled interface resistance) * current
    table    = (soc_breaks, c_rates) turns it into a fixed-table charger
               (coulomb counting and a 4.2 V limit, no plating feedback).
    """

    def __init__(self, p, bo_V=0.009, bo_frac=0.35, soc0=0.10, table=None):
        self.p, self.bo_V, self.bo_frac, self.table = p, bo_V, bo_frac, table
        n, q = p["n"], p["p"]
        sn = n["sto0"] + soc0 * (n["sto100"] - n["sto0"])
        sp = q["sto0"] + soc0 * (q["sto100"] - q["sto0"])
        self.x = np.concatenate([sn * n["cmax"] * np.ones(N), sp * q["cmax"] * np.ones(N),
                                 [p["Tamb"], p["Tamb"]]])
        self.d = np.zeros(2)                       # [anode lithium offset, extra resistance]
        self.P = np.diag([0.03 ** 2, 0.005 ** 2])
        self.I = 0.0

    def _shifted(self, ds):
        n, q = self.p["n"], self.p["p"]
        x = self.x.copy()
        x[:N] += ds * n["cmax"]
        x[N:2 * N] -= ds * n["cmax"] * (n["eps"] * n["L"]) / (q["eps"] * q["L"])
        return x

    def _soc(self, x):
        n = self.p["n"]
        mean = x[:N] @ n["V"] / n["V"].sum() / n["cmax"]
        return (mean - n["sto0"]) / (n["sto100"] - n["sto0"])

    def step(self, I_meas, V_meas, Ts_meas):
        """Measurements in, next current [A] out."""
        p = self.p
        dx, _ = spm(self.x, I_meas, p)
        self.x = self.x + dx
        if self.table is None:
            eT = Ts_meas - self.x[2 * N + 1]
            self.x[2 * N] += 0.05 * eT
            self.x[2 * N + 1] += 0.30 * eT
            P = self.P + np.diag([2e-7, 2e-8])
            ds, dR = self.d
            y0 = spm(self._shifted(ds), I_meas, p, False)[1]
            y1 = spm(self._shifted(ds + 1e-3), I_meas, p, False)[1]
            H = np.array([(y1["V"] - y0["V"]) / 1e-3, I_meas])
            K = P @ H / (H @ P @ H + 0.008 ** 2)
            ds, dR = self.d + K * (V_meas - (y0["V"] + I_meas * dR))
            self.d = np.array([min(max(ds, -0.08), 0.08), min(max(dR, -0.02), 0.04)])
            P = (np.eye(2) - np.outer(K, H)) @ P
            self.P = 0.5 * (P + P.T)
            y = spm(self._shifted(self.d[0]), I_meas, p, False)[1]
            margin = y["margin"] - I_meas * max(self.d[1], 0.0)
            Tc = self.x[2 * N]
            R = p["Rsep"] * arrh(-p["EaR"], Tc)
            dI = min(0.02 * (min(3 * p["C1"], p["Imax"]) - self.I),
                     10.0 * (p["Vmax"] - V_meas),
                     1.0 * (p["Tmax"] - 0.7 - Tc),
                     10.0 * (margin - p["margin"] - self.bo_V - self.bo_frac * R * self.I))
        else:
            breaks, rates = self.table
            k = max(np.searchsorted(breaks, self._soc(self.x), side="right") - 1, 0)
            dI = min(0.02 * (min(rates[k] * p["C1"], p["Imax"]) - self.I), 10.0 * (p["Vmax"] - V_meas))
        self.I = max(0.0, self.I + dI)
        return self.I
