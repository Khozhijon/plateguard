function [dx, y] = spm_cell(x, I, p)
%SPM_CELL Single Particle Model with a two-state thermal model.
%   [dx, y] = spm_cell(x, I, p)
%   x : cell states [cn(1..N); cp(1..N); Tc; Ts]   (2N+2 x 1)
%   I : applied current [A], CHARGING IS POSITIVE
%   p : parameters from cell_params
%   dx: time derivative of x
%   y : outputs [V; SOC; margin; Tc; Ts; Qgen; OCV; eta_n; eta_p]
%       V      terminal voltage [V]
%       SOC    state of charge from mean anode stoichiometry [-]
%       margin anode potential vs Li/Li+ at the anode/separator interface [V];
%              lithium plating is thermodynamically possible when margin < 0
%       Qgen   heat generation [W]
%
%   The particles are discretised with N equal-width spherical finite-volume
%   shells (mass conserving). The plating margin uses a lumped resistance
%   Rsep calibrated against the PyBaMM DFN model (validation/). It is a
%   calibration, not a proven bound: see the limits listed in the README.
%   Works in MATLAB, in a Simulink MATLAB Function block (code generation)
%   and in GNU Octave.

N  = p.N;
cn = x(1:N);
cp = x(N+1:2*N);
Tc = x(2*N+1);
Ts = x(2*N+2);
F  = p.F;

% Temperature-dependent properties (core temperature drives electrochemistry)
fn = arrh(p.n.EaD, Tc, p);
fp = arrh(p.p.EaD, Tc, p);
if ~p.warmCredit            % do not count on faster diffusion in a warm cell
    fn = min(fn, 1);
    fp = min(fp, 1);
end
Dn   = p.n.D * fn;
Dp   = p.p.D * fp;
kn   = p.n.k  * arrh(p.n.Eak, Tc, p);
kp   = p.p.k  * arrh(p.p.Eak, Tc, p);
fr = arrh(-p.EaR, Tc, p);              % resistances fall when warm
if ~p.warmCredit, fr = max(fr, 1); end
Rohm = p.Rohm * fr;
Rsep = p.Rsep * fr;

% Molar flux INTO the particle at its surface [mol/(m^2 s)]
Nn =  I / (p.n.S * F);   % charging: lithium enters graphite
Np = -I / (p.p.S * F);   % charging: lithium leaves NMC

dcn = fv_sphere(cn, Nn, Dn, p.n);
dcp = fv_sphere(cp, Np, Dp, p.p);

% Surface concentration: last shell value + half-cell gradient correction
csn = cn(N) + 0.5 * p.n.dr * Nn / Dn;
csp = cp(N) + 0.5 * p.p.dr * Np / Dp;
sn  = min(max(csn / p.n.cmax, 1e-6), 1 - 1e-6);
sp  = min(max(csp / p.p.cmax, 1e-6), 1 - 1e-6);

% Butler-Volmer (symmetric) overpotentials
j0n = kn * sqrt(p.ce * sn * p.n.cmax * (1 - sn) * p.n.cmax);
j0p = kp * sqrt(p.ce * sp * p.p.cmax * (1 - sp) * p.p.cmax);
VT2 = 2 * p.Rg * Tc / F;
eta_n = -VT2 * asinh((I / p.n.S) / (2 * j0n));   % cathodic in anode while charging
eta_p =  VT2 * asinh((I / p.p.S) / (2 * j0p));   % anodic in cathode while charging

Un = ocp_neg(sn);
Up = ocp_pos(sp);
V  = Up - Un + eta_p - eta_n + I * Rohm;

% Plating margin: anode potential at the anode/separator interface vs Li/Li+
margin = Un + eta_n - I * Rsep;

% Mean stoichiometry -> SOC and open-circuit voltage
snm = sum(cn .* p.n.V) / sum(p.n.V) / p.n.cmax;
spm = sum(cp .* p.p.V) / sum(p.p.V) / p.p.cmax;
SOC = (snm - p.n.sto0) / (p.n.sto100 - p.n.sto0);
OCV = ocp_pos(spm) - ocp_neg(snm);

% Heat: irreversible (overpotential + ohmic) losses
Qgen = I * (V - (Up - Un));
dTc = (Qgen + (Ts - Tc) / p.th.Rc) / p.th.Cc;
dTs = ((p.th.Tamb - Ts) / p.th.Ru - (Ts - Tc) / p.th.Rc) / p.th.Cs;

dx = [dcn; dcp; dTc; dTs];
y  = [V; SOC; margin; Tc; Ts; Qgen; OCV; eta_n; eta_p];
end

function f = arrh(Ea, T, p)
% Arrhenius factor relative to the reference temperature
f = exp(Ea / p.Rg * (1 / p.Tref - 1 / T));
end

function dc = fv_sphere(c, Nin, D, e)
% Finite-volume spherical diffusion with surface influx Nin [mol/(m^2 s)].
N   = numel(c);
Fin = zeros(N + 1, 1);                 % inward-positive flux x face area/(4 pi)
Fin(2:N) = D * (c(2:N) - c(1:N-1)) / e.dr .* e.Af(2:N);   % flux towards the centre
Fin(N+1) = Nin * e.Af(N+1);
% shell i gains from its outer face (i+1) and loses through its inner face (i)
dc = (Fin(2:N+1) - Fin(1:N)) ./ e.V;
end
