function mdl = build_fastcharge_model(saveDir)
%BUILD_FASTCHARGE_MODEL Create FastChargeSPM.slx programmatically.
%   The model has two subsystems:
%     Cell     Single Particle Model + two-state thermal model
%              (MATLAB Function block calling spm_cell + vector Integrator)
%     Charger  plating-aware governor built from native blocks:
%              1-D Lookup Table (current schedule), Sum, Gain, MinMax and a
%              limited Integrator, plus a current-proportional plating back-off
%              (Math Function, Product, Gain). CC-CV, multi-stage CC and the closed-loop
%              governor are all parameter sets of the same diagram.
%   Only MATLAB + Simulink are needed (works in MATLAB Online basic).
%
%   Run from the repository root:  addpath(genpath(pwd)); build_fastcharge_model

if nargin < 1, saveDir = fileparts(mfilename('fullpath')); end
mdl = 'FastChargeSPM';
if bdIsLoaded(mdl), close_system(mdl, 0); end
slx = fullfile(saveDir, [mdl '.slx']);
if exist(slx, 'file'), delete(slx); end   % rebuild without a name-shadowing warning
new_system(mdl);
fastcharge_setup();   % defines p, pr, x0c, socEnd, BIG, lutBreak, lutCurrent

set_param(mdl, 'Solver', 'ode15s', 'StopTime', '7200', 'MaxStep', '5', ...
    'RelTol', '1e-5', 'InitFcn', 'if ~exist(''p'', ''var''), fastcharge_setup(); end');

%% ---------------- Cell subsystem ----------------
cell = [mdl '/Cell'];
add_block('built-in/Subsystem', cell, 'Position', [420 140 560 220]);
add_block('built-in/Inport',  [cell '/I_A'],  'Position', [40 128 70 142]);
add_block('built-in/Outport', [cell '/y'],    'Position', [520 68 550 82]);
add_block('simulink/Continuous/Integrator', [cell '/x'], ...
    'InitialCondition', 'x0c', 'Position', [380 160 420 200]);
fcn = [cell '/SPM_thermal'];
add_block('simulink/User-Defined Functions/MATLAB Function', fcn, ...
    'Position', [180 60 320 200]);
rt = sfroot;
ch = rt.find('-isa', 'Stateflow.EMChart', 'Path', fcn);
ch.Script = sprintf(['function [dx, y] = spm_block(x, I, p)\n' ...
    '%%#codegen\n' ...
    '%% Single Particle Model + thermal model, see src/spm_cell.m\n' ...
    '%% y = [V; SOC; margin; Tcore; Tsurf; Qgen; OCV; eta_n; eta_p]\n' ...
    '[dx, y] = spm_cell(x, I, p);\n']);
d = ch.find('-isa', 'Stateflow.Data', 'Name', 'p');
d.Scope = 'Parameter';
d.Tunable = false;
add_line(cell, 'x/1', 'SPM_thermal/1', 'autorouting', 'on');
add_line(cell, 'I_A/1', 'SPM_thermal/2', 'autorouting', 'on');
add_line(cell, 'SPM_thermal/1', 'x/1', 'autorouting', 'on');
add_line(cell, 'SPM_thermal/2', 'y/1', 'autorouting', 'on');

%% ---------------- Charger subsystem ----------------
chg = [mdl '/Charger'];
add_block('built-in/Subsystem', chg, 'Position', [120 140 260 220]);
add_block('built-in/Inport',  [chg '/y'],   'Position', [30 200 60 214]);
add_block('built-in/Outport', [chg '/I_A'], 'Position', [980 200 1010 214]);
add_block('simulink/Signal Routing/Demux', [chg '/Demux'], 'Outputs', '9', ...
    'Position', [100 120 105 300]);
for k = 5:9
    add_block('simulink/Sinks/Terminator', sprintf('%s/T%d', chg, k), ...
        'Position', [140 120+20*k 155 130+20*k]);
    add_line(chg, sprintf('Demux/%d', k), sprintf('T%d/1', k));
end
add_line(chg, 'y/1', 'Demux/1');

% Limit 1: follow the current schedule  kr * (Ilim(SOC) - I)
add_block('simulink/Lookup Tables/1-D Lookup Table', [chg '/Ilim(SOC)'], ...
    'BreakpointsForDimension1', 'lutBreak', 'Table', 'lutCurrent', ...
    'InterpMethod', 'Flat', 'ExtrapMethod', 'Clip', 'Position', [260 30 320 70]);
add_block('simulink/Math Operations/Sum', [chg '/eI'], 'Inputs', '+-', 'Position', [380 40 400 60]);
add_block('simulink/Math Operations/Gain', [chg '/kr'], 'Gain', 'pr.kr', 'Position', [440 35 480 65]);
add_line(chg, 'Demux/2', 'Ilim(SOC)/1', 'autorouting', 'on');
add_line(chg, 'Ilim(SOC)/1', 'eI/1');
add_line(chg, 'eI/1', 'kr/1');

