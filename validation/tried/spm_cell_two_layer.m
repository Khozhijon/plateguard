function [dx, y] = spm_cell_two_layer(x, I, p)
%SPM_CELL Two-layer-anode single particle model with a two-state thermal model.
%   [dx, y] = spm_cell(x, I, p)
%   x : cell states [cns(1..N); cnc(1..N); cp(1..N); Tc; Ts]   (3N+2 x 1)
%       cns / cnc : anode particle near the separator / near the current collector
%       cp        : cathode particle
%   I : applied current [A], CHARGING IS POSITIVE
%   p : parameters from cell_params
%   dx: time derivative of x
%   y : outputs [V; SOC; margin; Tc; Ts; Qgen; OCV; eta_s; i_s]
%       V      terminal voltage [V]
%       SOC    state of charge from the mean anode stoichiometry [-]
%       margin anode potential vs Li/Li+ at the anode/separator interface [V];
%              lithium plating is thermodynamically possible when margin < 0
%       Qgen   heat generation [W]
%       eta_s  overpotential of the separator-side anode layer [V]
%       i_s    part of the current taken by the separator-side layer [A]
%
%   Why two anode layers: a single mean particle cannot see that, during fast
%   charging, the anode half next to the separator takes more current and
%   fills up first. That is exactly where plating starts. The DFN replay in
%   validation/ showed the plain SPM was up to 40 mV too optimistic because of
%   this. Here the current splits between the two layers so that both see the
%   same solid potential; the electrolyte resistance Rint between the layer
%   centres makes the separator side work harder.
%   (Newton's step neglects the small dU/di surface term; 6 steps reach
%   ~1e-9 A, checked in tests/run_tests.m.)
%
%   The particles are discretised with N equal-width spherical finite-volume
%   shells (mass conserving). Works in MATLAB, in a Simulink MATLAB Function
%   block (code generation) and in GNU Octave.

N   = p.N;
cns = x(1:N);
cnc = x(N+1:2*N);
cp  = x(2*N+1:3*N);
Tc  = x(3*N+1);
Ts  = x(3*N+2);
F   = p.F;

% Temperature-dependent properties (core temperature drives electrochemistry)
Dn   = p.n.D  * arrh(p.n.EaD, Tc, p);
Dp   = p.p.D  * arrh(p.p.EaD, Tc, p);
kn   = p.n.k  * arrh(p.n.Eak, Tc, p);
kp   = p.p.k  * arrh(p.p.Eak, Tc, p);
Rohm = p.Rohm * arrh(-p.EaR, Tc, p);   % resistances fall when warm
Rsep = p.Rsep * arrh(-p.EaR, Tc, p);
Rint = p.Rint * arrh(-p.EaR, Tc, p);
VT2  = 2 * p.Rg * Tc / F;
Sh   = p.n.S / 2;                        % active surface of one anode layer [m^2]

% ---- current split between the two anode layers (Newton, fixed 6 steps) ----
% f(i_s) = phi_c(I - i_s) - phi_s(i_s) - (I - i_s) * Rint = 0,  phi = U + eta
% f is monotone in i_s, so Newton from the even split converges in a few steps.
is = 0.5 * I;
for it = 1:6
    [phs, ~, gs] = anode_layer(cns, is,     Dn, kn, Sh, p, VT2);
    [phc, ~, gc] = anode_layer(cnc, I - is, Dn, kn, Sh, p, VT2);
    f  = phc - phs - (I - is) * Rint;
    df = -gc - gs + Rint;                % > 0 (gs, gc < 0)
    is = is - f / df;
end
[phi_s, eta_s] = anode_layer(cns, is, Dn, kn, Sh, p, VT2);

% ---- particle diffusion ----
dcns = fv_sphere(cns, is       / (Sh * F), Dn, p.n);
dcnc = fv_sphere(cnc, (I - is) / (Sh * F), Dn, p.n);
Np   = -I / (p.p.S * F);                 % charging: lithium leaves NMC
dcp  = fv_sphere(cp, Np, Dp, p.p);

% ---- cathode ----
csp   = cp(N) + 0.5 * p.p.dr * Np / Dp;
sp    = min(max(csp / p.p.cmax, 1e-6), 1 - 1e-6);
j0p   = kp * sqrt(p.ce * sp * p.p.cmax * (1 - sp) * p.p.cmax);
eta_p = VT2 * asinh((I / p.p.S) / (2 * j0p));    % anodic in cathode while charging
Up    = ocp_pos(sp);

% ---- terminal voltage and plating margin ----
V      = Up + eta_p - phi_s + I * Rohm;
margin = phi_s - I * Rsep;   % anode potential at the separator interface

% ---- mean stoichiometry -> SOC and open-circuit voltage ----
vw  = p.n.V / sum(p.n.V);
snm = 0.5 * (sum(cns .* vw) + sum(cnc .* vw)) / p.n.cmax;
spm = sum(cp .* p.p.V) / sum(p.p.V) / p.p.cmax;
SOC = (snm - p.n.sto0) / (p.n.sto100 - p.n.sto0);
OCV = ocp_pos(spm) - ocp_neg(snm);

% ---- heat: all irreversible losses (kinetic, ohmic, concentration) ----
Qgen = I * (V - OCV);
dTc  = (Qgen + (Ts - Tc) / p.th.Rc) / p.th.Cc;
dTs  = ((p.th.Tamb - Ts) / p.th.Ru - (Ts - Tc) / p.th.Rc) / p.th.Cs;

dx = [dcns; dcnc; dcp; dTc; dTs];
y  = [V; SOC; margin; Tc; Ts; Qgen; OCV; eta_s; is];
end

function [phi, eta, g] = anode_layer(c, i, D, k, Sh, p, VT2)
% Potential of one anode layer vs Li/Li+ (U + eta) when it takes current i [A];
% g = d(eta)/d(i), used by the Newton step
Nin = i / (Sh * p.F);
cs  = c(end) + 0.5 * p.n.dr * Nin / D;
s   = min(max(cs / p.n.cmax, 1e-6), 1 - 1e-6);
j0  = k * sqrt(p.ce * s * p.n.cmax * (1 - s) * p.n.cmax);
a   = 1 / (2 * j0 * Sh);
eta = -VT2 * asinh(i * a);                       % cathodic in anode while charging
g   = -VT2 * a / sqrt(1 + (i * a)^2);
phi = ocp_neg(s) + eta;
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
