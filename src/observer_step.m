function [z, yEst] = observer_step(z, meas, p, dt)
%OBSERVER_STEP One step of the state estimator that feeds the governor.
%   [z, yEst] = observer_step(z, meas, p, dt)
%   A charger cannot measure the anode potential. It measures current, terminal
%   voltage and can (surface) temperature, and runs its own copy of the cell
%   model (nominal parameters p):
%     * thermal states corrected by the measured surface temperature,
%     * a two-state Kalman filter on the measured voltage, estimating
%       ds  an offset of the anode lithiation (wrong start SOC, lost capacity)
%       dR  an offset of the cell resistance (spread, ageing)
%     * an unexplained extra resistance is charged fully to the anode side
%       (cautious: it can only lower the estimated plating margin).
%
%   z    [x_model(2N+2); ds; dR; P11; P12; P22]   see observer_init
%   meas [I_A; V; Tsurf_K]
%   yEst same layout as the output of spm_cell, so charger_law can use it

N  = p.N;
nx = 2 * N + 2;
I  = meas(1); Vm = meas(2); Tsm = meas(3);

x  = z(1:nx);
ds = z(nx+1); dR = z(nx+2);
P  = [z(nx+3), z(nx+4); z(nx+4), z(nx+5)];

% 1. predict with the model, 2. correct temperatures with the sensor
dx = spm_cell(x, I, p);
x  = x + dt * dx;
eT = Tsm - x(2*N+2);
x(2*N+1) = x(2*N+1) + min(1, 0.05 * dt) * eT;
x(2*N+2) = x(2*N+2) + min(1, 0.30 * dt) * eT;

% 3. Kalman filter on [ds; dR] (random walk), measurement = terminal voltage
cap = numel(z) > nx + 5;
if cap
    [z, yEst] = capacity_branch(z, x, ds, dR, P, I, Vm, p, dt);
    return
end
Q  = diag([2e-7, 2e-8]) * dt;     % how fast the offsets may wander
Rv = (0.008)^2;                   % voltage noise + model error [V^2]
P  = P + Q;
[~, y0] = spm_cell(shift(x, ds, p), I, p);
[~, y1] = spm_cell(shift(x, ds + 1e-3, p), I, p);
H  = [(y1(1) - y0(1)) / 1e-3, I];
K  = (P * H') / (H * P * H' + Rv);
innov = Vm - (y0(1) + I * dR);
est = [ds; dR] + K * innov;
ds  = min(max(est(1), -0.08), 0.08);
dR  = min(max(est(2), -0.02), 0.04);
P   = (eye(2) - K * H) * P;
P   = 0.5 * (P + P');

% 4. outputs for the governor
[~, yEst] = spm_cell(shift(x, ds, p), I, p);
yEst(1) = Vm;                                % the voltage loop uses the sensor
yEst(3) = yEst(3) - I * max(dR, 0);          % cautious plating margin
yEst(4) = x(2*N+1);                          % estimated core temperature

z = [x; ds; dR; P(1,1); P(1,2); P(2,2)];
end

function xs = shift(x, ds, p)
% Move lithium between the electrodes: anode stoichiometry + ds (conserving).
N = p.N;
xs = x;
xs(1:N) = x(1:N) + ds * p.n.cmax;
xs(N+1:2*N) = x(N+1:2*N) - ds * p.n.cmax * (p.n.eps * p.n.L) / (p.p.eps * p.p.L);
end

function [z, yEst] = capacity_branch(z, x, ds, dR, P2, I, Vm, p, dt)
% Same filter with a third state g (gain on the anode surface area: lost capacity). Linear diffusion
% means the anode lithium profile moves g times further from its starting value, and the current
% density at the surface is g times larger. Constants equal pr.QcapG and pr.gMax in fleet_sim.
N = p.N; nx = 2 * N + 2;
g = z(nx+6); P13 = z(nx+7); P23 = z(nx+8); P33 = z(nx+9); c0 = z(nx+10);
P = [P2(1,1) P2(1,2) P13; P2(1,2) P2(2,2) P23; P13 P23 P33];
Q = diag([2e-7, 2e-8, 1e-9]) * dt;
Rv = (0.008)^2;
P = P + Q;
pe = p; pe.n.S = p.n.S / g;
[~, y0] = spm_cell(shiftg(x, ds, g, c0, p), I, pe);
[~, y1] = spm_cell(shiftg(x, ds + 1e-3, g, c0, p), I, pe);
pe1 = p; pe1.n.S = p.n.S / (g + 1e-2);
[~, y3] = spm_cell(shiftg(x, ds, g + 1e-2, c0, p), I, pe1);
H  = [(y1(1) - y0(1)) / 1e-3, I, (y3(1) - y0(1)) / 1e-2];
K  = (P * H') / (H * P * H' + Rv);
innov = Vm - (y0(1) + I * dR);
est = [ds; dR; g] + K * innov;
ds = min(max(est(1), -0.08), 0.08);
dR = min(max(est(2), -0.02), 0.04);
g  = min(max(est(3), 1), 1.4);
P  = (eye(3) - K * H) * P;
P  = 0.5 * (P + P');
pe = p; pe.n.S = p.n.S / g;
[~, yEst] = spm_cell(shiftg(x, ds, g, c0, p), I, pe);
yEst(1) = Vm;
yEst(3) = yEst(3) - I * max(dR, 0);
yEst(4) = x(2*N+1);
z = [x; ds; dR; P(1,1); P(1,2); P(2,2); g; P(1,3); P(2,3); P(3,3); c0];
end

function xs = shiftg(x, ds, g, c0, p)
N = p.N;
xs = x;
xs(1:N) = x(1:N) + ds * p.n.cmax + (g - 1) * (x(1:N) - c0);
xs(N+1:2*N) = x(N+1:2*N) - ds * p.n.cmax * (p.n.eps * p.n.L) / (p.p.eps * p.p.L);
end
