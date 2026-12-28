% ageing_oracle  Does the worn-cell failure disappear if the charger's model knows the true anode capacity?
% About 10 minutes in Octave. 200 cells (test cells 1481 to 1680), 25 degC, estimator charger (PlateGuard).
% Case A: the model keeps the new-cell capacity (what the charger really has). Case B: the model is given
% the true worn capacity (an oracle: not available to a real charger, it shows what a capacity state would have to find).
% Output of the run on 23 Dec 2026 is in results/ageing_oracle.md (copied from the log; the script only prints).
addpath('src');
noise = sensor_noise(4000); p = cell_params(25); n = 200;
for lost = [0.10 0.15]
  cells = test_cells(p, n, 1481); pw = p;
  pw.n.eps = p.n.eps*(1-lost); pw.n.a = 3*pw.n.eps/pw.n.R; pw.n.S = pw.n.a*pw.n.L*pw.A;
  for j=1:n, q = cells{j}{1}; q.n.eps = pw.n.eps; q.n.a = pw.n.a; q.n.S = pw.n.S; cells{j}{1}=q; end
  pr = make_protocol('governor'); pr.boP=0.009; pr.boF=0.35; pr.QendScale=1-lost;
  r = fleet_sim(pr, cells, p, 'observer', noise);
  fprintf('lost %.2f, model knows nothing: median %.1f, plate %d/%d, worst %.1f\n', lost, median(r.time_min), sum(r.marginMin_mV<0), n, min(r.marginMin_mV));
  r = fleet_sim(pr, cells, pw, 'observer', noise);
  fprintf('lost %.2f, model has true capacity: median %.1f, plate %d/%d, worst %.1f\n', lost, median(r.time_min), sum(r.marginMin_mV<0), n, min(r.marginMin_mV));
end
