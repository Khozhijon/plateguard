function pr = make_protocol(kind, socBreak, cRate)
%MAKE_PROTOCOL Build a charging protocol struct.
%   pr = make_protocol('cccv')                      CC-CV at 1C to 4.2 V
%   pr = make_protocol('cccv', [], c)               CC-CV at c C
%   pr = make_protocol('mscc', socBreak, cRate)     multi-stage CC (+ CV at 4.2 V)
%   pr = make_protocol('governor')                  plating-aware closed loop,
%                                                   3C ceiling, V + T + plating limits
%   pr = make_protocol('governor', socBreak, cRate) governor on top of a schedule
%
%   Fields: name, socBreak, cRate, enV, enT, enP, kr, kV, kT, kP, boT, boP, boF

if nargin < 2, socBreak = []; end
if nargin < 3, cRate = []; end

pr.name = kind;
pr.kr = 0.1;     % [1/s]      schedule tracking (10 s current ramp)
pr.kV = 50;      % [A/(V s)]  voltage loop
pr.kT = 1.0;     % [A/(K s)]  temperature loop
pr.kP = 50;      % [A/(V s)]  plating-margin loop
% Set-point back-off: the governor aims slightly inside the safety limits so
% that its tracking error (diffusion and heat lag) never crosses them. The
% safety check in charge_metrics still uses the true limits.
pr.boT = 0.7;    % [K]  core-temperature back-off
pr.boP = 0.003;  % [V]  plating-margin back-off
% Extra plating back-off that grows with the current: boF * (interface resistance
% of the model) * I. For a charger that only estimates the anode potential,
% see margin_study.m. Zero when the governor sees the true state.
pr.boF = 0;      % [-]
pr.enV = 1; pr.enT = 0; pr.enP = 0;

switch lower(kind)
    case 'cccv'
        if isempty(cRate), cRate = 1; end
        pr.socBreak = 0; pr.cRate = cRate;
    case 'mscc'
        pr.socBreak = socBreak(:)'; pr.cRate = cRate(:)';
    case 'governor'
        if isempty(cRate)
            pr.socBreak = 0; pr.cRate = 3;
        else
            pr.socBreak = socBreak(:)'; pr.cRate = cRate(:)';
        end
        pr.enT = 1; pr.enP = 1;
    otherwise
        error('make_protocol:kind', 'Unknown protocol kind "%s".', kind);
end
if numel(pr.socBreak) ~= numel(pr.cRate)
    error('make_protocol:size', 'socBreak and cRate must have the same length.');
end
end
