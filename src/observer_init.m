function z = observer_init(p, soc0, cap)
%OBSERVER_INIT Estimator state for a rested cell believed to be at SOC soc0.
%   See observer_step for the layout. cap = 1 adds the capacity state (fleet_sim: pr.capState).
x0 = init_state(p, soc0);
z  = [x0(1:2*p.N+2); 0; 0; (0.03)^2; 0; (0.005)^2];
if nargin > 2 && cap        % optional third state: gain g on the anode surface area (lost capacity)
    z = [z; 1; 0; 0; 0.1^2; x0(1)];   % g; P13; P23; P33; initial (uniform) anode concentration
end
end
