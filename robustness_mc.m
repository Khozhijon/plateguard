function T = robustness_mc(nCells, backoffs_mV, ambient_C, writeFiles, firstCell)
%ROBUSTNESS_MC Does the governor stay safe on cells it does not know exactly?
%   T = robustness_mc                       40 cells, back-offs 3/15/30 mV, 25 degC
%   T = robustness_mc(nCells, backoffs_mV, ambient_C, writeFiles, firstCell)
%   firstCell = 41 gives 40 new cells that were not used to pick the back-off.
%   Every "real" cell differs from the charger's model (diffusivities and rate
%   constants +/-25 %, resistances +/-20 %, 0..8 % lost anode capacity, start
%   SOC +/-3 %) and the sensors are noisy. The same cells are charged with
%     ideal     governor that sees the true anode potential (upper bound)
%     model     governor on its own model, open loop
%     observer  governor on the estimator (observer_step)
%   Cells and noise come from fixed sequences, so MATLAB and Octave agree.

if nargin < 1 || isempty(nCells),      nCells = 40; end
if nargin < 2 || isempty(backoffs_mV), backoffs_mV = [3 15 30]; end
if nargin < 3 || isempty(ambient_C),   ambient_C = 25; end
if nargin < 4 || isempty(writeFiles),  writeFiles = true; end
if nargin < 5, firstCell = 1; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));

p = cell_params(ambient_C);
modes = {'ideal', 'model', 'observer'};
noise = sensor_noise(4000);

T = struct('mode', {}, 'backoff_mV', {}, 'ambient_C', {}, 'time_med_min', {}, 'time_max_min', {}, ...
           'margin_med_mV', {}, 'margin_worst_mV', {}, 'plating_pct', {});
raw = zeros(0, 5);

cells = test_cells(p, nCells, firstCell);      % the "real" cells

for bo = backoffs_mV(:)'
    for mi = 1:numel(modes)
        pr = make_protocol('governor'); pr.boP = bo / 1000;
        [t, mg] = charge_all(pr, modes{mi}, cells, p, noise);
        [T, raw] = record(T, raw, mi, modes{mi}, bo, ambient_C, t, mg);
    end
end

% For comparison: the fastest plain CC-CV (steps of 0.01C) that plates none
for rate = 0.60:-0.01:0.10
    pr = make_protocol('cccv', [], rate);
    if plates_any(pr, cells, p, noise), continue; end
    [t, mg] = charge_all(pr, 'ideal', cells, p, noise);
    [T, raw] = record(T, raw, 4, sprintf('CC-CV %.2fC', rate), 0, ambient_C, t, mg);
    break;
end

tag = '';
if firstCell > 1, tag = '_new_cells'; end
if writeFiles
    outDir = fullfile(root, 'results');
    fid = fopen(fullfile(outDir, sprintf('robustness_%dC%s.md', ambient_C, tag)), 'w');
    fprintf(fid, '# Robustness: %d cells that differ from the charger''s model, %d degC coolant\n\n', nCells, ambient_C);
    fprintf(fid, '| Governor sees | Plating back-off [mV] | Median time [min] | Slowest [min] | Median true min anode potential [mV] | Worst [mV] | Cells that plate [%%] |\n');
    fprintf(fid, '|---|---|---|---|---|---|---|\n');
    for q = T
        fprintf(fid, '| %s | %.0f | %.1f | %.1f | %.1f | %.1f | %.0f |\n', q.mode, q.backoff_mV, ...
            q.time_med_min, q.time_max_min, q.margin_med_mV, q.margin_worst_mV, q.plating_pct);
    end
    fclose(fid);
    fid = fopen(fullfile(outDir, sprintf('robustness_%dC%s.csv', ambient_C, tag)), 'w');
    fprintf(fid, 'mode,backoff_mV,cell,time_min,marginMin_mV\n');
    fprintf(fid, '%d,%g,%d,%.3f,%.3f\n', raw');
    fclose(fid);
end
end

function [t, mg] = charge_all(pr, mode, cells, p, noise)
t = zeros(numel(cells), 1); mg = t;
for j = 1:numel(cells)
    r = sim_charge_feedback(pr, cells{j}{1}, p, mode, cells{j}{2}, noise);
    t(j) = r.time_min; mg(j) = r.marginMin_mV;
end
end

function yes = plates_any(pr, cells, p, noise)
yes = false;
for j = 1:numel(cells)
    r = sim_charge_feedback(pr, cells{j}{1}, p, 'ideal', cells{j}{2}, noise);
    if r.marginMin_mV < 0, yes = true; return; end
end
end

function [T, raw] = record(T, raw, id, name, bo, ambient_C, t, mg)
T(end+1) = struct('mode', name, 'backoff_mV', bo, 'ambient_C', ambient_C, ...
    'time_med_min', median(t), 'time_max_min', max(t), 'margin_med_mV', median(mg), ...
    'margin_worst_mV', min(mg), 'plating_pct', 100 * mean(mg < 0));
n = numel(t);
raw = [raw; repmat([id, bo], n, 1), (1:n)', t, mg];
q = T(end);
fprintf('%-12s back-off %3.0f mV: time median %5.1f (max %5.1f) min | true margin median %6.1f worst %6.1f mV | cells that plate %5.1f %%\n', ...
    q.mode, q.backoff_mV, q.time_med_min, q.time_max_min, q.margin_med_mV, q.margin_worst_mV, q.plating_pct);
end
