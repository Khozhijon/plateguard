function out = compare_optimizer(maxIter)
%COMPARE_OPTIMIZER fmincon without the AI's help.
%   Starts from a slow protocol that meets every limit (0.4C in six evenly
%   spaced stages: no AI seed, no AI breakpoints) and reports time and number
%   of simulations, to compare with the AI loop (37 candidates = 74
%   simulations in 11 rounds).
if nargin < 1, maxIter = 30; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
socBreak = [0.10 0.22 0.34 0.46 0.58 0.70];
[best, hist] = optimize_mscc(socBreak, 0.4 * ones(1, 6), [25 35], maxIter);
out = best;
out.nSimulations = 2 * size(hist, 1);
n = numel(socBreak);
ok = hist(:, n+2) <= 0.25 & hist(:, n+3) <= 0.5;
t = hist(:, n+1); t(~ok) = Inf;
bestSoFar = cummin(t);
out.after74_min = bestSoFar(min(37, numel(bestSoFar)));
fid = fopen(fullfile(root, 'results', 'optimizer_comparison.md'), 'w');
fprintf(fid, '| Method | Simulations | Best feasible worst-case time [min] |\n|---|---|---|\n');
fprintf(fid, '| AI design loop (rounds 1-11) | 74 | 52.7 |\n');
fprintf(fid, '| fmincon from 0.4C, even stages, first 74 simulations | 74 | %s |\n', minutes(out.after74_min));
fprintf(fid, '| fmincon from 0.4C, even stages, to the end | %d | %s |\n', out.nSimulations, minutes(bestSoFar(end)));
fclose(fid);
fprintf('fmincon from scratch: %s min after %d simulations (%s min after 74)\n', ...
    minutes(bestSoFar(end)), out.nSimulations, minutes(out.after74_min));
end

function s = minutes(t)
if isfinite(t), s = sprintf('%.1f', t); else, s = 'none feasible'; end
end
