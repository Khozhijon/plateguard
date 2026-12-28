function observer_setup(m, socErr, Tamb_C, backoff_mV, noiseOn, boF, capState)
%OBSERVER_SETUP Base-workspace variables for FastChargeObserver.slx.
%   observer_setup()                     the example off-nominal cell, 25 degC
%   observer_setup(m, socErr, Tamb_C, backoff_mV, noiseOn, boF, capState)
%   Safety back-off: backoff_mV + boF * (anode-side resistance) * current,
%   default 9 mV and 0.35, chosen in margin_study.m.
%   m: multipliers for perturb_cell. The default is a worn cell that the
%   charger's model does not know about.
%   capState = true adds the third filter state (lost capacity); default off, as in the headline.
if nargin < 1 || isempty(m)
    m = struct('Dn', 0.85, 'Dp', 1, 'kn', 0.80, 'kp', 1, 'Rohm', 1.15, 'Rsep', 1.15, 'cap', 0.94);
end
if nargin < 2 || isempty(socErr),     socErr = 0.02; end
if nargin < 3 || isempty(Tamb_C),     Tamb_C = 25; end
if nargin < 4 || isempty(backoff_mV), backoff_mV = 9; end    % see results/margin_study.md
if nargin < 5 || isempty(noiseOn),    noiseOn = true; end
if nargin < 6 || isempty(boF),        boF = 0.35; end
if nargin < 7 || isempty(capState),   capState = false; end

pr = sampled_gains(make_protocol('governor'));     % 1 s loop
pr.boP = backoff_mV / 1000;
pr.boF = boF;
pr.capState = capState;
fastcharge_setup(pr, Tamb_C, 0.10, 0.80);
p     = cell_params(Tamb_C);
pTrue = perturb_cell(p, m);
xt    = init_state(pTrue, 0.10 + socErr);

assignin('base', 'pTrue', pTrue);
assignin('base', 'x0true', xt(1:p.nx-1));
assignin('base', 'z0', observer_init(p, 0.10, capState));   % its length switches the state on
assignin('base', 'noiseSd', double(noiseOn) * [0.02 0.003 0.3]);
end
