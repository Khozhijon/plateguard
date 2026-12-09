function margin_stress()
%MARGIN_STRESS The back-offs of margin_study where they were not tuned.
%   1. 0 and 35 degC coolant (tuning used 25 and 10 degC).
%   2. A wider spread than assumed: the interface resistance of the "real"
%      cells differs by +/-40 % instead of +/-20 %.
%   Cells 1481-2480. Writes results/margin_stress.md. About 6 minutes.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
noise = sensor_noise(4000);
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' OCTAVE_VERSION()]; else, tool = ['MATLAB ' version('-release')]; end
fid = fopen(fullfile(root, 'results', 'margin_stress.md'), 'w');
fprintf(fid, '# The back-offs where they were not tuned (margin_stress.m)\n\nComputed with %s. 1000 cells (1481-2480).\n\n', tool);
fprintf(fid, '| Case | Back-off | Median time [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|\n');
rules = {'constant 30 mV', 30, 0; 'constant 46 mV', 46, 0; '9 mV + 0.35 R I', 9, 0.35};
cases = {'0 degC coolant', 0, 1; '35 degC coolant', 35, 1; '25 degC, interface resistance +/-40 %', 25, 2};
for c = 1:size(cases, 1)
    p = cell_params(cases{c, 2});
    cells = test_cells(p, 1000, 1481);
    for j = 1:numel(cells)           % widen the spread of Rsep around the model's value
        cells{j}{1}.Rsep = p.Rsep + cases{c, 3} * (cells{j}{1}.Rsep - p.Rsep);
    end
    for k = 1:size(rules, 1)
        pr = make_protocol('governor'); pr.boP = rules{k, 2} / 1000; pr.boF = rules{k, 3};
        r = fleet_sim(pr, cells, p, 'observer', noise);
        row = sprintf('| %s | %s | %.1f | %d of 1000 | %.1f |', cases{c, 1}, rules{k, 1}, ...
                      median(r.time_min), sum(r.marginMin_mV < 0), min(r.marginMin_mV));
        fprintf(fid, '%s\n', row); fprintf('%s\n', row);
    end
end
fclose(fid);
end
