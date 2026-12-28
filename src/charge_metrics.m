function m = charge_metrics(r, p, socEnd)
%CHARGE_METRICS Key performance indicators of one simulated charge.
%   tCharge_min   time to reach socEnd [min] (Inf if never reached)
%   TcMax_C       peak core temperature [degC]
%   Vmax          peak terminal voltage [V]
%   marginMin_mV  lowest anode potential vs Li/Li+ [mV] (< 0: plating possible)
%   platingExp    plating exposure: integral of max(0, -margin) [mV*min]
%   tAbove40_min  time with core temperature above 40 degC [min]
%   Ah            charge delivered [Ah]
%   socAtMinMargin, socAtTcMax  SOC where the margin is lowest / core is hottest
t = r.t;
if r.SOC(end) >= socEnd - 1e-4
    m.tCharge_min = t(end) / 60;
else
    m.tCharge_min = Inf;
end
m.TcMax_C      = max(r.TcC);
m.Vmax         = max(r.V);
m.marginMin_mV = 1e3 * min(r.margin);
m.platingExp   = trapz(t, 1e3 * max(0, -r.margin)) / 60;
m.tAbove40_min = trapz(t, double(r.TcC > 40)) / 60;
m.Ah           = trapz(t, r.I) / 3600;
[~, k] = min(r.margin); m.socAtMinMargin = r.SOC(k);   % where plating risk peaks
[~, k] = max(r.TcC);    m.socAtTcMax     = r.SOC(k);   % where the cell is hottest
% Feasible = meets every safety limit. Tolerances only cover solver noise
% (0.5 mV on the anode margin, 0.25 K on temperature, 5 mV on Vmax).
m.feasible = isfinite(m.tCharge_min) && m.Vmax <= p.lim.Vmax + 0.005 && ...
             m.TcMax_C <= p.lim.Tmax - 273.15 + 0.25 && ...
             m.marginMin_mV >= 1e3 * p.lim.margin - 0.5;
end
