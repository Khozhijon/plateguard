function z = observer_init(p, soc0)
%OBSERVER_INIT Estimator state for a rested cell believed to be at SOC soc0.
%   See observer_step for the layout.
x0 = init_state(p, soc0);
z  = [x0(1:2*p.N+2); 0; 0; (0.03)^2; 0; (0.005)^2];
end
