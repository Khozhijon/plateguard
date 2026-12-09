function stage_search()
%STAGE_SEARCH A plain search that reads the same per-stage margins as the AI.
%   stage_search      warm and cold design task, 24 candidates each
%   One stage after the other: 4 candidates per stage, a secant step towards
%   10 mV on the lowest anode potential inside that stage. No physics, no
%   language model. Suggested by an AI review of this repository.
%   Writes results/stage_search.md.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
tasks = {'warm task (25 and 35 degC)', [25 35]; 'cold task (10 degC)', 10};
edgeSets = {'equal steps',   0.10 + (0:5) * 0.7 / 6;
            'round numbers', [0.10 0.20 0.30 0.45 0.60 0.70]};
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' OCTAVE_VERSION()]; else, tool = ['MATLAB ' version('-release')]; end
fid = fopen(fullfile(root, 'results', 'stage_search.md'), 'w');
fprintf(fid, '# Stage-by-stage secant search, 24 candidates\n\nComputed with %s.\n\n', tool);
fprintf(fid, '| Task | Step edges | Currents [C] | Time [min] | Lowest anode potential [mV] | Meets all limits |\n');
fprintf(fid, '|---|---|---|---|---|---|\n');
for k = 1:size(tasks, 1)
    temps = tasks{k, 2};
    for e = 1:size(edgeSets, 1)
        b = edgeSets{e, 2};
        c = search(b, temps);
        [t, mg, ok] = score(b, c, temps);
        yes = 'no'; if ok, yes = 'yes'; end
        row = sprintf('| %s | %s | %s | %.1f | %.1f | %s |', tasks{k, 1}, edgeSets{e, 1}, ...
                      strtrim(sprintf('%.3f ', c)), t, mg, yes);
        fprintf(fid, '%s\n', row); fprintf('%s\n', row);
    end
end
fclose(fid);
end

function c = search(b, temps)
c = ones(1, 6);
for k = 1:6
    if k == 1, x0 = 1.0; else, x0 = c(k - 1); end
    xs = [x0, 0.85 * x0]; ys = zeros(1, 2);
    for j = 1:2
        c(k:6) = xs(j); ys(j) = stage_margin(b, c, temps, k);
    end
    for j = 3:4
        if abs(ys(end) - ys(end-1)) < 1e-6
            xn = 0.95 * xs(end);
        else
            xn = xs(end) + (10 - ys(end)) * (xs(end) - xs(end-1)) / (ys(end) - ys(end-1));
        end
        c(k:6) = min(max(xn, 0.05), 3);
        xs(j) = c(k); ys(j) = stage_margin(b, c, temps, k);
    end
    ok = find(ys >= 9.5);                      % the pass line of charge_metrics
    if isempty(ok), [~, i] = max(ys); else, [~, m] = max(xs(ok)); i = ok(m); end
    c(k:6) = xs(i);
end
end

function m = stage_margin(b, c, temps, k)
m = Inf; edges = [b, Inf];
for T = temps
    r = sim_charge(make_protocol('mscc', b, c), cell_params(T), [], [], 21600);
    in = r.SOC >= edges(k) & r.SOC < edges(k+1);
    if any(in), m = min(m, 1e3 * min(r.margin(in))); end
end
end

function [t, mg, ok] = score(b, c, temps)
t = 0; mg = Inf; ok = true;
for T = temps
    r = sim_charge(make_protocol('mscc', b, c), cell_params(T), [], [], 21600);
    t = max(t, r.m.tCharge_min); mg = min(mg, r.m.marginMin_mV); ok = ok && r.m.feasible;
end
end
