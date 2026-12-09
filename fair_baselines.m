function fair_baselines(part)
%FAIR_BASELINES Simple methods that the governor, estimator and AI must beat.
%   fair_baselines('staircase')  cut the governor's own current into six steps:
%                                a fixed table without any design loop
%   fair_baselines('derate')     a fixed six-stage table, no estimator, slowed by
%                                one factor until none of the test cells plates
%   fair_baselines               both (the second takes a while in Octave)
%   Writes results/baseline_staircase.md and results/baseline_derated.md.
if nargin < 1, part = 'both'; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
if any(strcmp(part, {'both', 'staircase'})), staircase(root); end
if any(strcmp(part, {'both', 'derate'})),    derate(root);    end
end

% ------------------------------------------------------------------------------
function staircase(root)
sets = {'warm task (25 and 35 degC)', [25 35], [0.10 0.21 0.30 0.50 0.62 0.70];
        'cold task (10 degC)',        10,      [0.10 0.20 0.32 0.54 0.60 0.67]};
fid = fopen(fullfile(root, 'results', 'baseline_staircase.md'), 'w');
fprintf(fid, '# The governor''s current cut into six steps\n\n');
fprintf(fid, 'Computed with %s.\n\n', tool_name());
fprintf(fid, ['One governor run at the coldest temperature of the task; each step gets the lowest current ' ...
              'the governor used inside it. No search.\n\n']);
fprintf(fid, '| Task | Step edges | Currents [C] | Time [min] | Lowest anode potential [mV] | Meets all limits |\n');
fprintf(fid, '|---|---|---|---|---|---|\n');
for k = 1:size(sets, 1)
    temps = sets{k, 2};
    g = sim_charge(make_protocol('governor'), cell_params(temps(1)), [], [], 21600);
    edges = {'equal steps', 0.10 + (0:5) * 0.7 / 6; 'the AI agent''s edges', sets{k, 3}};
    for e = 1:size(edges, 1)
        b = [edges{e, 2}, 0.80];
        c = zeros(1, 6);
        p = cell_params(temps(1));
        for s = 1:6
            in = g.SOC >= b(s) & g.SOC < b(s+1) & g.t > 60;      % skip the first ramp
            c(s) = min(g.I(in)) / p.C1;
        end
        t = 0; mg = Inf; ok = true;
        for T = temps
            r = sim_charge(make_protocol('mscc', b(1:6), c), cell_params(T), [], [], 21600);
            t = max(t, r.m.tCharge_min); mg = min(mg, r.m.marginMin_mV); ok = ok && r.m.feasible;
        end
        yes = 'no'; if ok, yes = 'yes'; end
        fprintf(fid, '| %s | %s | %s | %.1f | %.1f | %s |\n', sets{k, 1}, edges{e, 1}, ...
            strtrim(sprintf('%.3f ', c)), t, mg, yes);
        fprintf('%-28s %-22s %6.1f min  %6.1f mV  %s\n', sets{k, 1}, edges{e, 1}, t, mg, yes);
    end
end
fclose(fid);
end

% ------------------------------------------------------------------------------
function derate(root)
tables = {25, [0.10 0.21 0.30 0.50 0.62 0.70], [1.55 1.17 0.93 0.82 0.55 0.48];       % ai/candidates r11-a
          10, [0.10 0.20 0.32 0.54 0.60 0.67], [1.004 0.647 0.529 0.444 0.359 0.279]}; % ai/cold r6a
noise = sensor_noise(4000);
fid = fopen(fullfile(root, 'results', 'baseline_derated.md'), 'w');
fprintf(fid, '# A fixed table without an estimator, slowed until no cell plates\n\n');
fprintf(fid, 'Computed with %s.\n\n', tool_name());
fprintf(fid, ['The AI''s six-stage table for that temperature, every current multiplied by one factor. ' ...
              'The charger counts coulombs and has a 4.2 V limit; it has no plating feedback.\n\n']);
fprintf(fid, '| Table and coolant | Factor chosen on | Factor | Charge time [min] | Plating on cells 1-40 | Plating on cells 41-80 |\n');
fprintf(fid, '|---|---|---|---|---|---|\n');
factor25 = [];
for k = 1:2
    T = tables{k, 1};
    p = cell_params(T);
    cells = test_cells(p, 80);
    for nSel = [40 80]
        [f, t] = largest_safe(tables{k, 2}, tables{k, 3}, cells(1:nSel), p, noise);
        pr = make_protocol('mscc', tables{k, 2}, f * tables{k, 3});
        n1 = count_plating(pr, cells(1:40), p, noise);
        n2 = count_plating(pr, cells(41:80), p, noise);
        row = sprintf('| %d degC table at %d degC | cells 1-%d | %.2f | %.1f | %d of 40 | %d of 40 |', ...
                      T, T, nSel, f, t, n1, n2);
        fprintf(fid, '%s\n', row); fprintf('%s\n', row);
        if T == 25, factor25(end+1) = f; end %#ok<AGROW>
    end
end
% the room-temperature tables used on a cold day
p = cell_params(10);
cells = test_cells(p, 80);
for f = factor25
    pr = make_protocol('mscc', tables{1, 2}, f * tables{1, 3});
    [n1, t] = count_plating(pr, cells(1:40), p, noise);
    n2 = count_plating(pr, cells(41:80), p, noise);
    row = sprintf('| 25 degC table at 10 degC | (as at 25 degC) | %.2f | %.1f | %d of 40 | %d of 40 |', f, t, n1, n2);
    fprintf(fid, '%s\n', row); fprintf('%s\n', row);
end
fclose(fid);
end

function [f, t] = largest_safe(b, c, cells, p, noise)
% Largest factor (steps of 0.01) with no plating cell. The cell that failed
% last is tried first, so unsafe factors are rejected quickly.
order = 1:numel(cells);
for f = 1.00:-0.01:0.30
    pr = make_protocol('mscc', b, f * c);
    safe = true;
    for j = order
        r = sim_charge_feedback(pr, cells{j}{1}, p, 'table', cells{j}{2}, noise);
        if r.marginMin_mV < 0
            safe = false; order = [j, order(order ~= j)]; break;
        end
    end
    if safe, t = r.time_min; return; end
end
error('fair_baselines:none', 'No safe factor found.');
end

function [n, t] = count_plating(pr, cells, p, noise)
n = 0; tt = zeros(numel(cells), 1);
for j = 1:numel(cells)
    r = sim_charge_feedback(pr, cells{j}{1}, p, 'table', cells{j}{2}, noise);
    n = n + (r.marginMin_mV < 0); tt(j) = r.time_min;
end
t = median(tt);
end

function s = tool_name()
if exist('OCTAVE_VERSION', 'builtin'), s = ['GNU Octave ' OCTAVE_VERSION()]; else, s = ['MATLAB ' version('-release')]; end
end
