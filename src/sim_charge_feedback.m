function r = sim_charge_feedback(pr, pTrue, pModel, mode, socErr, noise)
%SIM_CHARGE_FEEDBACK Charge a "real" cell with a charger that only has sensors.
%   r = sim_charge_feedback(pr, pTrue, pModel, mode, socErr, noise)
%   mode 'ideal'    the governor sees the true internal state (not buildable)
%        'model'    it sees its own model run open loop on the measured current
%        'observer' it sees the estimate of observer_step
%        'table'    SOC by coulomb counting (the open-loop model) and the
%                   measured voltage: what a fixed-table charger has
%   socErr  true start SOC minus the 0.10 the charger believes
%   noise   [n x 3] standard-normal samples for current, voltage, temperature
%   The run ends when 0.7 of the model capacity has been delivered (the same
%   charge in every mode), so charge times are comparable.

if (isfield(pr, 'g0') && pr.g0 ~= 1) || (isfield(pr, 'stopByG') && pr.stopByG)
    error('sim_charge_feedback:wearMemory', 'The remembered wear estimate (g0, stopByG) is only in fleet_sim.');
end
dt   = 1;                          % controller period [s]
pr   = sampled_gains(pr);          % a 1 s loop needs smaller gains
tMax = 21600;                      % cold charges take close to 3 h
N    = pTrue.N;
sd   = [0.02; 0.003; 0.3];         % sensor noise: A, V, K

x = init_state(pTrue, 0.10 + socErr); x = x(1:2*N+2);
zm = observer_init(pModel, 0.10, isfield(pr, 'capState') && pr.capState);
I = 0; Q = 0; Qend = 0.7 * pModel.Q_Ah * 3600 * pr.QendScale;
n = tMax / dt;
T = zeros(n, 1); Iv = T; mv = T; me = T; Tv = T;

for k = 1:n
    [dx, y] = spm_cell(x, I, pTrue);
    w = sd .* noise(mod(k - 1, size(noise, 1)) + 1, :)';
    meas = [I + w(1); y(1) + w(2); y(5) + w(3)];
    switch mode
        case 'ideal'
            ys = y;
        case 'model'
            xm = zm(1:2*N+2);
            dxm = spm_cell(xm, meas(1), pModel);
            xm = xm + dt * dxm;
            zm(1:2*N+2) = xm;
            [~, ys] = spm_cell(xm, meas(1), pModel);
        case 'observer'
            [zm, ys] = observer_step(zm, meas, pModel, dt);
            ys(3) = ys(3) - pr.boD * abs(zm(2*pModel.N+3));   % less margin trusted while the offset is large
        case 'table'
            xm = zm(1:2*N+2);
            xm = xm + dt * spm_cell(xm, meas(1), pModel);
            zm(1:2*N+2) = xm;
            [~, ys] = spm_cell(xm, meas(1), pModel);
            ys(1) = meas(2);
        otherwise
            error('sim_charge_feedback:mode', 'Unknown mode "%s".', mode);
    end
    T(k) = (k - 1) * dt; Iv(k) = I; mv(k) = y(3); me(k) = ys(3); Tv(k) = y(4);
    x = x + dt * dx;
    Q = Q + I * dt;
    if Q >= Qend, break; end
    I = max(0, I + dt * charger_law(I, ys, pr, pModel));
end

r.t = T(1:k); r.I = Iv(1:k); r.margin = mv(1:k); r.marginSeen = me(1:k);
r.TcC = Tv(1:k) - 273.15;
r.time_min = Inf; if Q >= Qend, r.time_min = k * dt / 60; end
r.marginMin_mV = 1e3 * min(r.margin);
r.TcMax_C = max(r.TcC);
end
