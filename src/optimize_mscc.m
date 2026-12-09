function [best, hist] = optimize_mscc(socBreak, c0, ambients, maxIter)
%OPTIMIZE_MSCC Refine multi-stage CC currents with constrained optimisation.
%   [best, hist] = optimize_mscc(socBreak, c0)
%   [best, hist] = optimize_mscc(socBreak, c0, [25 35], 15)
%
%   Decision variables: stage currents cRate (C-rate); SOC breakpoints fixed.
%   Objective:   worst-case (over ambients) time from 10 % to 80 % SOC.
%   Constraints: at every ambient, core temperature <= Tmax and anode
%                potential >= margin limit (the CV taper keeps V <= 4.2 V).
%   Uses fmincon (Optimization Toolbox, included in MATLAB Online basic);
%   falls back to sqp when run in GNU Octave.

if nargin < 3 || isempty(ambients), ambients = [25 35]; end
if nargin < 4 || isempty(maxIter),  maxIter = 15; end
socBreak = socBreak(:)'; c0 = c0(:)';
lb = 0.2 * ones(size(c0));
ub = 3.0 * ones(size(c0));
mscc_eval([], [], [], 'reset');
ev = @(c) mscc_eval(c, socBreak, ambients);

if exist('OCTAVE_VERSION', 'builtin')
    % GNU Octave sqp: inequality constraints as h(x) >= 0
    % (finite-difference gradients with a 0.01 C step, like fmincon below,
    % because the ODE solver adds noise far below sqp's default step)
    phi = @(c) ev(c') * [1; 0; 0];
    h   = @(c) -(ev(c') * [0 0; 1 0; 0 1])';
    c = sqp(c0(:), {phi, @(c) fd_grad(phi, c)'}, [], {h, @(c) fd_grad(h, c)}, ...
            lb(:), ub(:), maxIter);
    c = c(:)';
else
    obj = @(c) ev(c) * [1; 0; 0];
    opts = optimoptions('fmincon', 'Algorithm', 'sqp', 'Display', 'iter', ...
        'MaxIterations', maxIter, 'FiniteDifferenceStepSize', 1e-2, ...
        'ConstraintTolerance', 0.05, 'StepTolerance', 1e-4);
    c = fmincon(obj, c0, [], [], [], [], lb, ub, @(c) nonlcon(c, ev), opts);
end

out = ev(c);
% The limits are minima/maxima over the whole charge, so they are not smooth
% in c and the solver can stop slightly outside them. Report the fastest
% evaluated protocol that meets every limit (same tolerances as charge_metrics).
H = mscc_eval([], [], [], 'history');
n = numel(c);
ok = H(:, n+2) <= 0.25 & H(:, n+3) <= 0.5;
if any(ok)
    H = H(ok, :);
    [~, k] = min(H(:, n+1));
    c = H(k, 1:n);
    out = H(k, n+1:n+3);
end
best.socBreak      = socBreak;
best.cRate         = c;
best.worstTime_min = out(1);
best.dTmax_K       = out(2);
best.dMargin_mV    = out(3);
best.feasible      = out(2) <= 0.25 && out(3) <= 0.5;
hist = mscc_eval([], [], [], 'history');
end

function [cin, ceq] = nonlcon(c, ev)
out = ev(c);
cin = out(2:3);   % temperature excess [K], margin shortfall [mV]; both <= 0
ceq = [];
end

function G = fd_grad(fun, c)
% Forward-difference Jacobian (rows = outputs) with step 0.01
f0 = fun(c); G = zeros(numel(f0), numel(c));
for j = 1:numel(c)
    cj = c; cj(j) = cj(j) + 1e-2;
    G(:, j) = (fun(cj) - f0) / 1e-2;
end
end
