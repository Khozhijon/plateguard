function [dI, terms] = charger_law(I, y, pr, p)
%CHARGER_LAW Plating-aware charging governor (one integrator, min-select).
%   dI = min( kr*(Ilim(SOC) - I),            % follow the current schedule
%             kV*(Vmax   - V)       or BIG,  % voltage limit  (CV phase)
%             kT*(Tmax - boT - Tcore)  or BIG,  % temperature limit
%             kP*(margin - margin_min - boP - boF*R*I) or BIG ) % plating limit
%   (boT, boP: small set-point back-offs that absorb the tracking error)
%   boF*R*I: R is the anode-side resistance of the model at the present
%   temperature. Errors in it (and in diffusion and kinetics) move the true
%   anode potential in proportion to the current, so the safety distance
%   against them should shrink as the current falls.
%
%   Because there is only one integrator there is no controller wind-up, and
%   the active limit is held with zero steady-state error (integral action).
%   Classic CC-CV is the special case: Ilim = 1C, only the voltage limit on.
%
%   pr : protocol struct, see make_protocol
%   y  : outputs of spm_cell [V; SOC; margin; Tc; ...]
%   The Simulink model implements this law with native Gain / Sum / MinMax /
%   Integrator blocks (see build_fastcharge_model.m).

BIG = 1e3;
V = y(1); SOC = y(2); margin = y(3); Tc = y(4);

Ilim = schedule_current(SOC, pr) * p.C1;
Ilim = min(Ilim, p.lim.Imax);

fr = exp(p.EaR / p.Rg * (1 / Tc - 1 / p.Tref));   % resistance falls when warm
if ~p.warmCredit, fr = max(fr, 1); end
boI = pr.boF * p.Rsep * fr * I;                   % current-proportional back-off [V]

terms = [ pr.kr * (Ilim - I); ...
          pr.kV * (p.lim.Vmax - V)        + (1 - pr.enV) * BIG; ...
          pr.kT * (p.lim.Tmax - pr.boT - Tc)          + (1 - pr.enT) * BIG; ...
          pr.kP * (margin - p.lim.margin - pr.boP - boI) + (1 - pr.enP) * BIG ];
dI = min(terms);
end
