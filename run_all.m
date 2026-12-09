function S = run_all(useSimulink)
%RUN_ALL Reproduce every result and figure in the README.
%   run_all          ODE path (fast; MATLAB or GNU Octave)
%   run_all(true)    also run the governor through FastChargeSPM.slx
%
%   Outputs: results/summary.md, results/summary.csv, results/fig_*.png

if nargin < 1, useSimulink = false; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'), fullfile(root, 'ai'), fullfile(root, 'simulink'), fullfile(root, 'tests'));
outDir = fullfile(root, 'results');
if ~exist(outDir, 'dir'), mkdir(outDir); end

% ---------- protocols ----------
P = {};
P{end+1} = setname(make_protocol('cccv', [], 0.5), 'CC-CV 0.5C');
% 0.59C: the CC-CV rate with the same lowest anode potential in the DFN replay as
% the governor (+8.8 mV), see validation/cc_baseline_sweep.py. The fair baseline.
P{end+1} = setname(make_protocol('cccv', [], 0.59), 'CC-CV 0.59C (matched)');
P{end+1} = setname(make_protocol('cccv', [], 1), 'CC-CV 1C');
P{end+1} = setname(make_protocol('cccv', [], 2), 'CC-CV 2C (naive fast)');
best = load_json(fullfile(root, 'ai', 'best_ai_protocol.json'));
P{end+1} = setname(make_protocol('mscc', best.socBreak, best.cRate), 'MSCC, AI-designed');
optFile = fullfile(root, 'results', 'optimized_mscc.json');
if exist(optFile, 'file')
    o = load_json(optFile);
    P{end+1} = setname(make_protocol('mscc', o.socBreak, o.cRate), 'MSCC, AI + SQP refinement');
end
P{end+1} = setname(make_protocol('governor'), 'Plating-aware governor');

