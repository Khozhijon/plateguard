function r = fleet_sim(pr, cells, p, mode, noise)
%FLEET_SIM sim_charge_feedback for many cells at once (vectorised).
%   r = fleet_sim(pr, cells, p, mode, noise)
%   cells  from test_cells: {parameters, start-SOC error} per "real" cell
%   p      the charger's model;  mode 'ideal' | 'model' | 'observer' | 'table'
%   noise  [n x 3] standard-normal samples, the same sequence for every cell
%   r.time_min, r.marginMin_mV : one value per cell
%   Same equations as spm_cell, observer_step and charger_law, written with one
%   column per cell, so a 1000-cell study takes minutes. tests/run_tests checks
%   it against the scalar code.

dt = 1; tMax = 21600; N = p.N;
pr = sampled_gains(pr);
sd = [0.02; 0.003; 0.3];
M  = numel(cells);

pick = @(f) reshape(cellfun(f, cells), 1, M);
q = p;                                    % the "real" cells: one value per column
q.n.D = pick(@(c) c{1}.n.D);   q.p.D = pick(@(c) c{1}.p.D);
q.n.k = pick(@(c) c{1}.n.k);   q.p.k = pick(@(c) c{1}.p.k);
q.n.S = pick(@(c) c{1}.n.S);   q.p.S = pick(@(c) c{1}.p.S);
q.Rohm = pick(@(c) c{1}.Rohm); q.Rsep = pick(@(c) c{1}.Rsep);
socErr = pick(@(c) c{2});

[cn, cp] = rested(q, 0.10 + socErr);      Tc = p.th.Tamb * ones(1, M); Ts = Tc;
[mn, mp] = rested(p, 0.10 * ones(1, M));  Uc = Tc;                     Us = Tc;
ds = zeros(1, M); dR = ds;
cap = isfield(pr, 'capState') && pr.capState;            % optional third filter state: anode surface-area gain g
g = ones(1, M) .* pr.g0(:)'; mn0 = mn; P13 = zeros(1, M); P23 = P13; P33 = 0.1^2 * ones(1, M);
P11 = 0.03^2 * ones(1, M); P12 = zeros(1, M); P22 = 0.005^2 * ones(1, M);
kD = (p.n.eps * p.n.L) / (p.p.eps * p.p.L);

I = zeros(1, M); Q = I; Qend = 0.7 * p.Q_Ah * 3600 * pr.QendScale(:)';   % scalar, or one target per cell
done = false(1, M); tEnd = inf(1, M); worst = inf(1, M);
shift = 0; if isfield(pr, 'noiseShift'), shift = pr.noiseShift; end
brk = pr.socBreak(:); rates = pr.cRate(:);

