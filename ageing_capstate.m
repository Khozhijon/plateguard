function ageing_capstate
%AGEING_CAPSTATE The charger with a third filter state (anode capacity) on worn and normal cells.
%   About 60 to 90 minutes in Octave (several independent runs, 500 or 1000 cells each).
%   Same cells and rules as ageing_check.m (25 degC, test cells 1481 and up, every cell
%   loses the same share of anode capacity), but the estimator also estimates a gain g on the
%   anode surface area (pr.capState = 1, see fleet_sim.m). The charge target is the model's
%   capacity (QendScale = 1), as a real charger would have it. Writes results/ageing_capstate.md.
addpath(genpath(fileparts(mfilename('fullpath'))));
noise = sensor_noise(4000);
rows = {};
p = cell_params(25);
for lost = [0 0.08 0.10 0.12 0.15 0.20]
    cells = worn(p, 500, lost);
    for cs = [0 1]
        r = run(p, cells, noise, cs);
        rows{end + 1} = sprintf('| %d %% | %s | %.1f | %d of 500 | %.1f |', round(100 * lost), capname(cs), median(r.time_min), sum(r.marginMin_mV < 0), min(r.marginMin_mV)); %#ok<AGROW>
        fprintf('%s\n', rows{end});
    end
end
srows = {};
for T = [25 10]
    pT = cell_params(T);
    cells = test_cells(pT, 1000, 1481);
    for cs = [0 1]
        r = run(pT, cells, noise, cs);
        srows{end + 1} = sprintf('| %d degC | %s | %.1f | %d of 1000 | %.1f |', T, capname(cs), median(r.time_min), sum(r.marginMin_mV < 0), min(r.marginMin_mV)); %#ok<AGROW>
        fprintf('%s\n', srows{end});
    end
end
if ~exist('results', 'dir'), mkdir('results'); end
fid = fopen(fullfile('results', 'ageing_capstate.md'), 'w');
fprintf(fid, '# Charger with a third filter state: anode capacity (ageing_capstate.m)\n\n');
fprintf(fid, 'Computed with %s. Estimator charger with the PlateGuard back-off (9 mV + 0.35 R I); "capacity state" = the filter also estimates a gain on the anode surface area. Same cells as ageing_check.md (500 per row, 25 degC), charge target = model capacity.\n\n', version());
fprintf(fid, '## Worn cells (every cell loses the same share of anode capacity)\n\n| Anode capacity lost | Filter | Median time [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|\n%s\n\n', strjoin(rows, "\n"));
fprintf(fid, '## The standard 1000 test cells (0 to 8 %% lost capacity, as in the headline table)\n\n| Coolant | Filter | Median time [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|\n%s\n', strjoin(srows, "\n"));
fclose(fid);
end

function r = run(p, cells, noise, cs)
pr = make_protocol('governor'); pr.boP = 0.009; pr.boF = 0.35; pr.capState = cs;
r = fleet_sim(pr, cells, p, 'observer', noise);
end

function s = capname(cs)
if cs, s = 'two states + capacity state'; else, s = 'two states (headline)'; end
end

function cells = worn(p, nC, lost)   % same as ageing_check.m
cells = test_cells(p, nC, 1481);
for j = 1:numel(cells)
    q = cells{j}{1};
    q.n.eps = p.n.eps * (1 - lost);
    q.n.a = 3 * q.n.eps / q.n.R;
    q.n.S = q.n.a * q.n.L * q.A;
    cells{j}{1} = q;
end
end
