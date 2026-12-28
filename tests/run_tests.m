function run_tests()
%RUN_TESTS Physics and controller checks. Works in MATLAB and GNU Octave.
%   From the repository root:  addpath(genpath(pwd)); run_tests
p = cell_params(25);
nPass = 0;

% 1. Capacity from electrode loading matches the 5 Ah rating (Chen 2020: ~5.1 Ah)
nPass = check(nPass, abs(p.Q_Ah - 5.09) < 0.05, 'usable anode capacity ~5.09 Ah');

% 2. Open-circuit voltage window of the LG M50 (2.5 V .. 4.2 V)
[~, y] = spm_cell(rest(p, 1.0), 0, p);  nPass = check(nPass, y(7) > 4.15 && y(7) < 4.22, 'OCV(100 %) in 4.15..4.22 V');
[~, y] = spm_cell(rest(p, 0.0), 0, p);  nPass = check(nPass, abs(y(7) - 2.5) < 0.05, 'OCV(0 %) ~2.5 V');

% 3. At rest the terminal voltage equals the OCV and nothing moves
[dx, y] = spm_cell(rest(p, 0.5), 0, p);
nPass = check(nPass, abs(y(1) - y(7)) < 1e-9 && max(abs(dx(1:2*p.N))) < 1e-9, 'rest: V = OCV, no diffusion');

% 4. Lithium conservation: d/dt(moles in anode) = I/F, cathode loses the same
I = 7.5; x = rest(p, 0.3); dx = spm_cell(x, I, p);
dn = 4 * pi * sum(dx(p.idx.cn) .* p.n.V) * (p.n.eps * p.n.L * p.A) / (4/3 * pi * p.n.R^3);
dp = 4 * pi * sum(dx(p.idx.cp) .* p.p.V) * (p.p.eps * p.p.L * p.A) / (4/3 * pi * p.p.R^3);
nPass = check(nPass, abs(dn - I / p.F) / (I / p.F) < 1e-9 && abs(dp + I / p.F) / (I / p.F) < 1e-9, 'lithium is conserved');

% 5. CC-CV 1C: never above 4.2 V, charge delivered = 70 % of capacity
r = sim_charge(make_protocol('cccv'), p);
nPass = check(nPass, r.m.Vmax <= 4.205, 'CC-CV respects 4.2 V');
nPass = check(nPass, abs(r.m.Ah - 0.7 * p.Q_Ah) / (0.7 * p.Q_Ah) < 0.01, 'coulomb count 10->80 % = 0.7 Q');

% 6. Governor keeps every limit at 25 and 35 degC and beats the matched CC-CV
b = sim_charge(make_protocol('cccv', [], 0.59), p);
for a = [25 35]
    q = cell_params(a);
    g = sim_charge(make_protocol('governor'), q);
    nPass = check(nPass, g.m.feasible, sprintf('governor feasible at %d degC', a));
    nPass = check(nPass, g.m.tCharge_min < 0.7 * b.m.tCharge_min, sprintf('governor >30 %% quicker than 0.59C CC-CV at %d degC', a));
end

% 7. Where the other limits act: cold (plating) and weak cooling (temperature)
g = sim_charge(make_protocol('governor'), cell_params(10));
nPass = check(nPass, g.m.marginMin_mV > 9, 'cold 10 degC: governor still holds the anode potential');
q = cell_params(35); q.th.Ru = 14;
g = sim_charge(make_protocol('governor'), q);
nPass = check(nPass, g.m.TcMax_C > 44 && g.m.TcMax_C < 45.25, 'weak cooling: temperature loop holds the core below 45 degC');

% 8. Sensors only: on a worn cell the open-loop model plates, the estimator does not
m = struct('Dn', 0.85, 'Dp', 1, 'kn', 0.80, 'kp', 1, 'Rohm', 1.15, 'Rsep', 1.15, 'cap', 0.94);
pr = make_protocol('governor'); pr.boP = 0.015;
quiet = zeros(10, 3);
a = sim_charge_feedback(pr, perturb_cell(p, m), p, 'model', 0.02, quiet);
o = sim_charge_feedback(pr, perturb_cell(p, m), p, 'observer', 0.02, quiet);
nPass = check(nPass, a.marginMin_mV < -20, 'worn cell: governor on an open-loop model plates');
nPass = check(nPass, o.marginMin_mV > 0, 'worn cell: governor on the estimator does not plate');

