function conservative_sweep(RsepList)
%CONSERVATIVE_SWEEP Governor charges at 25 degC for several Rsep values.
%   Writes validation/conservative/gov_Rsep<mOhm>.csv for replay_in_dfn.py, which
%   checks them in the DFN. The smallest Rsep whose profile keeps the DFN anode
%   potential >= 0 V is the conservative calibration used in cell_params.
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, '..', 'src'));
for R = RsepList
    p = cell_params(25); p.Rsep = R;
    r = sim_charge(make_protocol('governor'), p);
    fn = fullfile(here, 'conservative', sprintf('gov_Rsep%g_25C.csv', 1e3 * R));
    fid = fopen(fn, 'w'); fprintf(fid, 't_s,I_A,margin_V\n');
    fprintf(fid, '%.3f,%.5f,%.6f\n', [r.t, r.I, r.margin]'); fclose(fid);
    fprintf('Rsep %.1f mOhm: %.1f min, min margin %.1f mV\n', 1e3 * R, r.m.tCharge_min, r.m.marginMin_mV);
end
end
