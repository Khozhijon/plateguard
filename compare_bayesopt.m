function S = compare_bayesopt(task, seeds, budgetFactor)
%COMPARE_BAYESOPT The design agent's task, given to Bayesian optimisation.
%   S = compare_bayesopt('warm')        25 and 35 degC, 37 candidates
%   S = compare_bayesopt('cold')        10 degC, 24 candidates
%   S = compare_bayesopt(task, seeds, budgetFactor)    defaults 1:3 and 1
%   Same simulator, same limits and, with budgetFactor 1, the same number of
%   candidates as the agent. The optimiser also gets a piece of physics for
%   free: the stage currents can only fall (c(k) = c(k-1) * ratio). Without it,
%   searching six free currents found no protocol that finished the charge.
%   Needs Statistics and Machine Learning Toolbox (bayesopt).

if nargin < 1, task = 'warm'; end
if nargin < 2 || isempty(seeds), seeds = 1:3; end
if nargin < 3, budgetFactor = 1; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
switch task
    case 'warm', temps = [25 35]; budget = 37;
    case 'cold', temps = 10;      budget = 24;
    otherwise,   error('compare_bayesopt:task', 'task is ''warm'' or ''cold''.');
end
budget = budget * budgetFactor;

vars = optimizableVariable('c1', [0.2 3], 'Transform', 'log');
for k = 2:6
    vars = [vars, optimizableVariable(sprintf('r%d', k), [0.4 1])]; %#ok<AGROW>
end
for k = 1:5
    vars = [vars, optimizableVariable(sprintf('w%d', k), [0.05 0.6])]; %#ok<AGROW>
end

S = struct('seed', {}, 'best_min', {}, 'nFeasible', {});
for seed = seeds
    rng(seed);
    res = bayesopt(@(x) score(x, temps), vars, 'MaxObjectiveEvaluations', budget, ...
        'NumCoupledConstraints', 2, 'IsObjectiveDeterministic', true, ...
        'AcquisitionFunctionName', 'expected-improvement-plus', ...
        'Verbose', 0, 'PlotFcn', []);
    ok = all(res.ConstraintsTrace <= 0, 2);
    best = min([res.ObjectiveTrace(ok); Inf]);
    if best >= 360, best = Inf; end          % never finished the charge
    S(end+1) = struct('seed', seed, 'best_min', best, 'nFeasible', sum(ok)); %#ok<AGROW>
    fprintf('%s task, seed %d: best feasible %.1f min (%d of %d candidates feasible)\n', ...
        task, seed, best, sum(ok), budget);
end

fid = fopen(fullfile(root, 'results', sprintf('bayesopt_%s_x%d.md', task, budgetFactor)), 'w');
fprintf(fid, '# bayesopt on the %s task (%d candidates per run, MATLAB %s)\n\n', task, budget, version());
fprintf(fid, '| Seed | Best feasible charge time [min] | Feasible candidates |\n|---|---|---|\n');
for q = S
    fprintf(fid, '| %d | %.1f | %d |\n', q.seed, q.best_min, q.nFeasible);
end
fclose(fid);
end

function [t, g] = score(x, temps)
c = max(0.1, x.c1 * cumprod([1 x.r2 x.r3 x.r4 x.r5 x.r6]));
w = [x.w1 x.w2 x.w3 x.w4 x.w5];
b = 0.10 * ones(1, 6);
for k = 1:5
    b(k+1) = b(k) + max(0.005, w(k) * (0.78 - b(k)));
end
pr = make_protocol('mscc', b, c);
t = 0; margin = Inf; Tmax = -Inf;
for a = temps
    r = sim_charge(pr, cell_params(a), [], [], 21600);
    t = max(t, min(r.m.tCharge_min, 360));
    margin = min(margin, r.m.marginMin_mV);
    Tmax = max(Tmax, r.m.TcMax_C);
end
g = [(10 - 0.5) - margin, Tmax - (45 + 0.25)];
end
