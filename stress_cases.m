function S = stress_cases(writeFiles)
%STRESS_CASES Where the other limits start to matter.
%   cold        10 degC coolant: diffusion slows, a schedule tuned for 25..35
%               degC meets conditions it was not designed for
%   hot, weak   35 degC coolant with weak cooling: the temperature loop acts
%   cautious    35 degC without crediting faster diffusion or lower resistance
%               in a warm cell (what the DFN parameter set also assumes)
%   Writes results/stress_cases.md and the current profiles for the DFN replay.
if nargin < 1, writeFiles = true; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
ai = jsondecode(fileread(fullfile(root, 'ai', 'best_ai_protocol.json')));
P = {make_protocol('cccv', [], 0.59), make_protocol('mscc', ai.socBreak, ai.cRate), make_protocol('governor')};
names = {'CC-CV 0.59C', 'MSCC, AI-designed', 'Plating-aware governor'};
slugs = {'cccv_059', 'mscc_ai', 'governor'};

cold = cell_params(10);
weak = cell_params(35); weak.th.Ru = 14;
caut = cell_params(35); caut.warmCredit = false;
cases = {cold, 'cold, 10 degC', 'cold_10C'; weak, 'hot, weak cooling, 35 degC', 'weak_35C'; ...
         caut, 'no warm credit, 35 degC', 'cautious_35C'};

S = struct('scenario', {}, 'name', {}, 'm', {}, 'limit', {});
profDir = fullfile(root, 'results', 'profiles_stress');
if writeFiles && ~exist(profDir, 'dir'), mkdir(profDir); end
for c = 1:size(cases, 1)
    p = cases{c, 1};
    for k = 1:numel(P)
        r = sim_charge(P{k}, p, [], [], 10800);
        lim = active_limits(r, P{k}, p);
        S(end+1) = struct('scenario', cases{c, 2}, 'name', names{k}, 'm', r.m, 'limit', lim); %#ok<AGROW>
        fprintf('%-28s %-24s %5.1f min  Tmax %4.1f  min margin %6.1f mV  %s\n', cases{c, 2}, names{k}, ...
            r.m.tCharge_min, r.m.TcMax_C, r.m.marginMin_mV, lim);
        if writeFiles
            fid = fopen(fullfile(profDir, sprintf('%s_%s.csv', slugs{k}, cases{c, 3})), 'w');
            fprintf(fid, 't_s,I_A,margin_V,V,SOC,Tcore_C\n');
            fprintf(fid, '%.3f,%.5f,%.6f,%.5f,%.5f,%.3f\n', [r.t, r.I, r.margin, r.V, r.SOC, r.TcC]');
            fclose(fid);
        end
    end
end
if writeFiles
    fid = fopen(fullfile(root, 'results', 'stress_cases.md'), 'w');
    fprintf(fid, '| Scenario | Protocol | 10->80 %% time [min] | Peak core T [degC] | Min anode potential, design model [mV] | Limits that acted |\n');
    fprintf(fid, '|---|---|---|---|---|---|\n');
    for q = S
        fprintf(fid, '| %s | %s | %.1f | %.1f | %.1f | %s |\n', q.scenario, q.name, ...
            q.m.tCharge_min, q.m.TcMax_C, q.m.marginMin_mV, q.limit);
    end
    fclose(fid);
end
end

function s = active_limits(r, pr, p)
% Which governor term set the current rate for a noticeable time
if ~pr.enP, s = 'open loop'; return; end
n = zeros(1, 4);
x = [];  %#ok<NASGU>
for k = 1:numel(r.t)
    y = [r.V(k); r.SOC(k); r.margin(k); r.TcC(k) + 273.15];
    [~, terms] = charger_law(r.I(k), y, pr, p);
    [~, i] = min(terms);
    if k > 1, n(i) = n(i) + r.t(k) - r.t(k-1); end
end
label = {'schedule', 'voltage', 'temperature', 'plating'};
s = strjoin(label(n > 60), ' + ');
end
