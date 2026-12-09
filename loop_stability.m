function R = loop_stability(writeFiles)
%LOOP_STABILITY How large may the plating-loop gain be in a 1 s charger?
%   R = loop_stability          table of the largest stable kP at 25, 10, 0 degC
%   Linearises the cell at rested states (uniform concentrations, coolant
%   temperature) for SOC 0.1 to 0.8, each with the current the governor draws
%   at that SOC, closes the digital loop (Euler, Ts = 1 s)
%       x(k+1) = x(k) + Ts f(x, I),   I(k+1) = I(k) + Ts kP (h(x, I) - limit)
%   and finds the largest kP with every pole inside the unit circle. With the
%   Control System Toolbox the same limit is also computed as a gain margin of
%   the loop transfer function, and a Nyquist figure is saved to docs/.

if nargin < 1, writeFiles = true; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
Ts = 1;
socs = 0.10:0.10:0.80;
temps = [25 10 0];
R = struct('Tamb_C', {}, 'kPmax', {}, 'socWorst', {}, 'kPmaxToolbox', {});
haveCST = ~exist('OCTAVE_VERSION', 'builtin') && exist('allmargin', 'file') > 0;
fig = [];
if haveCST && writeFiles, fig = figure('Visible', 'off', 'Position', [100 100 1000 360]); end

for it = 1:numel(temps)
    p = cell_params(temps(it));
    g = sim_charge(make_protocol('governor'), p, [], [], 21600);
    best = Inf; bestTb = Inf; socWorst = NaN; worst = {};
    for soc = socs
        I = interp1(g.SOC + (1:numel(g.SOC))' * 1e-12, g.I, soc, 'linear', 'extrap');
        [Ad, Bd, C, D] = linearise(p, soc, max(I, 0.05), Ts);
        k = largest_gain(Ad, Bd, C, D, Ts);
        if k < best, best = k; socWorst = soc; worst = {Ad, Bd, C, D}; end
        if haveCST
            L = -Ts * tf(1, [1 -1], Ts) * ss(Ad, Bd, C, D, Ts);   % loop for kP = 1
            am = allmargin(L);
            gm = am.GainMargin(am.GainMargin > 1);
            if ~isempty(gm), bestTb = min(bestTb, min(gm)); end
        end
    end
    if ~haveCST, bestTb = NaN; end
    R(end+1) = struct('Tamb_C', temps(it), 'kPmax', best, 'socWorst', socWorst, ...
                      'kPmaxToolbox', bestTb); %#ok<AGROW>
    fprintf('%3d degC: largest stable kP %5.1f A/(V s) (worst at SOC %.2f)%s\n', temps(it), best, ...
        socWorst, toolbox_text(bestTb));
    if ~isempty(fig)
        subplot(1, 3, it); hold on; grid on; axis equal
        w = logspace(-3, log10(pi / Ts), 600);
        for kP = [50 10]
            L = -kP * Ts * tf(1, [1 -1], Ts) * ss(worst{:}, Ts);
            h = squeeze(freqresp(L, w));
            plot(real(h), imag(h), 'LineWidth', 1.5);
        end
        plot(-1, 0, 'k+', 'MarkerSize', 12, 'LineWidth', 2);
        xlim([-4.2 0.5]); ylim([-2 2]);
        title(sprintf('%d ^oC, SOC %.1f', temps(it), socWorst));
        xlabel('Real'); if it == 1, ylabel('Imaginary'); end
        if it == 3, legend('k_P = 50', 'k_P = 10', '-1', 'Location', 'southwest'); end
    end
end

if writeFiles
    fid = fopen(fullfile(root, 'results', 'loop_stability.md'), 'w');
    fprintf(fid, '# Largest stable plating-loop gain of a 1 s charger\n\n');
    fprintf(fid, 'The continuous-time governor uses kP = 50 A/(V s); the 1 s charger uses 10 (`src/sampled_gains.m`).\n\n');
    fprintf(fid, '| Coolant | Largest stable kP (poles) | Gain margin of the loop (Control System Toolbox) |\n|---|---|---|\n');
    for q = R
        if isnan(q.kPmaxToolbox), tb = 'needs MATLAB'; else, tb = sprintf('%.1f', q.kPmaxToolbox); end
        fprintf(fid, '| %d degC | %.1f | %s |\n', q.Tamb_C, q.kPmax, tb);
    end
    fclose(fid);
    if ~isempty(fig)
        exportgraphics(fig, fullfile(root, 'docs', 'loop_nyquist.png'), 'Resolution', 150);
        close(fig);
    end
end
end

function s = toolbox_text(k)
if isnan(k), s = ''; else, s = sprintf(', allmargin %.1f', k); end
end

function [Ad, Bd, C, D] = linearise(p, soc, I, Ts)
x = init_state(p, soc); x = x(1:p.nx-1);
n = numel(x);
[f0, y0] = spm_cell(x, I, p);
A = zeros(n); C = zeros(1, n);
for j = 1:n
    h = 1e-4 * max(1, abs(x(j)));
    xp = x; xp(j) = xp(j) + h;
    [f, y] = spm_cell(xp, I, p);
    A(:, j) = (f - f0) / h;
    C(j) = (y(3) - y0(3)) / h;
end
h = 1e-3;
[f, y] = spm_cell(x, I + h, p);
Ad = eye(n) + Ts * A;
Bd = Ts * (f - f0) / h;
D = (y(3) - y0(3)) / h;
end

function k = largest_gain(Ad, Bd, C, D, Ts)
% Bisection on kP: every closed-loop pole inside the unit circle. Conserved
% lithium gives poles exactly at 1, hence the small tolerance.
lo = 0; hi = 1000;
for i = 1:40
    k = 0.5 * (lo + hi);
    M = [Ad, Bd; Ts * k * C, 1 + Ts * k * D];
    if max(abs(eig(M))) < 1 + 1e-6, lo = k; else, hi = k; end
end
k = lo;
end