% Limits 2-4: voltage, core temperature, plating margin
lim = struct( ...
    'name', {'V', 'T', 'P'}, ...
    'sig',  {1, 4, 3}, ...               % Demux port
    'ref',  {'p.lim.Vmax', 'p.lim.Tmax - pr.boT', 'p.lim.margin + pr.boP'}, ...
    'sign', {'+-', '+-', '-+-'}, ...     % (ref - V), (ref - T), (margin - ref - boF*R*I)
    'gain', {'pr.kV', 'pr.kT', 'pr.kP'}, ...
    'en',   {'pr.enV', 'pr.enT', 'pr.enP'});
for k = 1:3
    L = lim(k); y0 = 110 + 90 * k;
    add_block('simulink/Sources/Constant', [chg '/' L.name 'ref'], 'Value', L.ref, ...
        'Position', [200 y0 340 y0+20]);   % wide enough to show the expression
    add_block('simulink/Math Operations/Sum', [chg '/e' L.name], 'Inputs', L.sign, ...
        'Position', [380 y0+10 400 y0+30]);
    add_block('simulink/Math Operations/Gain', [chg '/k' L.name], 'Gain', L.gain, ...
        'Position', [440 y0+5 480 y0+35]);
    add_block('simulink/Sources/Constant', [chg '/off' L.name], ...
        'Value', ['(1 - ' L.en ') * BIG'], 'Position', [390 y0+45 510 y0+65]);
    add_block('simulink/Math Operations/Sum', [chg '/s' L.name], 'Inputs', '++', ...
        'Position', [540 y0+10 560 y0+30]);
    add_line(chg, [L.name 'ref/1'], ['e' L.name '/1']);
    add_line(chg, sprintf('Demux/%d', L.sig), ['e' L.name '/2'], 'autorouting', 'on');
    add_line(chg, ['e' L.name '/1'], ['k' L.name '/1']);
    add_line(chg, ['k' L.name '/1'], ['s' L.name '/1']);
    add_line(chg, ['off' L.name '/1'], ['s' L.name '/2'], 'autorouting', 'on');
end
% Sum '-+-' of the plating loop has inputs (ref, margin, boF*R*I).
% Current-proportional back-off: boF * Rsep * fr(Tcore) * I, with
% fr = exp(EaR/Rg * (1/Tcore - 1/Tref)) (see charger_law.m).
add_block('simulink/Math Operations/Math Function', [chg '/1 over T'], ...
    'Operator', 'reciprocal', 'Position', [200 480 240 510]);
add_block('simulink/Math Operations/Bias', [chg '/minus 1 over Tref'], ...
    'Bias', '-1/p.Tref', 'Position', [270 480 330 510]);
add_block('simulink/Math Operations/Gain', [chg '/EaR over Rg'], ...
    'Gain', 'p.EaR/p.Rg', 'Position', [360 480 420 510]);
add_block('simulink/Math Operations/Math Function', [chg '/exp'], ...
    'Operator', 'exp', 'Position', [450 480 490 510]);
add_block('simulink/Sources/Constant', [chg '/cold floor'], ...
    'Value', 'double(~p.warmCredit)', 'Position', [420 530 520 550]);
add_block('simulink/Math Operations/MinMax', [chg '/fr'], 'Function', 'max', ...
    'Inputs', '2', 'Position', [540 485 570 545]);
add_block('simulink/Math Operations/Product', [chg '/R times I'], ...
    'Inputs', '**', 'Position', [610 490 640 530]);
add_block('simulink/Math Operations/Gain', [chg '/boF Rsep'], ...
    'Gain', 'pr.boF*p.Rsep', 'Position', [670 495 750 525]);
add_line(chg, 'Demux/4', '1 over T/1', 'autorouting', 'on');
add_line(chg, '1 over T/1', 'minus 1 over Tref/1');
add_line(chg, 'minus 1 over Tref/1', 'EaR over Rg/1');
add_line(chg, 'EaR over Rg/1', 'exp/1');
add_line(chg, 'exp/1', 'fr/1', 'autorouting', 'on');
add_line(chg, 'cold floor/1', 'fr/2', 'autorouting', 'on');
add_line(chg, 'fr/1', 'R times I/1', 'autorouting', 'on');
add_line(chg, 'R times I/1', 'boF Rsep/1');
add_line(chg, 'boF Rsep/1', 'eP/3', 'autorouting', 'on');

add_block('simulink/Math Operations/MinMax', [chg '/min-select'], 'Function', 'min', ...
    'Inputs', '4', 'Position', [660 120 700 320]);
add_block('simulink/Continuous/Integrator', [chg '/I_cmd'], 'InitialCondition', '0', ...
    'LimitOutput', 'on', 'UpperSaturationLimit', 'p.lim.Imax', ...
    'LowerSaturationLimit', '0', 'Position', [780 190 820 230]);
