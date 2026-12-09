function z = sensor_noise(n, seed)
%SENSOR_NOISE Standard normal samples [n x 3] (current, voltage, temperature).
%   Park-Miller generator + Box-Muller, so MATLAB and Octave give the same noise.
if nargin < 2, seed = 12345; end
z = normals(3 * n, seed);
z = reshape(z, [], 3);
end

function z = normals(n, seed)
n2 = 2 * ceil(n / 2);
u = zeros(n2, 1); s = seed;
for k = 1:n2
    s = mod(16807 * s, 2147483647);
    u(k) = s / 2147483647;
end
a = u(1:2:end); b = u(2:2:end);
z = [sqrt(-2 * log(a)) .* cos(2*pi*b); sqrt(-2 * log(a)) .* sin(2*pi*b)];
z = z(1:n);
end
