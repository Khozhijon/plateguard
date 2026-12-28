function margin_study()
%MARGIN_STUDY How should the safety back-off of the sensors-only charger look?
%   A constant back-off, or one that grows with the current (b0 + f*R*I)?
%   1. Tune both on cells 1-480 at 25 and 10 degC with one rule: the quickest
%      setting whose worst cell stays at least 2 mV above zero at both.
%   2. Tune the two simple opponents the same way, one table per temperature:
%      a constant current, and the AI's six-stage table slowed by one factor.
%   3. Test everything on cells 1481-2480, which played no part in 1 or 2.
%   Writes results/margin_study.md. About 15 to 20 minutes (longer than one MATLAB Online basic session; run on a desktop).
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
noise = sensor_noise(4000);
temps = [25 10];
tables = {[0.10 0.21 0.30 0.50 0.62 0.70], [1.55 1.17 0.93 0.82 0.55 0.48];
          [0.10 0.20 0.32 0.54 0.60 0.67], [1.004 0.647 0.529 0.444 0.359 0.279]};
for k = 1:2
    pk{k} = cell_params(temps(k));
    tune{k} = test_cells(pk{k}, 480);
    held{k} = test_cells(pk{k}, 1000, 1481);
end

fid = fopen(fullfile(root, 'results', 'margin_study.md'), 'w');
out = @(varargin) both(fid, varargin{:});
out('# Shape of the safety back-off (margin_study.m)\n\nComputed with %s.\n\n', tool_name());
out(['Tuned on cells 1-480 at 25 and 10 degC (quickest setting whose worst cell stays >= 2 mV), ' ...
     'then tested on cells 1481-2480.\n\n## Tuning\n\n| Back-off | 25 degC median [min] / worst [mV] | 10 degC median [min] / worst [mV] |\n|---|---|---|\n']);

% constant back-off: smallest safe value
for a = 38:2:60
    [ok, t, w] = try_both(gov(a, 0), tune, pk, noise);
    out('| %d mV | %.1f / %.1f | %.1f / %.1f |\n', a, t(1), w(1), t(2), w(2));
    if ok, break; end
end
if ~ok, error('margin_study:noSafeConstant', 'No constant back-off up to %d mV keeps the tuning cells safe.', a); end
constBest = a;
% current-proportional: grid, keep the quickest safe one
best = inf; propBest = [];
for b0 = [6 9 12 15]
    for f = [0.25 0.30 0.35 0.40 0.45]
        [ok, t, w] = try_both(gov(b0, f), tune, pk, noise);
        out('| %d mV + %.2f R I | %.1f / %.1f | %.1f / %.1f |\n', b0, f, t(1), w(1), t(2), w(2));
        if ok && t(1) < best, best = t(1); propBest = [b0 f]; end
    end
end
if isempty(propBest), error('margin_study:noSafeSetting', 'No current-proportional setting keeps the tuning cells safe.'); end
out('\nChosen: constant **%d mV**; current-proportional **%d mV + %.2f R I**.\n\n', constBest, propBest);

out('## 1000 unseen cells\n\n| Coolant | Charger | Median time [min] | Slowest [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|---|\n');
for k = 1:2
    ccRate = largest_safe(@(x) table_pr(0, x), 0.60:-0.01:0.10, tune{k}, pk{k}, noise);
    factor = largest_safe(@(x) table_pr(tables{k, 1}, x * tables{k, 2}), 1.00:-0.01:0.30, tune{k}, pk{k}, noise);
    runs = {sprintf('constant current %.2fC', ccRate), table_pr(0, ccRate), 'table';
            sprintf('six-stage table x %.2f', factor), table_pr(tables{k, 1}, factor * tables{k, 2}), 'table';
            'estimator, constant 30 mV (our first version)', gov(30, 0), 'observer';
            sprintf('estimator, constant %d mV', constBest), gov(constBest, 0), 'observer';
            sprintf('**estimator, %d mV + %.2f R I**', propBest), gov(propBest(1), propBest(2)), 'observer'};
    for j = 1:size(runs, 1)
        r = fleet_sim(runs{j, 2}, held{k}, pk{k}, runs{j, 3}, noise);
        out('| %d degC | %s | %.1f | %.1f | %d | %.1f |\n', temps(k), runs{j, 1}, median(r.time_min), ...
            max(r.time_min), sum(r.marginMin_mV < 0), min(r.marginMin_mV));
    end
end
fclose(fid);
end

function pr = gov(b0_mV, f)
pr = make_protocol('governor'); pr.boP = b0_mV / 1000; pr.boF = f;
end

function pr = table_pr(socBreak, cRate)
if isscalar(cRate), pr = make_protocol('cccv', [], cRate);
else, pr = make_protocol('mscc', socBreak, cRate);
end
end

function [ok, t, w] = try_both(pr, cells, pk, noise)
for k = 1:2
    r = fleet_sim(pr, cells{k}, pk{k}, 'observer', noise);
    t(k) = median(r.time_min); w(k) = min(r.marginMin_mV);
end
ok = all(w >= 2);
end

function x = largest_safe(make, values, cells, p, noise)
% first (largest) value, in descending order, whose worst cell stays >= 2 mV
lo = 1; hi = numel(values);
while lo < hi
    mid = floor((lo + hi) / 2);
    r = fleet_sim(make(values(mid)), cells, p, 'table', noise);
    if min(r.marginMin_mV) >= 2, hi = mid; else, lo = mid + 1; end
end
x = values(lo);
if min(fleet_sim(make(x), cells, p, 'table', noise).marginMin_mV) < 2
    warning('margin_study:noSafeValue', 'No value in the list keeps the worst cell above 2 mV; returning the last one.');
end
end

function s = tool_name()
if exist('OCTAVE_VERSION', 'builtin'), s = ['GNU Octave ' OCTAVE_VERSION()]; else, s = ['MATLAB ' version('-release')]; end
end

function both(fid, varargin)
% print to the screen and to the result file
fprintf(varargin{:});
fprintf(fid, varargin{:});
end
