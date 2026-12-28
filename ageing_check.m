function ageing_check(part)
%AGEING_CHECK Cells more worn than the margin was designed for.
%   The tuning and test cells lose 0 to 8 % of their anode capacity. Here every
%   test cell loses a fixed, larger share (anode capacity lost, all else as in
%   the study cells). 25 degC. Four rules are compared:
%     constant 46 mV        the safe constant back-off of margin_study
%     PlateGuard            9 mV + 0.35 R I   (the headline rule)
%     PlateGuard + 1 abs(ds)   adds boD = 1 V per unit of estimated lithium offset
%     PlateGuard + 2 abs(ds)   boD = 2
%   Writes results/ageing_check.md. Parts can run in separate sessions:
%     ageing_check(1) 8, 10, 12 %      ageing_check(2) 15, 20 %
%     ageing_check(3) in-spread cost and own-capacity charge target
%     ageing_check('merge') writes the md file from the three parts
%   ageing_check() runs all parts, then merges (about 2 h in Octave).
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
if nargin == 0, for k = 1:3, ageing_check(k); end, ageing_check('merge'); return; end
if ischar(part) && strcmp(part, 'merge'), merge(root); return; end

noise = sensor_noise(4000);
p = cell_params(25);
rules = {'constant 46 mV', 46, 0, 0; 'PlateGuard (9 mV + 0.35 R I)', 9, 0.35, 0; ...
         'PlateGuard + 1 abs(ds)', 9, 0.35, 1; 'PlateGuard + 2 abs(ds)', 9, 0.35, 2};
nC = 500;                                  % cells 1481-1980
rows = {};
switch part
    case 1, rows = run_set(p, noise, rules, [0.08 0.10 0.12], nC, 'new', rows);
    case 2, rows = run_set(p, noise, rules, [0.15 0.20], nC, 'new', rows);
    case 3
        rows = run_set(p, noise, rules, [0.10 0.15], nC, 'own', rows);
        rows = run_inspread(p, noise, rules, rows);
end
fid = fopen(fullfile(root, 'results', sprintf('.ageing_part%d.txt', part)), 'w');
fprintf(fid, '%s\n', rows{:}); fclose(fid);
end

function rows = run_set(p, noise, rules, losses, nC, target, rows)
for lost = losses
    cells = worn(p, nC, lost);
    for k = 1:size(rules, 1)
        pr = make_protocol('governor'); pr.boP = rules{k, 2} / 1000; pr.boF = rules{k, 3}; pr.boD = rules{k, 4};
        if strcmp(target, 'own'), pr.QendScale = 1 - lost; end
        r = fleet_sim(pr, cells, p, 'observer', noise);
        rows{end + 1} = sprintf('%s|%d|%s||%.1f|%d of %d|%.1f', target, round(100 * lost), rules{k, 1}, ...
            median(r.time_min), sum(r.marginMin_mV < 0), nC, min(r.marginMin_mV)); %#ok<AGROW>
        fprintf('%s\n', rows{end});
    end
end
end

function rows = run_inspread(p, noise, rules, rows)
cells = test_cells(p, 1000, 1481);          % the standard 1000 test cells, 0..8 % loss
for k = 2:size(rules, 1)
    pr = make_protocol('governor'); pr.boP = rules{k, 2} / 1000; pr.boF = rules{k, 3}; pr.boD = rules{k, 4};
    r = fleet_sim(pr, cells, p, 'observer', noise);
    rows{end + 1} = sprintf('spread|0-8|%s||%.1f|%d of 1000|%.1f', rules{k, 1}, median(r.time_min), ...
        sum(r.marginMin_mV < 0), min(r.marginMin_mV)); %#ok<AGROW>
    fprintf('%s\n', rows{end});
end
end

function cells = worn(p, nC, lost)
cells = test_cells(p, nC, 1481);
for j = 1:numel(cells)
    q = cells{j}{1};
    q.n.eps = p.n.eps * (1 - lost);
    q.n.a = 3 * q.n.eps / q.n.R;
    q.n.S = q.n.a * q.n.L * q.A;
    cells{j}{1} = q;
end
end

function merge(root)
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' OCTAVE_VERSION()]; else, tool = ['MATLAB ' version('-release')]; end
all = {};
for k = 1:3
    f = fullfile(root, 'results', sprintf('.ageing_part%d.txt', k));
    if exist(f, 'file'), t = strsplit(strtrim(fileread(f)), "\n"); all = [all, strrep(t, '|ds|', 'abs(ds)')]; end %#ok<AGROW>
end
fid = fopen(fullfile(root, 'results', 'ageing_check.md'), 'w');
fprintf(fid, '# Cells more worn than assumed (ageing_check.m)\n\nComputed with %s, 25 degC, 500 cells (1481-1980) per row (the in-spread rows use 1000); every cell loses the same share of anode capacity.\n\n', tool);
fprintf(fid, 'Reading this: "plate" counts simulated cells whose anode potential dropped below 0 mV (a model output). PlateGuard''s back-off grows with current; lost anode capacity is a state error that does not grow with current, so that back-off cannot see it. The rows with abs(ds) add a back-off in proportion to how far the estimator has had to move its lithium offset ds.\n\n');
hdr = '| Anode capacity lost | Back-off rule | Median time [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|\n';
secs = {'new', '## Charge target: 70 %% of a new cell''s capacity (a worn cell then reaches a higher state of charge)\n\n'; ...
        'own', '## Charge target: 70 %% of the worn cell''s own capacity (about; same state of charge as a new cell)\n\n'; ...
        'spread', '## Cost inside the design spread (the 1000 test cells, 0 to 8 %% lost)\n\n'};
for s = 1:3
    fprintf(fid, secs{s, 2}); fprintf(fid, hdr);
    for i = 1:numel(all)
        f = strsplit(all{i}, '|', 'CollapseDelimiters', false);
        if numel(f) >= 7 && strcmp(f{1}, secs{s, 1})
            fprintf(fid, '| %s %% | %s | %s | %s | %s |\n', f{2}, f{3}, f{5}, f{6}, f{7});
        end
    end
    fprintf(fid, '\n');
end
fclose(fid);
end
