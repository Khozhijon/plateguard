function q = perturb_cell(p, m)
%PERTURB_CELL A "real" cell that differs from the model the charger carries.
%   q = perturb_cell(p, m)   m: multipliers .Dn .Dp .kn .kp .Rohm .Rsep and
%   .cap (fraction of anode active material left, e.g. 0.95 = aged cell).
q = p;
q.n.D  = p.n.D * m.Dn;
q.p.D  = p.p.D * m.Dp;
q.n.k  = p.n.k * m.kn;
q.p.k  = p.p.k * m.kp;
q.Rohm = p.Rohm * m.Rohm;
q.Rsep = p.Rsep * m.Rsep;
q.n.eps = p.n.eps * m.cap;
q.n.a   = 3 * q.n.eps / q.n.R;
q.n.S   = q.n.a * q.n.L * q.A;
q.Q_Ah  = q.n.eps * q.n.L * q.A * q.n.cmax * q.F * (q.n.sto100 - q.n.sto0) / 3600;
end
