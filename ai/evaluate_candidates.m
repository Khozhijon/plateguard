function T = evaluate_candidates(roundFile, ambients, outDir, tweak)
%EVALUATE_CANDIDATES Tool used by the generative-AI design agent.
%   T = evaluate_candidates('ai/candidates/round1.json')
%   T = evaluate_candidates(file, [25 35])
%   T = evaluate_candidates(file, [], outDir, struct('Rsep', 0.00944))
%   Committed results are never overwritten: if <round>_results.json exists and
%   no outDir is given, the new files go to ai/rerun/. tweak replaces fields of
%   cell_params (used to reproduce rounds scored on an earlier model).
%
%   The agent (Claude Code) writes candidate multi-stage charging protocols as
%   JSON: [{"id": "...", "rationale": "...", "socBreak": [...], "cRate": [...]}].
%   This function simulates every candidate at every ambient temperature,
%   checks the safety limits and writes a ranked leaderboard next to the input
%   (<round>_results.json and <round>_results.md) for the agent to read before
%   it proposes the next round.
%
%   Ranking: feasible in all ambients first, then by worst-case charge time.

if nargin < 2 || isempty(ambients), ambients = [25 35]; end
if nargin < 3, outDir = ''; end
if nargin < 4, tweak = struct(); end
C = jsondecode(fileread(roundFile));
if ~iscell(C), C = num2cell(C); end

rows = struct('id', {}, 'rationale', {}, 'socBreak', {}, 'cRate', {}, ...
              'feasibleAll', {}, 'worstTime_min', {}, 'perAmbient', {});
for i = 1:numel(C)
    c  = C{i};
    pr = make_protocol('mscc', c.socBreak, c.cRate);
    pr.name = c.id;
    per = struct('Tamb_C', {}, 'time_min', {}, 'TcMax_C', {}, ...
                 'marginMin_mV', {}, 'platingExp', {}, 'feasible', {}, ...
                 'socAtMinMargin', {}, 'socAtTcMax', {}, 'stageMargin_mV', {});
    for a = ambients
        q = cell_params(a);
        for f = fieldnames(tweak)', q.(f{1}) = tweak.(f{1}); end
        r = sim_charge(pr, q);
        tCh = r.m.tCharge_min; if ~isfinite(tCh), tCh = 1e6; end   % never finished: keep the JSON valid
        per(end+1) = struct('Tamb_C', a, 'time_min', tCh, ...
            'TcMax_C', r.m.TcMax_C, 'marginMin_mV', r.m.marginMin_mV, ...
            'platingExp', r.m.platingExp, 'feasible', r.m.feasible, ...
            'socAtMinMargin', r.m.socAtMinMargin, 'socAtTcMax', r.m.socAtTcMax, ...
            'stageMargin_mV', stage_margins(r, pr)); %#ok<AGROW>
    end
    rows(end+1) = struct('id', c.id, 'rationale', c.rationale, ...
        'socBreak', c.socBreak(:)', 'cRate', c.cRate(:)', ...
        'feasibleAll', all([per.feasible]), ...
        'worstTime_min', max([per.time_min]), 'perAmbient', per); %#ok<AGROW>
    fprintf('%-22s feasible=%d  worst time=%.1f min\n', c.id, rows(end).feasibleAll, rows(end).worstTime_min);
end

% Rank: feasible first, then fastest worst case
key = [~[rows.feasibleAll]' , [rows.worstTime_min]'];
[~, order] = sortrows(key);
T = rows(order);

[folder, base] = fileparts(roundFile);
if ~isempty(outDir)
    folder = outDir;
elseif exist(fullfile(folder, [base '_results.json']), 'file')
    folder = fullfile(fileparts(mfilename('fullpath')), 'rerun');
    fprintf('Committed results kept; writing to %s\n', folder);
end
if ~isempty(folder) && ~exist(folder, 'dir'), mkdir(folder); end
fid = fopen(fullfile(folder, [base '_results.json']), 'w');
fprintf(fid, '%s', jsonencode(T));
fclose(fid);

fid = fopen(fullfile(folder, [base '_results.md']), 'w');
fprintf(fid, '# Results for %s\n\n', base);
fprintf(fid, 'Limits: V <= 4.2 V, core T <= 45 degC, anode potential >= +10 mV. Charge 10 -> 80 %% SOC.\n\n');
hdr = '| rank | id | feasible | worst time [min] |';
for a = ambients
    hdr = [hdr sprintf(' %g degC: time / Tmax (at SOC) / min margin mV (at SOC) |', a)]; %#ok<AGROW>
end
fprintf(fid, '%s\n|%s\n', hdr, repmat('---|', 1, 4 + numel(ambients)));
for k = 1:numel(T)
    fprintf(fid, '| %d | %s | %s | %.1f |', k, T(k).id, yesno(T(k).feasibleAll), T(k).worstTime_min);
    for j = 1:numel(T(k).perAmbient)
        q = T(k).perAmbient(j);
        fprintf(fid, ' %.1f / %.1f (%.2f) / %.1f (%.2f) |', q.time_min, q.TcMax_C, ...
            q.socAtTcMax, q.marginMin_mV, q.socAtMinMargin);
    end
    fprintf(fid, '\n');
end
fprintf(fid, '\n## Lowest anode potential in each stage [mV] (added after round 2)\n\n');
for k = 1:numel(T)
    fprintf(fid, '- %s:', T(k).id);
    for j = 1:numel(T(k).perAmbient)
        fprintf(fid, ' %g degC [%s]', T(k).perAmbient(j).Tamb_C, ...
            sprintf('%.1f ', T(k).perAmbient(j).stageMargin_mV));
    end
    fprintf(fid, '\n');
end
fclose(fid);
end

function sm = stage_margins(r, pr)
% Minimum margin [mV] inside each schedule stage (NaN if the stage was not reached)
b  = [pr.socBreak, Inf];
sm = nan(1, numel(pr.socBreak));
for k = 1:numel(pr.socBreak)
    in = r.SOC >= b(k) & r.SOC < b(k + 1);
    if any(in), sm(k) = 1e3 * min(r.margin(in)); end
end
end

function s = yesno(b)
if b, s = 'yes'; else, s = 'no'; end
end
