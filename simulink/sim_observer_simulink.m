function r = sim_observer_simulink(m, socErr, Tamb_C, backoff_mV, noiseOn, boF, capState)
%SIM_OBSERVER_SIMULINK Run FastChargeObserver.slx for one cell.
%   r = sim_observer_simulink()          the example off-nominal cell
%   r = sim_observer_simulink(m, socErr, Tamb_C, backoff_mV, noiseOn, boF, capState)
if nargin < 1, m = []; end
if nargin < 2, socErr = []; end
if nargin < 3, Tamb_C = []; end
if nargin < 4, backoff_mV = []; end
if nargin < 5, noiseOn = []; end
if nargin < 6, boF = []; end
if nargin < 7, capState = []; end

mdl = 'FastChargeObserver';
if ~bdIsLoaded(mdl)
    if exist([mdl '.slx'], 'file') ~= 4, build_observer_model(); end
    load_system(mdl);
end
observer_setup(m, socErr, Tamb_C, backoff_mV, noiseOn, boF, capState);
so = sim(mdl, 'ReturnWorkspaceOutputs', 'on');
L  = so.get('simlog');
Y  = L.signals.values;
if ndims(Y) == 3, Y = permute(Y, [3 1 2]); end
r.t        = L.time;
r.I        = Y(:, 1);
r.margin   = Y(:, 4);
r.TcC      = Y(:, 6) - 273.15;
r.time_min = r.t(end) / 60;
r.marginMin_mV = 1e3 * min(r.margin);
end
