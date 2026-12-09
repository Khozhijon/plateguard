function ageing_check()
%AGEING_CHECK Cells more worn than the margin was designed for.
%   The tuning and test cells lose 0 to 8 % of their anode capacity. Here every
%   test cell loses a fixed, larger share. Cells 1481-2480, 25 degC.
%   Writes results/ageing_check.md. About 5 minutes.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
noise = sensor_noise(4000);
p = cell_params(25);
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' OCTAVE_VERSION()]; else, tool = ['MATLAB ' version('-release')]; end
fid = fopen(fullfile(root, 'results', 'ageing_check.md'), 'w');
fprintf(fid, '# Cells more worn than assumed (ageing_check.m)\n\nComputed with %s. 1000 cells (1481-2480), 25 degC. The charge added is 70 %% of a new cell''s capacity.\n\n', tool);
fprintf(fid, '| Anode capacity lost | Back-off | Median time [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|\n');
rules = {'constant 46 mV', 46, 0; '9 mV + 0.35 R I', 9, 0.35};
for lost = [0.08 0.10 0.15]
    cells = test_cells(p, 1000, 1481);
    for j = 1:numel(cells)
        q = cells{j}{1};
        q.n.eps = p.n.eps * (1 - lost);
        q.n.a = 3 * q.n.eps / q.n.R;
        q.n.S = q.n.a * q.n.L * q.A;
        cells{j}{1} = q;
    end
    for k = 1:size(rules, 1)
        pr = make_protocol('governor'); pr.boP = rules{k, 2} / 1000; pr.boF = rules{k, 3};
        r = fleet_sim(pr, cells, p, 'observer', noise);
        row = sprintf('| %d %% | %s | %.1f | %d of 1000 | %.1f |', round(100 * lost), rules{k, 1}, ...
                      median(r.time_min), sum(r.marginMin_mV < 0), min(r.marginMin_mV));
        fprintf(fid, '%s\n', row); fprintf('%s\n', row);
    end
end
fclose(fid);
end
