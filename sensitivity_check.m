function sensitivity_check()
%SENSITIVITY_CHECK Two design choices behind the headline, varied without re-tuning.
%   1. The floor: the lowest anode potential the charger accepts (10 mV in the headline).
%   2. The warm-cell credit: p.warmCredit = false stops the model (and the simulated cells)
%      from assuming that a warm cell diffuses faster and conducts better.
%   Same 1000 test cells (1481-2480), same back-off 9 mV + 0.35 R I, same noise.
%   Writes results/sensitivity_check.md.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
noise = sensor_noise(4000);
pr = make_protocol('governor'); pr.boP = 0.009; pr.boF = 0.35;
cases = {'floor 5 mV', 0.005, true; 'floor 10 mV (headline)', 0.010, true; ...
         'floor 20 mV', 0.020, true; 'floor 10 mV, no warm-cell credit', 0.010, false};
rows = {};
for T = [25 10]
    for c = 1:size(cases, 1)
        p = cell_params(T); p.lim.margin = cases{c, 2}; p.warmCredit = cases{c, 3};
        cells = test_cells(p, 1000, 1481);
        r = fleet_sim(pr, cells, p, 'observer', noise);
        rows{end + 1} = sprintf('| %d degC | PlateGuard, %s | %.1f | %d | %.1f |', T, cases{c, 1}, ...
            median(r.time_min), sum(r.marginMin_mV < 0), min(r.marginMin_mV)); %#ok<AGROW>
        fprintf('%s\n', rows{end});
    end
    cc = 0.39; if T == 10, cc = 0.22; end          % safe constant currents of margin_study
    p = cell_params(T); p.warmCredit = false;
    r = fleet_sim(make_protocol('cccv', [], cc), test_cells(p, 1000, 1481), p, 'table', noise);
    rows{end + 1} = sprintf('| %d degC | constant current %.2fC, no warm-cell credit | %.1f | %d | %.1f |', T, cc, ...
        median(r.time_min), sum(r.marginMin_mV < 0), min(r.marginMin_mV)); %#ok<AGROW>
    fprintf('%s\n', rows{end});
end
tool = 'MATLAB';
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' OCTAVE_VERSION]; end
fid = fopen(fullfile(root, 'results', 'sensitivity_check.md'), 'w');
fprintf(fid, ['# Floor and warm-cell credit (sensitivity_check.m)\n\nComputed with %s. 1000 test cells per row. ' ...
    'Nothing is re-tuned: the back-off and the constant currents are those of margin_study.m.\n\n' ...
    '| Coolant | Charger | Median time [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|\n'], tool);
fprintf(fid, '%s\n', rows{:});
fclose(fid);
end
