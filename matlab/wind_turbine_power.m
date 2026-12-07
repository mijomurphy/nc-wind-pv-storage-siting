function [P_kW, v_hub, rho] = wind_turbine_power(W, hub, curve)
%WIND_TURBINE_POWER  Hourly output of ONE turbine (kW) from WIND Toolkit data.
%   W     : struct from read_nlr_csv for a 'wtk' file
%   hub   : hub height (m)
%   curve : [wind speed (m/s), power (kW)] manufacturer power curve at 1.225 kg/m3
%
%   Steps
%   1. Hub-height wind speed: power-law interpolation, hour by hour, between
%      the two WIND Toolkit heights that bracket the hub (alpha is computed
%      from those two heights each hour, so diurnal shear is kept).
%   2. Air density from WTK pressure and temperature at 100 m (ideal gas).
%   3. IEC 61400-12-1 density correction for a pitch-regulated turbine:
%      v_eq = v * (rho/1.225)^(1/3), then read the power curve.
%   4. Zero output below cut-in and above cut-out.
%   No wake losses here (per the midterm brief); other losses are applied
%   by the caller as one loss factor.

H  = [80 100 120 140 160 200];
V  = zeros(numel(W.dn), numel(H));
for j = 1:numel(H)
    V(:, j) = getcol(W, sprintf('speed at %dm', H(j)));
end
V = max(V, 0.01);

if any(H == hub)
    v_hub = V(:, H == hub);
else
    lo = find(H < hub, 1, 'last');  hi = find(H > hub, 1, 'first');
    if isempty(lo) || isempty(hi); error('Hub height %g m outside 80-200 m', hub); end
    alpha = log(V(:,hi)./V(:,lo)) / log(H(hi)/H(lo));
    v_hub = V(:,lo) .* (hub/H(lo)).^alpha;
end

T  = getcol(W, 'temperature at 100m') + 273.15;        % K
p  = getcol(W, 'pressure at 100m');                     % Pa
if median(p) < 2000; p = p*1000; end                    % guard: kPa -> Pa
rho = p ./ (287.05 * T);
rho(~isfinite(rho)) = 1.225;

v_eq = v_hub .* (rho/1.225).^(1/3);
vc = curve(:,1); pc = curve(:,2);
P_kW = interp1(vc, pc, v_eq, 'linear', 0);
P_kW(v_eq < vc(1) | v_eq > vc(end)) = 0;                % cut-in / cut-out
P_kW(~isfinite(P_kW)) = 0;
end
