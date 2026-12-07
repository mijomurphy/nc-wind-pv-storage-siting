function [P_ac, out] = pv_power_1mw(S, lat, lon, pv)
%PV_POWER_1MW  Hourly AC output (MW) of a 1 MWac PV plant from NSRDB data.
%Any other plant size = this result times its MWac rating.
%
%   S  : struct from read_nlr_csv for an 'nsrdb' file (UTC timestamps)
%   pv : parameters (see default_pv_params.m)
%
%   Model chain (same structure as PVWatts):
%   solar position (NOAA) -> angle of incidence (fixed tilt or 1-axis
%   tracker) -> plane-of-array irradiance (Hay-Davies sky diffuse +
%   ground-reflected) -> cell temperature (Sandia SAPM, open rack) ->
%   DC power with module temperature coefficient -> DC system losses ->
%   inverter efficiency -> clipping at the AC rating.

ghi = max(getcol(S, '^GHI$'), 0);
dni = max(getcol(S, '^DNI$'), 0);
dhi = max(getcol(S, '^DHI$'), 0);
Ta  = getcol(S, '^Temperature$');
ws  = getcol(S, '^Wind Speed$');
try
    alb = getcol(S, 'Albedo');  alb(~isfinite(alb)) = 0.2;
catch
    alb = 0.2*ones(size(ghi));
end

[zen, az] = solar_position(S.dn, lat, lon);
sx = sind(zen).*sind(az);  sy = sind(zen).*cosd(az);  sz = cosd(zen);   % E, N, Up

switch lower(pv.mount)
    case 'tracker'   % horizontal N-S axis, east-west tracking, no backtracking
        R = atan2d(sx, sz);
        R = max(min(R, pv.maxAngle), -pv.maxAngle);
        tilt = abs(R);
        cosAOI = cosd(R).*sz + sind(R).*sx;
    case 'fixed'     % south facing
        tilt = pv.tilt * ones(size(zen));
        cosAOI = cosd(pv.tilt).*sz - sind(pv.tilt).*sy;     % normal = (0, -sin t, cos t)
    otherwise
        error('pv.mount must be tracker or fixed');
end
cosAOI = max(cosAOI, 0);
cosAOI(zen >= 90) = 0;

doy  = floor(S.dn - datenum(year(S.dn(1)), 1, 0)); %#ok<DATNM> % S.dn is a serial date
dniE = 1361 * (1 + 0.033*cosd(360*doy/365));          % extraterrestrial DNI
Kb   = min(dni ./ dniE, 1);                            % anisotropy index (beam transmittance, Hay-Davies)
Rb   = cosAOI ./ max(sz, cosd(85));
poa_b = dni .* cosAOI;
poa_d = dhi .* (Kb.*Rb + (1 - Kb).*(1 + cosd(tilt))/2);
poa_g = ghi .* alb .* (1 - cosd(tilt))/2;
poa   = poa_b + poa_d + poa_g;
poa(zen >= 90) = 0;
% incidence-angle loss on beam (ASHRAE, b0 = 0.05)
iam  = max(1 - 0.05*(1./max(cosAOI, 0.05) - 1), 0);
poa_eff = poa_b.*iam + poa_d + poa_g;

Tm = poa .* exp(pv.sapm_a + pv.sapm_b*ws) + Ta;       % module back temperature
Tc = Tm + poa/1000 * pv.sapm_dT;                        % cell temperature

Pdc0 = pv.dcac;                                         % MWdc per MWac
Pdc  = Pdc0 * poa_eff/1000 .* (1 + pv.gamma*(Tc - 25)) * (1 - pv.dcLoss);
Pdc  = max(Pdc, 0);
P_ac = min(Pdc * pv.invEff, 1);                         % clip at 1 MWac

out.poa = poa; out.Tc = Tc; out.zen = zen; out.Pdc = Pdc;
out.clip_MWh = sum(max(Pdc*pv.invEff - 1, 0));
end

function y = year(dn)
v = datevec(dn); y = v(1);
end
