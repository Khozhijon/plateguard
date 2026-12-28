function noise_check()
%NOISE_CHECK Does the sensors-only result depend on the one noise sequence?
%   margin_study gives every cell the same sensor-noise sequence. Here 200
%   other cells (2481-2680) are charged eight times with eight other
%   sequences, at 25 and 10 degC, with the back-off of observer_setup.
%   Then the 1000 test cells (1481-2480) are charged once more with each cell
%   reading its own part of the sequence (an offset of 4 samples per cell), so no
%   two cells see the same noise at the same time.
%   Writes results/noise_check.md. About 30 minutes.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
gov = make_protocol('governor'); gov.boP = 0.009; gov.boF = 0.35;
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' OCTAVE_VERSION()]; else, tool = ['MATLAB ' version('-release')]; end
fid = fopen(fullfile(root, 'results', 'noise_check.md'), 'w');
fprintf(fid, '# 200 cells, eight other sensor-noise sequences\n\nComputed with %s. Back-off 9 mV + 0.35 R I.\n\n', tool);
fprintf(fid, '| Coolant [degC] | Runs | Median time, per sequence [min] | Lowest true anode potential [mV] | Runs that plate |\n|---|---|---|---|---|\n');
for T = [25 10]
    p = cell_params(T);
    cells = test_cells(p, 200, 2481);
    med = zeros(8, 1); low = inf; bad = 0;
    for s = 1:8
        r = fleet_sim(gov, cells, p, 'observer', sensor_noise(4000, 7919 * s));
        med(s) = median(r.time_min);
        low = min(low, min(r.marginMin_mV)); bad = bad + sum(r.marginMin_mV < 0);
    end
    row = sprintf('| %d | 1600 | %.1f to %.1f | %.1f | %d |', T, min(med), max(med), low, bad);
    fprintf(fid, '%s\n', row); fprintf('%s\n', row);
end
fprintf(fid, '\n## 1000 test cells, each with its own noise offset\n\n| Coolant [degC] | Median time [min] | Lowest true anode potential [mV] | Cells that plate |\n|---|---|---|---|\n');
for T = [25 10]
    p = cell_params(T);
    cells = test_cells(p, 1000, 1481);
    g2 = gov; g2.noiseShift = 4;
    r = fleet_sim(g2, cells, p, 'observer', sensor_noise(4000));
    row = sprintf('| %d | %.1f | %.1f | %d of 1000 |', T, median(r.time_min), min(r.marginMin_mV), sum(r.marginMin_mV < 0));
    fprintf(fid, '%s\n', row); fprintf('%s\n', row);
end
fclose(fid);
end