for k = 1:tMax
    [V, soc, margin, dcn, dcp, dTc, dTs] = fleet_cell(cn, cp, Tc, Ts, I, q);
    if shift == 0
        w = sd .* noise(mod(k - 1, size(noise, 1)) + 1, :)';        % one sequence for all cells
        Im = I + w(1); Vm = V + w(2); Tm = Ts + w(3);
    else                                                              % each cell its own offset into the sequence
        wk = noise(mod(k - 1 + shift * (0:M - 1), size(noise, 1)) + 1, :);
        Im = I + sd(1) * wk(:, 1)'; Vm = V + sd(2) * wk(:, 2)'; Tm = Ts + sd(3) * wk(:, 3)';
    end
    if isfield(pr, 'bias')          % systematic sensor errors (robust_extra.m); zero by default
        Im = Im + pr.bias(1) * I; Vm = Vm + pr.bias(2); Tm = Tm + pr.bias(3);
    end

    if strcmp(mode, 'ideal')
        ysV = V; ysSoc = soc; ysM = margin; ysT = Tc;
    else
        [ysV, ysSoc, ysM, a, b, c, d] = fleet_cell(mn, mp, Uc, Us, Im, p);
        mn = mn + dt * a; mp = mp + dt * b; Uc = Uc + dt * c; Us = Us + dt * d;
        if strcmp(mode, 'observer')
            eT = Tm - Us;
            Uc = Uc + 0.05 * eT; Us = Us + 0.30 * eT;
            P11 = P11 + 2e-7 * dt; P22 = P22 + 2e-8 * dt;
            if ~cap
                y0 = fleet_cell(mn + ds * p.n.cmax, mp - ds * p.n.cmax * kD, Uc, Us, Im, p);
                ds1 = ds + 1e-3;
                y1 = fleet_cell(mn + ds1 * p.n.cmax, mp - ds1 * p.n.cmax * kD, Uc, Us, Im, p);
                H1 = (y1 - y0) / 1e-3; H2 = Im;
                PH1 = P11 .* H1 + P12 .* H2; PH2 = P12 .* H1 + P22 .* H2;
                S  = H1 .* PH1 + H2 .* PH2 + 0.008^2;
                K1 = PH1 ./ S; K2 = PH2 ./ S;
                innov = Vm - (y0 + Im .* dR);
                ds = min(max(ds + K1 .* innov, -0.08), 0.08);
                dR = min(max(dR + K2 .* innov, -0.02), 0.04);
                P11 = P11 - K1 .* PH1;
                P12 = P12 - 0.5 * (K1 .* PH2 + K2 .* PH1);
                P22 = P22 - K2 .* PH2;
                [~, ysSoc, ysM] = fleet_cell(mn + ds * p.n.cmax, mp - ds * p.n.cmax * kD, Uc, Us, Im, p);
                ysV = Vm; ysM = ysM - Im .* max(dR, 0) - pr.boD * abs(ds); ysT = Uc;
            else
                P33 = P33 + pr.QcapG * dt;
                pe = p; pe.n.S = p.n.S ./ g;
                mne = mn + ds * p.n.cmax + (g - 1) .* (mn - mn0);
                y0 = fleet_cell(mne, mp - ds * p.n.cmax * kD, Uc, Us, Im, pe);
                ds1 = ds + 1e-3;
                y1 = fleet_cell(mn + ds1 * p.n.cmax + (g - 1) .* (mn - mn0), mp - ds1 * p.n.cmax * kD, Uc, Us, Im, pe);
                g1 = g + 1e-2; pe1 = p; pe1.n.S = p.n.S ./ g1;
                y3 = fleet_cell(mn + ds * p.n.cmax + (g1 - 1) .* (mn - mn0), mp - ds * p.n.cmax * kD, Uc, Us, Im, pe1);
                H1 = (y1 - y0) / 1e-3; H2 = Im; H3 = (y3 - y0) / 1e-2;
                PH1 = P11 .* H1 + P12 .* H2 + P13 .* H3;
                PH2 = P12 .* H1 + P22 .* H2 + P23 .* H3;
                PH3 = P13 .* H1 + P23 .* H2 + P33 .* H3;
                S  = H1 .* PH1 + H2 .* PH2 + H3 .* PH3 + 0.008^2;
                K1 = PH1 ./ S; K2 = PH2 ./ S; K3 = PH3 ./ S;
                innov = Vm - (y0 + Im .* dR);
                ds = min(max(ds + K1 .* innov, -0.08), 0.08);
                dR = min(max(dR + K2 .* innov, -0.02), 0.04);
                g  = min(max(g + K3 .* innov, 1), pr.gMax);
                P11 = P11 - K1 .* PH1;
                P12 = P12 - 0.5 * (K1 .* PH2 + K2 .* PH1);
                P13 = P13 - 0.5 * (K1 .* PH3 + K3 .* PH1);
                P22 = P22 - K2 .* PH2;
                P23 = P23 - 0.5 * (K2 .* PH3 + K3 .* PH2);
                P33 = P33 - K3 .* PH3;
                pe = p; pe.n.S = p.n.S ./ g;
                [~, ysSoc, ysM] = fleet_cell(mn + ds * p.n.cmax + (g - 1) .* (mn - mn0), mp - ds * p.n.cmax * kD, Uc, Us, Im, pe);
                ysV = Vm; ysM = ysM - Im .* max(dR, 0) - pr.boD * abs(ds); ysT = Uc;
            end
        else
            [ysV, ysSoc, ysM] = fleet_cell(mn, mp, Uc, Us, Im, p);
            ysT = Uc;
            if strcmp(mode, 'table'), ysV = Vm; end
        end
    end

    worst(~done) = min(worst(~done), margin(~done));
    cn = cn + dt * dcn; cp = cp + dt * dcp; Tc = Tc + dt * dTc; Ts = Ts + dt * dTs;
    Q = Q + I * dt;
    counted = Q * (1 + pr.bias(1));   % the charger counts charge with its own current sensor
    full = counted >= Qend;
    if pr.stopByG, full = counted >= Qend ./ g; end
    if pr.stopSoc > 0 && k > 1, full = full | socSeen >= pr.stopSoc; end
    newly = ~done & full;
    tEnd(newly) = k * dt / 60;
    done = done | newly;
    if all(done), break; end

    % charger_law, one column per cell
    socSeen = ysSoc;
    stage = 1 + sum(ysSoc >= reshape(brk(2:end), [], 1), 1);
    Ilim = min(reshape(rates(stage), 1, M) * p.C1, p.lim.Imax);
    fr = exp(p.EaR / p.Rg * (1 ./ ysT - 1 / p.Tref));
    if ~p.warmCredit, fr = max(fr, 1); end
    boI = pr.boF * p.Rsep * fr .* I;
    BIG = 1e3;
    dI = min([pr.kr * (Ilim - I); ...
              pr.kV * (p.lim.Vmax - ysV) + (1 - pr.enV) * BIG; ...
              pr.kT * (p.lim.Tmax - pr.boT - ysT) + (1 - pr.enT) * BIG; ...
              pr.kP * (ysM - p.lim.margin - pr.boP - boI) + (1 - pr.enP) * BIG], [], 1);
    I = max(0, I + dt * dI);
    I(done) = 0;
