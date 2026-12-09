function export_round5()
%EXPORT_ROUND5 Current profile of the round-5 winner on the model of that time.
%   Writes validation/round5/r5c_25C.csv; replay it with
%   python replay_in_dfn.py round5 dfn_round5.md
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, '..', 'src'));
p = cell_params(25);
p.Rsep = 0.00904;                      % the value used in rounds 1-5
pr = make_protocol('mscc', [0.10 0.21 0.30 0.50 0.62 0.70], [2.1 1.58 1.3 1.15 0.68 0.6]);
r = sim_charge(pr, p);
fid = fopen(fullfile(here, 'round5', 'r5c_25C.csv'), 'w');
fprintf(fid, 't_s,I_A,margin_V,V,SOC,Tcore_C\n');
fprintf(fid, '%.3f,%.5f,%.6f,%.5f,%.5f,%.3f\n', [r.t, r.I, r.margin, r.V, r.SOC, r.TcC]');
fclose(fid);
fprintf('r5-c: %.1f min, design model %.1f mV\n', r.m.tCharge_min, r.m.marginMin_mV);
end
