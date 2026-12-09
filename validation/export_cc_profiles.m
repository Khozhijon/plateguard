function export_cc_profiles(cRates, Rint, tag)
%EXPORT_CC_PROFILES Constant-current charges of the SPM for the PyBaMM cross-check.
%   Isothermal 25 degC, lumped resistances switched OFF (Rohm = Rsep = 0) so
%   that compare_pybamm.py can calibrate them against the PyBaMM DFN model.
%   Writes validation/spm_cc_<c>C<tag>.csv with columns t_s, SOC, V, anode_V.
%   Rint (optional) overrides the inter-layer electrolyte resistance.
if nargin < 1, cRates = [0.5 1 2]; end
if nargin < 3, tag = ''; end
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, '..', 'src'));
p = cell_params(25);
p.th.Cc = 1e9; p.th.Cs = 1e9;      % freeze temperature (PyBaMM Chen2020 is isothermal)
p.Rohm = 0; p.Rsep = 0;
if nargin >= 2 && ~isempty(Rint), p.Rint = Rint; end
for c = cRates
    I  = c * p.C1;
    x0 = init_state(p, 0.10);
    opt = odeset('RelTol', 1e-6, 'AbsTol', 1e-4, 'MaxStep', 10, ...
                 'Events', @(t, x) stopper(x, I, p));
    [t, X] = ode45(@(t, x) spm_cell(x, I, p), [0 4 * 3600 / c], x0(1:p.nx-1), opt);
    Y = zeros(numel(t), 3);
    for k = 1:numel(t)
        [~, y] = spm_cell(X(k, :)', I, p);
        Y(k, :) = [y(2), y(1), y(3)];
    end
    fn = fullfile(here, sprintf('spm_cc_%gC%s.csv', c, tag));
    fid = fopen(fn, 'w'); fprintf(fid, 't_s,SOC,V,anode_V\n');
    fprintf(fid, '%.3f,%.6f,%.6f,%.6f\n', [t, Y]');
    fclose(fid);
    fprintf('wrote %s (%d rows)\n', fn, numel(t));
end
end

function [v, term, dir] = stopper(x, I, p)
[~, y] = spm_cell(x, I, p);
v = [y(2) - 0.80; y(1) - 4.25]; term = [1; 1]; dir = [1; 1];
end
