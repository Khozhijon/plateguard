function best = optimize_from_ai(maxIter)
%OPTIMIZE_FROM_AI Refine the AI's best protocol with fmincon (sqp in Octave).
%   Reads ai/best_ai_protocol.json, writes results/optimized_mscc.json.
if nargin < 1, maxIter = 8; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
ai = jsondecode(fileread(fullfile(root, 'ai', 'best_ai_protocol.json')));
[best, hist] = optimize_mscc(ai.socBreak, ai.cRate, [25 35], maxIter);
best.seed = ai.id;
best.nSimulations = 2 * size(hist, 1);
if ~exist(fullfile(root, 'results'), 'dir'), mkdir(fullfile(root, 'results')); end
fid = fopen(fullfile(root, 'results', 'optimized_mscc.json'), 'w');
fprintf(fid, '%s', jsonencode(best));
fclose(fid);
fprintf('AI seed %.2f min -> optimised %.2f min (feasible=%d, %d simulations)\n', ...
    ai.worstTime_min, best.worstTime_min, best.feasible, best.nSimulations);
end