% 9. The 1 s charger does not oscillate or plate in the cold
for a = [10 0]
    q = cell_params(a);
    pc = make_protocol('governor'); pc.boP = 0.030;
    c = sim_charge_feedback(pc, perturb_cell(q, m), q, 'observer', 0.02, quiet);
    nPass = check(nPass, mean(abs(diff(c.I))) < 0.05 && c.marginMin_mV > 0 && isfinite(c.time_min), ...
        sprintf('sensors only at %d degC: smooth current, no plating', a));
end

% 10. Current-proportional back-off: on the worn cell it is quicker than the
%     constant 46 mV that is as safe on the study cells, and does not plate
pf = make_protocol('governor'); pf.boP = 0.009; pf.boF = 0.35;
pk = make_protocol('governor'); pk.boP = 0.046;
f1 = sim_charge_feedback(pf, perturb_cell(p, m), p, 'observer', 0.02, quiet);
k1 = sim_charge_feedback(pk, perturb_cell(p, m), p, 'observer', 0.02, quiet);
nPass = check(nPass, f1.marginMin_mV > 0 && f1.time_min < 0.85 * k1.time_min, ...
    'current-proportional back-off: >15 % quicker than 46 mV, no plating');

% 11. The vectorised fleet simulator gives the scalar simulator's numbers
noise = sensor_noise(4000);
cells = test_cells(p, 3);
pfD = pf; pfD.boD = 1.5; pfD.QendScale = 0.9;          % also the worn-cell options
pfC = pf; pfC.capState = 1;                            % and the capacity state
q1 = cells{1}{1}; q1.n.S = 0.88 * q1.n.S; cells{1}{1} = q1;   % one worn cell
same = true;
for pp = {pf, pfD, pfC}
    fl = fleet_sim(pp{1}, cells, p, 'observer', noise);
    for j = 1:3
        s1 = sim_charge_feedback(pp{1}, cells{j}{1}, p, 'observer', cells{j}{2}, noise);
        same = same && abs(s1.time_min - fl.time_min(j)) < 1e-9 && abs(s1.marginMin_mV - fl.marginMin_mV(j)) < 1e-6;
    end
end
nPass = check(nPass, same, 'fleet_sim = sim_charge_feedback on 3 cells (also with boD, QendScale and the capacity state)');

% 12. Simulink models give the same answer as the MATLAB paths (MATLAB only)
if ~exist('OCTAVE_VERSION', 'builtin') && exist('sim', 'builtin') + exist('sim', 'file') > 0
    s = sim_charge_simulink(make_protocol('governor'), 25);
    g = sim_charge(make_protocol('governor'), p);
    nPass = check(nPass, abs(s.m.tCharge_min - g.m.tCharge_min) < 0.3, 'Simulink = ODE path (charge time within 0.3 min)');
    nPass = check(nPass, abs(s.m.marginMin_mV - g.m.marginMin_mV) < 1.0, 'Simulink = ODE path (margin within 1 mV)');
    s = sim_observer_simulink(m, 0.02, 25, 15, false, 0);
    nPass = check(nPass, abs(s.time_min - o.time_min) < 1.0, 'Simulink estimator loop = MATLAB loop (time within 1 min)');
    nPass = check(nPass, abs(s.marginMin_mV - o.marginMin_mV) < 3.0, 'Simulink estimator loop = MATLAB loop (margin within 3 mV)');
    s = sim_observer_simulink(m, 0.02, 25, 9, false, 0.35);
    nPass = check(nPass, abs(s.time_min - f1.time_min) < 1.0 && abs(s.marginMin_mV - f1.marginMin_mV) < 3.0, ...
        'Simulink current-proportional back-off = MATLAB loop');
else
    fprintf('SKIP  Simulink equivalence (needs MATLAB + Simulink)\n');
end
fprintf('%d checks passed\n', nPass);
end

function n = check(n, ok, msg)
if ok
    n = n + 1; fprintf('PASS  %s\n', msg);
else
    error('run_tests:fail', 'FAIL  %s', msg);
end
end

function x = rest(p, soc)
x0 = init_state(p, soc); x = x0(1:p.nx-1);
end
