function r = sim_charge_simulink(pr, Tamb_C, soc0, socEnd)
%SIM_CHARGE_SIMULINK Run FastChargeSPM.slx and return the same struct as sim_charge.
%   r = sim_charge_simulink(pr, Tamb_C, soc0, socEnd)
if nargin < 2 || isempty(Tamb_C), Tamb_C = 25; end
if nargin < 3 || isempty(soc0),   soc0 = 0.10; end
if nargin < 4 || isempty(socEnd), socEnd = 0.80; end

mdl = 'FastChargeSPM';
if ~bdIsLoaded(mdl)
    if exist([mdl '.slx'], 'file') ~= 4, build_fastcharge_model(); end
    load_system(mdl);
end
fastcharge_setup(pr, Tamb_C, soc0, socEnd);
p  = evalin('base', 'p');
so = sim(mdl, 'ReturnWorkspaceOutputs', 'on');
L  = so.get('simlog');
Y  = L.signals.values;            % [I, V, SOC, margin, Tc, Ts, Qgen, OCV, eta_n, eta_p]
% The Cell output is a column signal, so To Workspace logs it as 10-by-1-by-N.
if ndims(Y) == 3, Y = permute(Y, [3 1 2]); end

r.name   = [pr.name ' (Simulink)'];
r.pr     = pr;
r.t      = L.time;
r.I      = Y(:, 1);
r.V      = Y(:, 2);
r.SOC    = Y(:, 3);
r.margin = Y(:, 4);
r.TcC    = Y(:, 5) - 273.15;
r.TsC    = Y(:, 6) - 273.15;
r.Qgen   = Y(:, 7);
r.m      = charge_metrics(r, p, socEnd);
end
