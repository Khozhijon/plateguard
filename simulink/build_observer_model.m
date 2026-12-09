function mdl = build_observer_model(saveDir)
%BUILD_OBSERVER_MODEL Create FastChargeObserver.slx: the buildable charger.
%   FastChargeSPM.slx lets the governor see inside the cell. Here it cannot:
%     Cell       the "real" cell (parameters pTrue, may differ from the model)
%     Sensors    current, terminal voltage, can temperature, with noise, 1 Hz
%     Estimator  observer_step (nominal model + Kalman filter), MATLAB Function
%                block with its state in a Unit Delay
%     Charger    the same native-block governor, fed with the estimate
%   Variables come from observer_setup. Run from the repository root:
%   addpath(genpath(pwd)); build_observer_model

if nargin < 1, saveDir = fileparts(mfilename('fullpath')); end
base = build_fastcharge_model(saveDir);
close_system(base, 0);
mdl = 'FastChargeObserver';
if bdIsLoaded(mdl), close_system(mdl, 0); end
slx = fullfile(saveDir, [mdl '.slx']);
if exist(slx, 'file'), delete(slx); end
load_system(fullfile(saveDir, [base '.slx']));
observer_setup();
save_system(base, slx);               % copy of the base diagram under a new name

%% The real cell gets its own parameters
fcn = [mdl '/Cell/SPM_thermal'];
rt = sfroot;
ch = rt.find('-isa', 'Stateflow.EMChart', 'Path', fcn);
ch.Script = sprintf(['function [dx, y] = spm_block(x, I, pTrue)\n' ...
    '%%#codegen\n' ...
    '%% The real cell: same physics, parameters the charger does not know\n' ...
    '[dx, y] = spm_cell(x, I, pTrue);\n']);
d = ch.find('-isa', 'Stateflow.Data', 'Name', 'pTrue');
d.Scope = 'Parameter';
d.Tunable = false;
set_param([mdl '/Cell/x'], 'InitialCondition', 'x0true');
set_param(mdl, 'StopTime', '21600');         % cold charges take close to 3 h
set_param(mdl, 'InitFcn', 'if ~exist(''pTrue'', ''var''), observer_setup(); end');

%% Sensors and estimator
delete_line(mdl, 'Cell/1', 'Charger/1');
est = [mdl '/Estimator'];
add_block('built-in/Subsystem', est, 'Position', [200 290 340 370]);
names = {'I', 'V', 'Ts'};
add_block('built-in/Inport', [est '/I_A'], 'Position', [30 58 60 72]);
add_block('built-in/Inport', [est '/y_cell'], 'Position', [30 138 60 152]);
add_block('simulink/Signal Routing/Demux', [est '/Demux'], 'Outputs', '9', ...
    'Position', [100 100 105 260]);
add_line(est, 'y_cell/1', 'Demux/1');
for k = [2 3 4 6 7 8 9]
    add_block('simulink/Sinks/Terminator', sprintf('%s/U%d', est, k), ...
        'Position', [130 80+22*k 145 92+22*k]);
    add_line(est, sprintf('Demux/%d', k), sprintf('U%d/1', k));
end
src = {'I_A/1', 'Demux/1', 'Demux/5'};
add_block('simulink/Signal Routing/Mux', [est '/meas'], 'Inputs', '3', 'Position', [420 60 425 240]);
for k = 1:3
    y0 = 20 + 70 * k;
    add_block('simulink/Sources/Random Number', sprintf('%s/noise %s', est, names{k}), ...
        'Mean', '0', 'Variance', sprintf('(noiseSd(%d))^2', k), 'Seed', sprintf('%d', 100 + k), ...
        'SampleTime', '1', 'Position', [180 y0+30 220 y0+55]);
    add_block('simulink/Math Operations/Sum', sprintf('%s/add %s', est, names{k}), ...
        'Inputs', '++', 'Position', [260 y0 280 y0+20]);
    add_block('simulink/Discrete/Zero-Order Hold', sprintf('%s/sample %s', est, names{k}), ...
        'SampleTime', '1', 'Position', [320 y0-5 360 y0+25]);
    add_line(est, src{k}, sprintf('add %s/1', names{k}), 'autorouting', 'on');
    add_line(est, sprintf('noise %s/1', names{k}), sprintf('add %s/2', names{k}), 'autorouting', 'on');
    add_line(est, sprintf('add %s/1', names{k}), sprintf('sample %s/1', names{k}));
    add_line(est, sprintf('sample %s/1', names{k}), sprintf('meas/%d', k), 'autorouting', 'on');
end
kf = [est '/model + Kalman filter'];
add_block('simulink/User-Defined Functions/MATLAB Function', kf, 'Position', [500 90 660 210]);
ch = rt.find('-isa', 'Stateflow.EMChart', 'Path', kf);
ch.Script = sprintf(['function [zNext, yEst] = estimator_block(z, meas, p)\n' ...
    '%%#codegen\n' ...
    '%% See src/observer_step.m\n' ...
    '[zNext, yEst] = observer_step(z, meas, p, 1);\n']);
d = ch.find('-isa', 'Stateflow.Data', 'Name', 'p');
d.Scope = 'Parameter';
d.Tunable = false;
add_block('simulink/Discrete/Unit Delay', [est '/z'], 'InitialCondition', 'z0', ...
    'SampleTime', '1', 'Position', [560 250 600 290], 'Orientation', 'left');
