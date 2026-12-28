function ageing_mixed
%AGEING_MIXED Worn cells that are NOT made the way the capacity filter models them.
%   About 25 minutes in Octave. 300 test cells (1481 and up), 25 degC, 15 % lost anode surface area
%   plus another kind of wear on top (higher resistance, slower anode kinetics, slower anode diffusion,
%   a wrong starting charge). Two-state and capacity-state charger. Writes results/ageing_mixed.md.
addpath(genpath(fileparts(mfilename('fullpath'))));
noise = sensor_noise(4000); p = cell_params(25); n = 300;
% columns: label, resistance factor, anode rate-constant factor, anode diffusion factor, (unused), start-charge error
cases = {'15 % area lost only', 1, 1, 1, 0, 0; ...
         '+ 30 % higher resistance', 1.3, 1, 1, 0, 0; ...
         '+ anode kinetics 40 % slower', 1, 0.6, 1, 0, 0; ...
         '+ anode diffusion 40 % slower', 1, 1, 0.6, 0, 0; ...
         '+ start charge 5 % too high', 1, 1, 1, 0, 0.05};
rows = {};
for c = 1:size(cases, 1)
    cells = test_cells(p, n, 1481);
    for j = 1:n
        q = cells{j}{1};
        q.n.S = q.n.S * 0.85; q.n.k = q.n.k * cases{c, 3}; q.n.D = q.n.D * cases{c, 4};
        q.Rohm = q.Rohm * cases{c, 2}; q.Rsep = q.Rsep * cases{c, 2};
        cells{j}{1} = q; cells{j}{2} = cells{j}{2} + cases{c, 6};
    end
    for cs = [0 1]
        pr = make_protocol('governor'); pr.boP = 0.009; pr.boF = 0.35; pr.capState = cs;
        r = fleet_sim(pr, cells, p, 'observer', noise);
        rows{end + 1} = sprintf('| %s | %s | %.1f | %d of %d | %.1f |', cases{c, 1}, ternary(cs, 'capacity state', 'two states'), median(r.time_min), sum(r.marginMin_mV < 0), n, min(r.marginMin_mV)); %#ok<AGROW>
        fprintf('%s\n', rows{end});
    end
end
if ~exist('results', 'dir'), mkdir('results'); end
fid = fopen(fullfile('results', 'ageing_mixed.md'), 'w');
fprintf(fid, '# Worn cells with other kinds of wear on top (ageing_mixed.m)\n\nComputed with %s, 25 degC, 300 test cells (1481 and up), every cell has 15 %% less anode surface area plus the wear named in the first column. "plate" = anode potential below 0 mV.\n\n| Worn cell | Filter | Median time [min] | Cells that plate | Worst anode potential [mV] |\n|---|---|---|---|---|\n%s\n', version(), strjoin(rows, "\n"));
fclose(fid);
end

function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end
