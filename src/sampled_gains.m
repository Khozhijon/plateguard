function pr = sampled_gains(pr)
%SAMPLED_GAINS Loop gains for a charger that updates its current once a second.
%   pr = sampled_gains(pr)
%   The continuous-time governor (sim_charge, FastChargeSPM.slx) tolerates the
%   gains of make_protocol. A digital charger does not: with the current held
%   for Ts = 1 s, one step of a limit loop is
%       e(k+1) = (1 - k * Ts * S) * e(k),   S = how much the limited signal
%                                              moves per ampere [V/A]
%   which is stable only for k * Ts * S < 2. S of the anode potential reaches
%   about 52 mOhm at 25 degC, 95 mOhm at 10 degC and 150 mOhm at 0 degC, so
%   k = 50 oscillates in the cold. k = 10 A/(V s) keeps k * Ts * S below 2 up
%   to 200 mOhm. Used by sim_charge_feedback and observer_setup.
%
%   It also starts softly: the current rises over about a minute instead of ten
%   seconds, so that the estimator has voltage data on the cell before the
%   current is high.

pr.kP = min(pr.kP, 10);
pr.kV = min(pr.kV, 10);
pr.kr = min(pr.kr, 0.02);     % [1/s] soft start
end
