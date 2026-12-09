function x0 = init_state(p, soc0)
%INIT_STATE Rested cell at SOC soc0 and ambient temperature, governor current 0.
sn = p.n.sto0 + soc0 * (p.n.sto100 - p.n.sto0);
sp = p.p.sto0 + soc0 * (p.p.sto100 - p.p.sto0);
x0 = [sn * p.n.cmax * ones(p.N, 1); ...
      sp * p.p.cmax * ones(p.N, 1); ...
      p.th.Tamb; p.th.Tamb; 0];
end
