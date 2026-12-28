function ageing_carry
%AGEING_CARRY Keep the wear estimate between charges: capacity does not reset overnight.
%   The capacity state starts every charge at g = 1 in ageing_capstate.m. Here each
%   charge starts from the value the previous one ended with (pr.g0 = r.g), for the
%   same 300 cells over three charges in a row, with two stop rules: the usual
%   charge target (0.7 of a NEW cell's capacity) and that target divided by g
%   (pr.stopByG), the same share of what the worn cell can hold. Added after
%   dfn_ageing.py showed cells with 25 % lost capacity still plating on their first
%   charge. About 15 minutes in Octave. Writes results/ageing_carry.md.
addpath(genpath(fileparts(mfilename('fullpath'))));
noise = sensor_noise(4000); n = 300; nCharges = 3;
rows = {};
p = cell_params(25);
targets = {'0.7 Q', '0.7 Q / g'};
losses = [0 0.15 0.25]; share = cell(size(losses));
for byG = [0 1]
    for i = 1:numel(losses)
        lost = losses(i);
        cells = test_cells(p, n, 1481);
        for j = 1:n, cells{j}{1}.n.S = cells{j}{1}.n.S * (1 - lost); end
        g0 = ones(n, 1);
        for k = 1:nCharges
            pr = make_protocol('governor'); pr.boP = 0.009; pr.boF = 0.35; pr.capState = 1; pr.g0 = g0; pr.stopByG = byG;
            r = fleet_sim(pr, cells, p, 'observer', circshift(noise, -997 * (k - 1)));
            g0 = r.g;
            rows{end + 1} = sprintf('| %s | %d %% | %d | %.1f | %.0f %% | %d of %d | %.1f | %.3f |', targets{byG + 1}, round(100 * lost), k, ...
                median(r.time_min), 100 * median(r.Q_share), sum(r.marginMin_mV < 0), n, min(r.marginMin_mV), median(r.g)); %#ok<AGROW>
            fprintf('%s\n', rows{end});
        end
        if byG, share{i} = r.Q_share; end
    end
end
% Control: is it the wear estimate, or only that less charge goes in? The two-state
% charger is stopped, cell by cell, at exactly the charge the last run above delivered.
for i = 1:numel(losses)
    cells = test_cells(p, n, 1481);
    for j = 1:n, cells{j}{1}.n.S = cells{j}{1}.n.S * (1 - losses(i)); end
    pr = make_protocol('governor'); pr.boP = 0.009; pr.boF = 0.35; pr.QendScale = share{i};
    r = fleet_sim(pr, cells, p, 'observer', circshift(noise, -997 * (nCharges - 1)));
    rows{end + 1} = sprintf('| two states, same charge as 0.7 Q / g | %d %% | %d | %.1f | %.0f %% | %d of %d | %.1f | - |', round(100 * losses(i)), nCharges, ...
        median(r.time_min), 100 * median(r.Q_share), sum(r.marginMin_mV < 0), n, min(r.marginMin_mV)); %#ok<AGROW>
    fprintf('%s\n', rows{end});
end
if ~exist('results', 'dir'), mkdir('results'); end
fid = fopen(fullfile('results', 'ageing_carry.md'), 'w');
fprintf(fid, '# Wear estimate carried from charge to charge (ageing_carry.m)\n\n');
fprintf(fid, 'Computed with %s. 300 test cells (1481 and up, 0 to 8 %% capacity spread), 25 degC, charger with the capacity state; each charge starts from the g the previous one ended with. "Extra lost" is taken off every cell on top of the spread, so 25 %% means up to 31 %% in the worst cell. "Target" is the charge at which it stops (Q = the usual 0.7 of a new cell); "delivered" is the median share of Q actually put in.\n\n', version());
fprintf(fid, '| Target | Extra lost | Charge | Median time [min] | Delivered | Cells that plate | Worst anode potential [mV] | Median g at the end |\n|---|---|---|---|---|---|---|---|\n%s\n', strjoin(rows, "\n"));
fclose(fid);
end