add_line(chg, 'kr/1', 'min-select/1', 'autorouting', 'on');
add_line(chg, 'sV/1', 'min-select/2', 'autorouting', 'on');
add_line(chg, 'sT/1', 'min-select/3', 'autorouting', 'on');
add_line(chg, 'sP/1', 'min-select/4', 'autorouting', 'on');
add_line(chg, 'min-select/1', 'I_cmd/1');
add_line(chg, 'I_cmd/1', 'I_A/1');
add_line(chg, 'I_cmd/1', 'eI/2', 'autorouting', 'on');
add_line(chg, 'I_cmd/1', 'R times I/2', 'autorouting', 'on');

%% ---------------- Top level: loop, logging, stop ----------------
add_line(mdl, 'Charger/1', 'Cell/1', 'autorouting', 'on');
add_line(mdl, 'Cell/1', 'Charger/1', 'autorouting', 'on');

add_block('simulink/Signal Routing/Mux', [mdl '/Mux'], 'Inputs', '2', ...
    'Position', [660 60 665 120]);
add_block('simulink/Sinks/To Workspace', [mdl '/simlog'], 'VariableName', 'simlog', ...
    'SaveFormat', 'Structure With Time', 'Position', [720 75 800 105]);
add_line(mdl, 'Charger/1', 'Mux/1', 'autorouting', 'on');
add_line(mdl, 'Cell/1', 'Mux/2', 'autorouting', 'on');
add_line(mdl, 'Mux/1', 'simlog/1');

add_block('simulink/Signal Routing/Demux', [mdl '/Signals'], 'Outputs', '9', ...
    'Position', [640 160 645 400]);
add_line(mdl, 'Cell/1', 'Signals/1', 'autorouting', 'on');
add_block('simulink/Sinks/Scope', [mdl '/Scope'], 'NumInputPorts', '4', ...
    'Position', [880 160 920 300]);
add_line(mdl, 'Charger/1', 'Scope/1', 'autorouting', 'on');   % current [A]
add_line(mdl, 'Signals/1', 'Scope/2', 'autorouting', 'on');   % voltage [V]
add_block('simulink/Math Operations/Gain', [mdl '/V to mV'], 'Gain', '1000', ...
    'Position', [720 215 760 245]);
add_block('simulink/Math Operations/Bias', [mdl '/K to degC'], 'Bias', '-273.15', ...
    'Position', [720 255 760 285]);
add_line(mdl, 'Signals/3', 'V to mV/1', 'autorouting', 'on');     % plating margin
add_line(mdl, 'V to mV/1', 'Scope/3', 'autorouting', 'on');
add_line(mdl, 'Signals/4', 'K to degC/1', 'autorouting', 'on');   % core temperature
add_line(mdl, 'K to degC/1', 'Scope/4', 'autorouting', 'on');
format_scope([mdl '/Scope']);
add_block('simulink/Logic and Bit Operations/Compare To Constant', [mdl '/SOC >= target'], ...
    'relop', '>=', 'const', 'socEnd', 'Position', [720 330 800 360]);
add_block('simulink/Sinks/Stop Simulation', [mdl '/Stop'], 'Position', [860 330 890 360]);
add_line(mdl, 'Signals/2', 'SOC >= target/1', 'autorouting', 'on');
add_line(mdl, 'SOC >= target/1', 'Stop/1');
for k = [5 6 7 8 9]
    add_block('simulink/Sinks/Terminator', sprintf('%s/T%d', mdl, k), ...
        'Position', [700 380+20*k 715 390+20*k]);
    add_line(mdl, sprintf('Signals/%d', k), sprintf('T%d/1', k));
end

add_block('built-in/Note', [mdl '/PlateGuard: plating-aware fast charging (SPM + thermal + governor)'], ...
    'Position', [120 40]);

try
    Simulink.BlockDiagram.arrangeSystem(chg);
    Simulink.BlockDiagram.arrangeSystem(cell);
catch
    % arrangeSystem needs R2023a or newer; the manual positions are fine.
end

% Hide labels that only add clutter (terminators, and the error/gain/offset sums).
quiet = [find_system(mdl, 'BlockType', 'Terminator'); {[mdl '/V to mV']; [mdl '/K to degC']}; ...
         find_system(chg, 'BlockType', 'Sum'); find_system(chg, 'BlockType', 'Gain')];
for k = 1:numel(quiet), set_param(quiet{k}, 'ShowName', 'off'); end

save_system(mdl, fullfile(saveDir, [mdl '.slx']));
fprintf('Saved %s\n', fullfile(saveDir, [mdl '.slx']));
end

function format_scope(blk)
% One titled display per signal.
try
    sc = get_param(blk, 'ScopeConfiguration');
    sc.LayoutDimensions = [4 1];
    titles = {'Charging current [A]', 'Terminal voltage [V]', ...
              'Anode potential [mV]  (below 0 = lithium plating)', 'Core temperature [degC]'};
    limits = {[0 14], [3.2 4.25], [0 60], [24 45]};
    for k = 1:4
        sc.ActiveDisplay = k;
        sc.Title = titles{k};
        sc.YLimits = limits{k};
        sc.ShowGrid = true;
    end
catch err
    warning('PlateGuard:scope', 'Scope formatting skipped: %s', err.message);
end
end
