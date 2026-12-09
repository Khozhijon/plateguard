function c = schedule_current(SOC, pr)
%SCHEDULE_CURRENT Staircase current limit [C-rate] as a function of SOC.
%   pr.socBreak(k) is the SOC at which stage k starts (strictly increasing,
%   first entry <= start SOC); pr.cRate(k) is the stage current in C.
%   Same behaviour as a Simulink 1-D Lookup Table with "Flat" interpolation
%   and clipped extrapolation.
k = 1;
for i = 2:numel(pr.socBreak)
    if SOC >= pr.socBreak(i)
        k = i;
    end
end
c = pr.cRate(k);
end
