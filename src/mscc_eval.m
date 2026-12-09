function out = mscc_eval(c, socBreak, ambients, cmd)
%MSCC_EVAL Memoised evaluation of a multi-stage CC protocol for optimize_mscc.
%   out = mscc_eval(c, socBreak, ambients)  ->  [worstTime_min, dT_K, dMargin_mV]
%       dT_K      = max over ambients of (peak core T - limit)         (<= 0 is OK)
%       dMargin_mV= max over ambients of (margin limit - min margin)   (<= 0 is OK)
%   H = mscc_eval([], [], [], 'history')   all evaluations so far [c, out]
%   mscc_eval([], [], [], 'reset')         clear cache and history
persistent lastKey lastOut H
if nargin == 4
    if strcmp(cmd, 'reset'), lastKey = []; lastOut = []; H = []; end
    out = H; return;
end
key = [c(:)', socBreak(:)', ambients(:)'];
if ~isempty(lastKey) && isequal(key, lastKey)
    out = lastOut; return;
end
pr = make_protocol('mscc', socBreak, c);
tW = 0; gT = -Inf; gM = -Inf;
for a = ambients
    p  = cell_params(a);
    r  = sim_charge(pr, p);
    tW = max(tW, min(r.m.tCharge_min, 200));
    gT = max(gT, r.m.TcMax_C - (p.lim.Tmax - 273.15));
    gM = max(gM, 1e3 * p.lim.margin - r.m.marginMin_mV);
end
out = [tW, gT, gM];
lastKey = key; lastOut = out;
H(end+1, :) = [c(:)', out];
fprintf('  eval %3d: t=%.2f min  dT=%+.2f K  dMargin=%+.2f mV\n', size(H, 1), out);
end
