function cells = test_cells(p, nCells, firstCell)
%TEST_CELLS "Real" cells that differ from the charger's model p.
%   cells = test_cells(p, nCells, firstCell)
%   cells{c} = {parameters, start-SOC error}. Diffusivities and rate constants
%   +/-25 %, resistances +/-20 %, 0..8 % lost anode capacity, start SOC +/-3 %.
%   The numbers come from a fixed (Halton) sequence, so cell k is the same cell
%   in every study, in MATLAB and in Octave.
if nargin < 3, firstCell = 1; end
primes8 = [2 3 5 7 11 13 17 19];
cells = cell(nCells, 1);
for c = 1:nCells
    u = halton(firstCell + c - 1, primes8);                          % 8 numbers in (0,1)
    m.Dn   = 1 + 0.25 * (2*u(1) - 1);
    m.Dp   = 1 + 0.25 * (2*u(2) - 1);
    m.kn   = 1 + 0.25 * (2*u(3) - 1);
    m.kp   = 1 + 0.25 * (2*u(4) - 1);
    m.Rohm = 1 + 0.20 * (2*u(5) - 1);
    m.Rsep = 1 + 0.20 * (2*u(6) - 1);
    m.cap  = 1 - 0.08 * u(7);
    cells{c} = {perturb_cell(p, m), 0.03 * (2*u(8) - 1)};
end
end

function u = halton(i, bases)
u = zeros(1, numel(bases));
for k = 1:numel(bases)
    f = 1; r = 0; n = i; b = bases(k);
    while n > 0
        f = f / b; r = r + f * mod(n, b); n = floor(n / b);
    end
    u(k) = r;
end
end
