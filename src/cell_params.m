function p = cell_params(Tamb_C)
%CELL_PARAMS Parameters of an LG M50 21700 cell (NMC811 / graphite-SiOx, 5 Ah).
%   p = cell_params()        ambient 25 degC
%   p = cell_params(Tamb_C)  ambient Tamb_C degC
%
%   Electrochemical values: Chen et al., "Development of Experimental Techniques
%   for Parameterization of Multi-scale Lithium-ion Battery Models",
%   J. Electrochem. Soc. 167 (2020) 080534 (the "Chen2020" set also used by PyBaMM).
%   Thermal and Arrhenius values are typical literature values for 21700 cells
%   and are marked ASSUMED below.

if nargin < 1, Tamb_C = 25; end

% Physical constants
p.F    = 96485.33212;   % C/mol
p.Rg   = 8.314462618;   % J/(mol K)
p.Tref = 298.15;        % K

% Geometry
p.A    = 0.065 * 1.58;  % electrode plate area [m^2] (height x width)

% Negative electrode (graphite-SiOx)
p.n.L     = 85.2e-6;    % thickness [m]
p.n.R     = 5.86e-6;    % particle radius [m]
p.n.eps   = 0.75;       % active material volume fraction
p.n.cmax  = 33133;      % max concentration [mol/m^3]
p.n.D     = 3.3e-14;    % solid diffusivity at Tref [m^2/s]
p.n.k     = 6.48e-7;    % reaction rate constant [A/m^2 (m^3/mol)^1.5]
p.n.sto0  = 0.0279;     % stoichiometry at 0 % SOC
p.n.sto100= 0.9014;     % stoichiometry at 100 % SOC
p.n.EaD   = 3.0e4;      % ASSUMED activation energy, diffusion [J/mol]
p.n.Eak   = 3.5e4;      % ASSUMED activation energy, kinetics [J/mol]

% Positive electrode (NMC811)
p.p.L     = 75.6e-6;
p.p.R     = 5.22e-6;
p.p.eps   = 0.665;
p.p.cmax  = 63104;
p.p.D     = 4.0e-15;
p.p.k     = 3.42e-6;
p.p.sto0  = 0.9084;
p.p.sto100= 0.2661;
p.p.EaD   = 2.5e4;      % ASSUMED
p.p.Eak   = 1.78e4;     % ASSUMED

% Electrolyte (SPM: constant concentration)
p.ce      = 1000;       % [mol/m^3]

% Lumped resistances
% Calibrated against the PyBaMM DFN model (Chen2020), see validation/README.md:
%  Rohm: least squares on constant-current charges 0.5-3C (voltage)
%  Rsep: CONSERVATIVE. The least-squares value (9.4 mOhm) still let the DFN
%        anode potential fall to -28 mV on the governor's dynamic profile, so
%        Rsep is the smallest value on a sweep (9.4/14/18/22 mOhm) whose
%        governor profile keeps the DFN anode potential >= 0 V (+8.8 mV).
p.Rohm    = 0.01448;    % electrolyte + solid-phase ohmic drop seen at the terminals [Ohm]
p.Rsep    = 0.01400;    % drop between the mean anode and the anode/separator
                        % interface, where plating starts [Ohm]
p.EaR     = 1.5e4;      % ASSUMED activation energy of Rohm [J/mol]
% The Chen2020 set gives temperature dependence for the reaction rates only. That
% warm cells also diffuse faster and conduct better is an assumption here.
% false = never credit those two (a cold cell is still slower and more resistive).
p.warmCredit = true;

% Two-state thermal model (core / surface), Lin et al. 2014 style (ASSUMED for 21700, 68 g)
p.th.Cc   = 62;         % core heat capacity [J/K]
p.th.Cs   = 6;          % surface heat capacity [J/K]
p.th.Rc   = 1.9;        % core-to-surface thermal resistance [K/W]
p.th.Ru   = 6.0;        % surface-to-coolant resistance [K/W] (forced-air / cold-plate pack)
p.th.Tamb = 273.15 + Tamb_C;

% Discretisation
p.N       = 10;         % finite-volume shells per particle

% Derived quantities
p.n.a  = 3 * p.n.eps / p.n.R;           % specific surface area [1/m]
p.p.a  = 3 * p.p.eps / p.p.R;
p.n.S  = p.n.a * p.n.L * p.A;           % total active surface [m^2]
p.p.S  = p.p.a * p.p.L * p.A;
p.Q_Ah = p.n.eps * p.n.L * p.A * p.n.cmax * p.F * (p.n.sto100 - p.n.sto0) / 3600;
p.Q_nom= 5.0;                            % nominal capacity for C-rate [Ah]
p.C1   = p.Q_nom;                        % 1C current [A]

% Limits used by protocols and the governor
p.lim.Vmax   = 4.2;     % [V]
p.lim.Tmax   = 273.15 + 45; % core temperature limit [K]
p.lim.margin = 0.010;   % minimum anode potential vs Li/Li+ [V] (10 mV safety)
p.lim.Imax   = 3 * p.C1;% hardware current limit [A]

% State vector layout: [cn(1..N); cp(1..N); Tc; Ts; I_gov]
p.idx.cn = 1:p.N;
p.idx.cp = p.N + (1:p.N);
p.idx.Tc = 2*p.N + 1;
p.idx.Ts = 2*p.N + 2;
p.idx.I  = 2*p.N + 3;
p.nx     = 2*p.N + 3;

% Finite-volume geometry (shell volumes and face areas divided by 4*pi)
for e = {'n', 'p'}
    s = e{1};
    dr = p.(s).R / p.N;
    rf = (0:p.N)' * dr;                  % face radii
    p.(s).dr = dr;
    p.(s).V  = (rf(2:end).^3 - rf(1:end-1).^3) / 3;   % shell volume / (4 pi)
    p.(s).Af = rf.^2;                     % face area / (4 pi)
end
end