end

r.time_min = tEnd(:);
r.marginMin_mV = 1e3 * worst(:);
r.Q_share = Q(:) / (0.7 * p.Q_Ah * 3600);   % charge delivered, share of the usual target
r.g = g(:);                  % wear estimate at the end of the charge (1 without the capacity state)
end

function [cn, cp] = rested(p, soc)
sn = p.n.sto0 + soc * (p.n.sto100 - p.n.sto0);
sp = p.p.sto0 + soc * (p.p.sto100 - p.p.sto0);
cn = ones(p.N, 1) * (sn * p.n.cmax);
cp = ones(p.N, 1) * (sp * p.p.cmax);
end

function [V, SOC, margin, dcn, dcp, dTc, dTs] = fleet_cell(cn, cp, Tc, Ts, I, p)
% spm_cell with one column per cell (p.n.D, p.Rohm, ... may be row vectors).
N = p.N; F = p.F;
arr = @(Ea) exp(Ea / p.Rg * (1 / p.Tref - 1 ./ Tc));
fn = arr(p.n.EaD); fp = arr(p.p.EaD); fr = arr(-p.EaR);
if ~p.warmCredit, fn = min(fn, 1); fp = min(fp, 1); fr = max(fr, 1); end
Dn = p.n.D .* fn; Dp = p.p.D .* fp;
Nn =  I ./ (p.n.S * F);
Np = -I ./ (p.p.S * F);
sn = min(max((cn(N, :) + 0.5 * p.n.dr * Nn ./ Dn) / p.n.cmax, 1e-6), 1 - 1e-6);
sp = min(max((cp(N, :) + 0.5 * p.p.dr * Np ./ Dp) / p.p.cmax, 1e-6), 1 - 1e-6);
j0n = p.n.k .* arr(p.n.Eak) .* sqrt(p.ce * sn * p.n.cmax .* (1 - sn) * p.n.cmax);
j0p = p.p.k .* arr(p.p.Eak) .* sqrt(p.ce * sp * p.p.cmax .* (1 - sp) * p.p.cmax);
VT2 = 2 * p.Rg * Tc / F;
eta_n = -VT2 .* asinh((I ./ p.n.S) ./ (2 * j0n));
eta_p =  VT2 .* asinh((I ./ p.p.S) ./ (2 * j0p));
Un = ocp_neg(sn); Up = ocp_pos(sp);
V = Up - Un + eta_p - eta_n + I .* p.Rohm .* fr;
if nargout < 2, return; end
margin = Un + eta_n - I .* p.Rsep .* fr;
snm = (p.n.V' * cn) / sum(p.n.V) / p.n.cmax;
SOC = (snm - p.n.sto0) / (p.n.sto100 - p.n.sto0);
if nargout < 4, return; end
dcn = diffuse(cn, Nn, Dn, p.n);
dcp = diffuse(cp, Np, Dp, p.p);
heat = I .* (V - (Up - Un));
dTc = (heat + (Ts - Tc) / p.th.Rc) / p.th.Cc;
dTs = ((p.th.Tamb - Ts) / p.th.Ru - (Ts - Tc) / p.th.Rc) / p.th.Cs;
end

function dc = diffuse(c, Nin, D, e)
[N, M] = size(c);
flux = zeros(N + 1, M);
flux(2:N, :) = D .* (c(2:N, :) - c(1:N-1, :)) / e.dr .* e.Af(2:N);
flux(N+1, :) = Nin .* e.Af(N+1) .* ones(1, M);
dc = (flux(2:N+1, :) - flux(1:N, :)) ./ e.V;
end
