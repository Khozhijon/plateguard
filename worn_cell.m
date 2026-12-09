function worn_cell(Tamb_C)
%WORN_CELL The one worn cell shown in the README and the video.
%   worn_cell          25 degC
%   worn_cell(10)      the same cell in the cold
%   Plain CC-CV and the governor (back-off 9 mV + 0.35 R I) on a cell that differs from
%   the charger's model. MATLAB paths without sensor noise; in MATLAB the
%   Simulink model FastChargeObserver is also run, with its noisy sensors.
%   Writes results/worn_cell_<T>C.md.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'), fullfile(root, 'simulink'));
m = struct('Dn', 0.85, 'Dp', 1, 'kn', 0.80, 'kp', 1, 'Rohm', 1.15, 'Rsep', 1.15, 'cap', 0.94);
if nargin < 1, Tamb_C = 25; end
p = cell_params(Tamb_C);
real = perturb_cell(p, m);
gov = make_protocol('governor'); gov.boP = 0.009; gov.boF = 0.35;
% the fastest plain CC-CV (steps of 0.01C) that does not plate this cell
for rate = 0.60:-0.01:0.10
    safe = sim_charge_feedback(make_protocol('cccv', [], rate), real, p, 'ideal', 0.02, zeros(10, 3));
    if safe.marginMin_mV >= 0, break; end
end
runs = {'CC-CV 0.59C', make_protocol('cccv', [], 0.59), 'ideal';
        sprintf('CC-CV %.2fC (fastest safe)', rate), make_protocol('cccv', [], rate), 'ideal';
        'Governor on its own model', gov, 'model';
        'Governor on the estimator', gov, 'observer'};
if exist('OCTAVE_VERSION', 'builtin'), tool = ['GNU Octave ' OCTAVE_VERSION()]; else, tool = ['MATLAB ' version('-release')]; end
fid = fopen(fullfile(root, 'results', sprintf('worn_cell_%dC.md', Tamb_C)), 'w');
fprintf(fid, '# One worn cell, %d degC coolant\n\nComputed with %s.\n\n', Tamb_C, tool);
fprintf(fid, '| Charger | Time [min] | Lowest true anode potential [mV] |\n|---|---|---|\n');
for k = 1:size(runs, 1)
    r = sim_charge_feedback(runs{k, 2}, real, p, runs{k, 3}, 0.02, zeros(10, 3));
    fprintf('%-28s %6.1f min  lowest anode potential %6.1f mV\n', runs{k, 1}, r.time_min, r.marginMin_mV);
    fprintf(fid, '| %s (no sensor noise) | %.1f | %.1f |\n', runs{k, 1}, r.time_min, r.marginMin_mV);
end
if ~exist('OCTAVE_VERSION', 'builtin')
    s = sim_observer_simulink([], [], Tamb_C);
    fprintf('%-28s %6.1f min  lowest anode potential %6.1f mV\n', 'Simulink, noisy sensors', s.time_min, s.marginMin_mV);
    fprintf(fid, '| FastChargeObserver.slx, noisy sensors | %.1f | %.1f |\n', s.time_min, s.marginMin_mV);
end
fclose(fid);
end
