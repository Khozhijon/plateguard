function r = sim_charge(pr, p, soc0, socEnd, tMax)
%SIM_CHARGE Simulate a charge with protocol pr (MATLAB / Octave ODE path).
%   r = sim_charge(pr, p)                       10 % -> 80 % SOC, max 2 h
%   r = sim_charge(pr, p, soc0, socEnd, tMax)
%   Returns a struct with time series (t, I, V, SOC, margin, TcC, TsC) and
%   metrics (see charge_metrics). The Simulink model gives the same answer;
%   this path is used by the optimiser and the AI design loop because it is
%   fast to call many times.

if nargin < 3 || isempty(soc0),   soc0 = 0.10; end
if nargin < 4 || isempty(socEnd), socEnd = 0.80; end
if nargin < 5 || isempty(tMax),   tMax = 7200; end

x0  = init_state(p, soc0);
absTol = [1e-2 * ones(2 * p.N, 1); 1e-4; 1e-4; 1e-5];   % per-state scale
opt = odeset('RelTol', 1e-5, 'AbsTol', absTol, 'MaxStep', 5, ...
             'Events', @(t, x) charge_events(t, x, pr, p, socEnd));
if exist('OCTAVE_VERSION', 'builtin')
    solver = @ode45;     % Octave's ode15s (SUNDIALS IDA) dislikes the min-select switching
else
    solver = @ode15s;
end
[t, X] = solver(@(t, x) rhs(t, x, pr, p), [0 tMax], x0, opt);

n = numel(t);
Y = zeros(n, 9);
for k = 1:n
    [~, yk] = spm_cell(X(k, 1:p.nx-1)', X(k, p.idx.I), p);
    Y(k, :) = yk';
end
r.name   = pr.name;
r.pr     = pr;
r.t      = t;
r.I      = X(:, p.idx.I);
r.V      = Y(:, 1);
r.SOC    = Y(:, 2);
r.margin = Y(:, 3);
r.TcC    = Y(:, 4) - 273.15;
r.TsC    = Y(:, 5) - 273.15;
r.Qgen   = Y(:, 6);
r.m      = charge_metrics(r, p, socEnd);
end

function dx = rhs(~, x, pr, p)
I = x(p.idx.I);
[dxc, y] = spm_cell(x(1:p.nx-1), I, p);
dI = charger_law(I, y, pr, p);
dx = [dxc; dI];
end

function [value, isterminal, direction] = charge_events(t, x, pr, p, socEnd)
I = x(p.idx.I);
[~, y] = spm_cell(x(1:p.nx-1), I, p);
value = [y(2) - socEnd; ...                         % target SOC reached
         I - 0.05 * p.C1 + 1e3 * double(t < 60)];   % current collapsed (stalled)
isterminal = [1; 1];
direction  = [1; -1];
end