add_block('built-in/Outport', [est '/y_est'], 'Position', [740 178 770 192]);
add_line(est, 'z/1', 'model + Kalman filter/1', 'autorouting', 'on');
add_line(est, 'meas/1', 'model + Kalman filter/2', 'autorouting', 'on');
add_line(est, 'model + Kalman filter/1', 'z/1', 'autorouting', 'on');
add_line(est, 'model + Kalman filter/2', 'y_est/1', 'autorouting', 'on');

add_line(mdl, 'Charger/1', 'Estimator/1', 'autorouting', 'on');
add_line(mdl, 'Cell/1', 'Estimator/2', 'autorouting', 'on');
add_line(mdl, 'Estimator/1', 'Charger/1', 'autorouting', 'on');

%% Plot the true and the estimated anode potential together
delete_line(mdl, 'V to mV/1', 'Scope/3');
add_block('simulink/Signal Routing/Selector', [mdl '/pick margin'], 'IndexParamArray', {'3'}, ...
    'InputPortWidth', '9', 'Position', [420 300 460 330]);
add_block('simulink/Math Operations/Gain', [mdl '/est to mV'], 'Gain', '1000', ...
    'Position', [500 300 540 330]);
add_block('simulink/Signal Routing/Mux', [mdl '/true+est'], 'Inputs', '2', 'Position', [820 215 825 275]);
add_line(mdl, 'Estimator/1', 'pick margin/1', 'autorouting', 'on');
add_line(mdl, 'pick margin/1', 'est to mV/1');
set_param(add_line(mdl, 'V to mV/1', 'true+est/1', 'autorouting', 'on'), 'Name', 'true');
set_param(add_line(mdl, 'est to mV/1', 'true+est/2', 'autorouting', 'on'), 'Name', 'estimated');
add_line(mdl, 'true+est/1', 'Scope/3', 'autorouting', 'on');
try
    sc = get_param([mdl '/Scope'], 'ScopeConfiguration');
    sc.ActiveDisplay = 3;
    sc.Title = 'Anode potential [mV]: true and estimated';
    sc.YLimits = [-20 80];
    sc.ShowLegend = true;
    sc.ActiveDisplay = 4;
    sc.YLimits = [24 45];
catch err
    warning('PlateGuard:scope', 'Scope formatting skipped: %s', err.message);
end

%% Stop when the same charge as 10 -> 80 % of the MODEL capacity is delivered
delete_line(mdl, 'Signals/2', 'SOC >= target/1');
add_block('simulink/Sinks/Terminator', [mdl '/T2'], 'Position', [700 360 715 370], 'ShowName', 'off');
add_line(mdl, 'Signals/2', 'T2/1', 'autorouting', 'on');
add_block('simulink/Math Operations/Gain', [mdl '/A to SOC rate'], 'Gain', '1/(3600*p.Q_Ah)', ...
    'Position', [420 360 470 390]);
add_block('simulink/Continuous/Integrator', [mdl '/charge counter'], 'InitialCondition', '0.10', ...
    'Position', [520 360 550 390]);
add_line(mdl, 'Charger/1', 'A to SOC rate/1', 'autorouting', 'on');
add_line(mdl, 'A to SOC rate/1', 'charge counter/1');
add_line(mdl, 'charge counter/1', 'SOC >= target/1', 'autorouting', 'on');

add_block('simulink/Sinks/To Workspace', [mdl '/estlog'], 'VariableName', 'estlog', ...
    'SaveFormat', 'Structure With Time', 'Position', [420 420 500 450]);
add_line(mdl, 'Estimator/1', 'estlog/1', 'autorouting', 'on');

try
    Simulink.BlockDiagram.arrangeSystem(est);
catch
end
quiet = find_system(est, 'BlockType', 'Terminator');
for k = 1:numel(quiet), set_param(quiet{k}, 'ShowName', 'off'); end
note = find_system(mdl, 'FindAll', 'on', 'type', 'annotation');
if ~isempty(note)
    set_param(note(1), 'Text', 'PlateGuard with sensors only: estimator + governor');
end
tidy_top(mdl);
save_system(mdl);
fprintf('Saved %s\n', slx);
end

function tidy_top(mdl)
% Show the loop Cell -> sensors/Estimator -> Charger, with everything that only
% watches it in one subsystem.
watch = {'Mux', 'simlog', 'Signals', 'Scope', 'V to mV', 'K to degC', 'true+est', ...
         'pick margin', 'est to mV', 'A to SOC rate', 'charge counter', 'SOC >= target', ...
         'Stop', 'T2', 'T5', 'T6', 'T7', 'T8', 'T9', 'estlog'};
h = zeros(1, numel(watch));
for k = 1:numel(watch), h(k) = get_param([mdl '/' watch{k}], 'Handle'); end
Simulink.BlockDiagram.createSubsystem(h, 'Name', 'Scope, log and stop');
set_param([mdl '/Charger'], 'Position', [140 120 320 220]);
set_param([mdl '/Cell'], 'Position', [520 120 700 220]);
set_param([mdl '/Estimator'], 'Position', [330 320 510 420], 'Orientation', 'left');
set_param([mdl '/Scope, log and stop'], 'Position', [880 120 1060 220]);
lines = find_system(mdl, 'SearchDepth', 1, 'FindAll', 'on', 'type', 'line');
try
    Simulink.BlockDiagram.routeLine(lines);
catch err
    warning('PlateGuard:route', 'Line routing skipped: %s', err.message);
end
end