ambients = [25 35];
S = struct('name', {}, 'Tamb_C', {}, 'm', {}, 'r', {});
for a = ambients
    p = cell_params(a);
    for k = 1:numel(P)
        r = sim_charge(P{k}, p);
        S(end+1) = struct('name', P{k}.name, 'Tamb_C', a, 'm', r.m, 'r', r); %#ok<AGROW>
        % current profile for the PyBaMM DFN replay (validation/replay_in_dfn.py)
        profDir = fullfile(outDir, 'profiles');
        if ~exist(profDir, 'dir'), mkdir(profDir); end
        fid = fopen(fullfile(profDir, sprintf('%s_%dC.csv', slug(P{k}.name), a)), 'w');
        fprintf(fid, 't_s,I_A,margin_V,V,SOC,Tcore_C\n');
        fprintf(fid, '%.3f,%.5f,%.6f,%.5f,%.5f,%.3f\n', [r.t, r.I, r.margin, r.V, r.SOC, r.TcC]');
        fclose(fid);
        fprintf('%-26s %2d degC: %5.1f min  Tmax %4.1f degC  min margin %6.1f mV  plating %5.2f mV*min\n', ...
            P{k}.name, a, r.m.tCharge_min, r.m.TcMax_C, r.m.marginMin_mV, r.m.platingExp);
    end
end

if useSimulink
    s = sim_charge_simulink(make_protocol('governor'), 25);
    g = S(strcmp({S.name}, 'Plating-aware governor') & [S.Tamb_C] == 25);
    fprintf('Simulink check: %.2f min (Simulink) vs %.2f min (ODE path)\n', ...
        s.m.tCharge_min, g.m.tCharge_min);
end

% ---------- tables ----------
fid = fopen(fullfile(outDir, 'summary.md'), 'w');
fprintf(fid, '| Protocol | Coolant | 10->80 %% time [min] | Peak core T [degC] | Min anode potential [mV] | Plating exposure [mV*min] | Meets all limits (design model) |\n');
fprintf(fid, '|---|---|---|---|---|---|---|\n');
for k = 1:numel(S)
    m = S(k).m;
    fprintf(fid, '| %s | %d degC | %.1f | %.1f | %.1f | %.2f | %s |\n', S(k).name, S(k).Tamb_C, ...
        m.tCharge_min, m.TcMax_C, m.marginMin_mV, m.platingExp, yesno(m.feasible));
end
fclose(fid);
fid = fopen(fullfile(outDir, 'summary.csv'), 'w');
fprintf(fid, 'protocol,ambient_C,time_min,TcMax_C,marginMin_mV,platingExp_mVmin,feasible\n');
for k = 1:numel(S)
    m = S(k).m;
    fprintf(fid, '"%s",%d,%.3f,%.3f,%.3f,%.4f,%d\n', S(k).name, S(k).Tamb_C, ...
        m.tCharge_min, m.TcMax_C, m.marginMin_mV, m.platingExp, m.feasible);
end
fclose(fid);

% ---------- figures ----------
if exist('OCTAVE_VERSION', 'builtin') && isempty(available_graphics_toolkits())
    fprintf('No graphics toolkit: figures skipped (tables and profiles written).\n');
    return;
end
for a = ambients
    sel = S([S.Tamb_C] == a);
    f = figure('Visible', 'off', 'Position', [100 100 1100 750]);
    labels = {'Current [C-rate]', 'Terminal voltage [V]', ...
              'Anode potential vs Li/Li^+ [mV]', 'Core temperature [\circC]'};
    for j = 1:4
        subplot(2, 2, j); hold on; grid on;
        for k = 1:numel(sel)
            r = sel(k).r;
            switch j
                case 1, yv = r.I / cell_params(a).C1;
                case 2, yv = r.V;
                case 3, yv = 1e3 * r.margin;
                case 4, yv = r.TcC;
            end
            plot(r.t / 60, yv, 'LineWidth', 1.4);
        end
        if j == 3, plot(xlim, [10 10], 'k--'); plot(xlim, [0 0], 'r:'); ylim([-30 80]); end
        if j == 4, plot(xlim, [45 45], 'k--'); end
        xlabel('Time [min]'); ylabel(labels{j});
    end
    subplot(2, 2, 1); legend({sel.name}, 'Location', 'northeast', 'FontSize', 7);
    if exist('sgtitle', 'file') || exist('sgtitle', 'builtin')
        sgtitle(sprintf('Charging 10 -> 80 %% SOC, coolant %d \\circC', a));
    end
    print(f, fullfile(outDir, sprintf('fig_protocols_%dC.png', a)), '-dpng', '-r130');
    close(f);
end

% AI design loop: every candidate of every round (green = meets all limits)
rounds = dir(fullfile(root, 'ai', 'candidates', 'round*_results.json'));
if ~isempty(rounds)
    num = zeros(1, numel(rounds));
    for k = 1:numel(rounds)
        num(k) = sscanf(rounds(k).name, 'round%d');
    end
    [num, order] = sort(num); rounds = rounds(order);
    f = figure('Visible', 'off', 'Position', [100 100 800 620]);
    a1 = subplot(2, 1, 1); hold on; grid on;
    a2 = subplot(2, 1, 2); hold on; grid on;
    for k = 1:numel(rounds)
        R = load_json(fullfile(rounds(k).folder, rounds(k).name));
        if ~iscell(R), R = num2cell(R); end
        for c = 1:numel(R)
            x = R{c};
            per = x.perAmbient; if iscell(per), per = [per{:}]; end
            m25 = min([per.marginMin_mV]);
            if x.feasibleAll, col = [0.17 0.63 0.17]; else, col = [0.84 0.15 0.16]; end
            xj = num(k) + 0.08 * (c - (numel(R) + 1) / 2);
            plot(a1, xj, x.worstTime_min, 'o', 'MarkerFaceColor', col, 'MarkerEdgeColor', col);
            plot(a2, xj, m25, 'o', 'MarkerFaceColor', col, 'MarkerEdgeColor', col);
        end
    end
    for a = [a1 a2]
        plot(a, [5.5 5.5], [-1e3 1e3], 'k--');   % model recalibrated after the DFN replay
        xlim(a, [0.5, max(num) + 0.5]); set(a, 'XTick', num);
    end
    ylim(a1, [35 56]); ylim(a2, [-40 25]); plot(a2, xlim(a2), [10 10], 'k:');
    ylabel(a1, 'Worst-case 10->80 % time [min]');
    ylabel(a2, 'Lowest anode potential [mV]');
    xlabel(a2, 'AI design round (green = meets all limits, red = violates)');
    title(a1, sprintf('Generative-AI design loop: %d rounds, Claude Code + .m evaluator', numel(num)));
    text(a1, 5.6, 55, 'model recalibrated against the DFN replay; agent re-designs', 'FontSize', 8, ...
        'VerticalAlignment', 'top');
    print(f, fullfile(outDir, 'fig_ai_loop.png'), '-dpng', '-r130');
    close(f);
end
fprintf('Wrote %s\n', outDir);
end

function pr = setname(pr, n)
pr.name = n;
end

function s = slug(n)
s = lower(regexprep(n, '[^A-Za-z0-9]+', '_'));
s = regexprep(s, '^_|_$', '');
end

function s = yesno(b)
if b, s = 'yes'; else, s = 'no'; end
end

function v = load_json(f)
v = jsondecode(fileread(f));
end
