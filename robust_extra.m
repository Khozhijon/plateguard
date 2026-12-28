function robust_extra
%ROBUST_EXTRA Sensor errors that do not average out, and worn cells outside the easy case.
%   Three chargers: two filter states, the capacity state, and the capacity state
%   on its second charge (estimate remembered, stop at 0.7 Q / g, see ageing_carry.m).
%   About 40 minutes in Octave. 300 test cells (1481 and up). Writes results/robust_extra.md.
%   1. A current sensor with a gain error, a voltage sensor with an offset and a
%      temperature sensor with an offset (on top of the usual noise), 25 degC.
%   2. Worn cells (less anode surface area) at 10 degC, and at 25 % loss.
addpath(genpath(fileparts(mfilename('fullpath'))));
noise = sensor_noise(4000); n = 300;
rows1 = {}; rows2 = {};
errs = {'none', [0 0 0]; 'current reads 2 % high', [0.02 0 0]; 'current reads 2 % low', [-0.02 0 0]; ...
        'voltage reads 5 mV high', [0 0.005 0]; 'voltage reads 5 mV low', [0 -0.005 0]; ...
        'temperature reads 2 K high', [0 0 2]; 'temperature reads 2 K low', [0 0 -2]; ...
        'all of: current -2 %, voltage -5 mV, temperature +2 K', [-0.02 -0.005 2]; ...
        'all of: current -2 %, voltage +5 mV, temperature +2 K', [-0.02 0.005 2]};
p = cell_params(25); cells = test_cells(p, n, 1481);
for e = 1:size(errs, 1)
    rows1 = [rows1, three(errs{e, 1}, errs{e, 2}, cells, p, noise)]; %#ok<AGROW>
end
cases = {'0 % lost, 10 degC', 0, 10; '15 % lost, 10 degC', 0.15, 10; '25 % lost, 10 degC', 0.25, 10; '25 % lost, 25 degC', 0.25, 25};
for c = 1:size(cases, 1)
    p = cell_params(cases{c, 3}); cells = test_cells(p, n, 1481);
    for j = 1:n, cells{j}{1}.n.S = cells{j}{1}.n.S * (1 - cases{c, 2}); end
    rows2 = [rows2, three(cases{c, 1}, [0 0 0], cells, p, noise)]; %#ok<AGROW>
end
fid = fopen(fullfile('results', 'robust_extra.md'), 'w');
head = '| Case | Charger | Median time [min] | Delivered | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|---|\n';
fprintf(fid, '# Systematic sensor errors and harder worn cells (robust_extra.m)\n\nComputed with %s, 300 test cells (1481 and up). "plate" = anode potential below 0 mV.\n\n## Sensor errors, 25 degC, new cells\n\n', version());
fprintf(fid, head); fprintf(fid, '%s\n', strjoin(rows1, "\n"));
fprintf(fid, '\n## Worn cells (anode surface area lost, on top of the usual 0 to 8 %% spread)\n\n');
fprintf(fid, head); fprintf(fid, '%s\n', strjoin(rows2, "\n"));
fclose(fid);
end

function rows = three(name, bias, cells, p, noise)
% The three chargers on the same cells. "Delivered" = median share of 0.7 of a new cell's capacity.
pr = make_protocol('governor'); pr.boP = 0.009; pr.boF = 0.35; pr.bias = bias;
rows = {row(name, 'two states', fleet_sim(pr, cells, p, 'observer', noise))};
pr.capState = 1;
rows{end + 1} = row(name, 'capacity state', fleet_sim(pr, cells, p, 'observer', noise));
pr.stopByG = 1;
r = fleet_sim(pr, cells, p, 'observer', noise);                 % first charge: learn g
pr.g0 = r.g;
rows{end + 1} = row(name, 'capacity state, 2nd charge', fleet_sim(pr, cells, p, 'observer', circshift(noise, -997)));
fprintf('%s\n', rows{:});
end

function s = row(name, kind, r)
s = sprintf('| %s | %s | %.1f | %.0f %% | %d of %d | %.1f |', name, kind, median(r.time_min), 100 * median(r.Q_share), ...
    sum(r.marginMin_mV < 0), numel(r.marginMin_mV), min(r.marginMin_mV));
end
