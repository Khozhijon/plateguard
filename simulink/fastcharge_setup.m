function fastcharge_setup(pr, Tamb_C, soc0, socEnd)
%FASTCHARGE_SETUP Put the variables used by FastChargeSPM.slx in the base workspace.
%   fastcharge_setup()                         plating-aware governor, 25 degC, 10->80 %
%   fastcharge_setup(pr, Tamb_C, soc0, socEnd)
%
%   Variables created: p (cell parameters), pr (protocol), x0c (initial cell
%   state), socEnd, BIG, lutBreak / lutCurrent (schedule lookup table data).

if nargin < 1 || isempty(pr),     pr = make_protocol('governor'); end
if nargin < 2 || isempty(Tamb_C), Tamb_C = 25; end
if nargin < 3 || isempty(soc0),   soc0 = 0.10; end
if nargin < 4 || isempty(socEnd), socEnd = 0.80; end

p  = cell_params(Tamb_C);
x0 = init_state(p, soc0);

% A Simulink lookup table needs at least two breakpoints
lutBreak   = pr.socBreak;
lutCurrent = min(pr.cRate * p.C1, p.lim.Imax);
if numel(lutBreak) == 1
    lutBreak   = [lutBreak, 1];
    lutCurrent = [lutCurrent, lutCurrent];
end

assignin('base', 'p', p);
assignin('base', 'pr', pr);
assignin('base', 'x0c', x0(1:p.nx-1));
assignin('base', 'socEnd', socEnd);
assignin('base', 'BIG', 1e3);
assignin('base', 'lutBreak', lutBreak);
assignin('base', 'lutCurrent', lutCurrent);
end
