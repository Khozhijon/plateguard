function C = rescore_all()
%RESCORE_ALL Score every AI design round again and compare with the logged results.
%   The rounds were first scored with GNU Octave. This reruns each one with the
%   model it was scored on and writes ai/rescored/. Rounds 1-5 used the first
%   least-squares fit of the separator resistance (Rsep = 9.04 mOhm; the fit
%   script in validation/ was rerun later and now gives 9.44), rounds 6-11 the
%   current calibrated value (14 mOhm).
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root, 'src'), fullfile(root, 'ai'));
outDir = fullfile(root, 'ai', 'rescored');
if ~exist(outDir, 'dir'), mkdir(outDir); end
C = zeros(0, 5);
for k = 1:11
    base = sprintf('round%d', k);
    tweak = struct();
    if k <= 5, tweak.Rsep = 0.00904; end
    T = evaluate_candidates(fullfile(root, 'ai', 'candidates', [base '.json']), [], outDir, tweak);
    old = jsondecode(fileread(fullfile(root, 'ai', 'candidates', [base '_results.json'])));
    if ~iscell(old), old = num2cell(old); end
    for i = 1:numel(old)
        j = find(strcmp({T.id}, old{i}.id));
        C(end+1, :) = [k, old{i}.worstTime_min, T(j).worstTime_min, ...
                       old{i}.feasibleAll, T(j).feasibleAll]; %#ok<AGROW>
    end
end
fid = fopen(fullfile(outDir, 'comparison.md'), 'w');
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' version()];
else, tool = ['MATLAB ' version()]; end
fprintf(fid, '# Every AI design round, scored again\n\n');
fprintf(fid, ['Logged results (first scored in GNU Octave) against a rerun of ai/rescore_all.m in %s, ' ...
    'each round on the model it was scored on (rounds 1-5: Rsep = 9.04 mOhm; rounds 6-11: 14 mOhm).\n\n'], tool);
fprintf(fid, '| Round | Candidates | Largest time difference [min] | Pass/fail changed |\n|---|---|---|---|\n');
for k = 1:11
    in = C(:, 1) == k;
    fprintf(fid, '| %d | %d | %.2f | %d |\n', k, sum(in), max(abs(C(in, 2) - C(in, 3))), sum(C(in, 4) ~= C(in, 5)));
end
fprintf(fid, '\n%d candidates; largest difference in charge time %.3f min; pass/fail changed in %d.\n', ...
    size(C, 1), max(abs(C(:, 2) - C(:, 3))), sum(C(:, 4) ~= C(:, 5)));
fclose(fid);
fprintf('%d candidates rescored; largest time difference %.2f min; pass/fail changed in %d\n', ...
    size(C, 1), max(abs(C(:, 2) - C(:, 3))), sum(C(:, 4) ~= C(:, 5)));
end
