function [zen, az] = solar_position(dn_utc, lat, lon)
%SOLAR_POSITION  Solar zenith and azimuth (degrees) from the NOAA
%solar-position equations (accurate to about 0.01 deg for 1800-2100).
%   dn_utc : datenum in UTC (vector)
%   az     : degrees clockwise from north (90 = east, 180 = south)

jd = dn_utc + 1721058.5;                     % datenum -> Julian day
jc = (jd - 2451545) / 36525;                 % Julian century
L0 = mod(280.46646 + jc.*(36000.76983 + jc*0.0003032), 360);
M  = 357.52911 + jc.*(35999.05029 - 0.0001537*jc);
e  = 0.016708634 - jc.*(0.000042037 + 0.0000001267*jc);
C  = sind(M).*(1.914602 - jc.*(0.004817 + 0.000014*jc)) ...
   + sind(2*M).*(0.019993 - 0.000101*jc) + sind(3*M)*0.000289;
om = 125.04 - 1934.136*jc;
lam = L0 + C - 0.00569 - 0.00478*sind(om);
eps0 = 23 + (26 + (21.448 - jc.*(46.815 + jc.*(0.00059 - jc*0.001813)))/60)/60;
epsl = eps0 + 0.00256*cosd(om);
decl = asind(sind(epsl).*sind(lam));
y = tand(epsl/2).^2;
eot = 4*(180/pi)*( y.*sind(2*L0) - 2*e.*sind(M) + 4*e.*y.*sind(M).*cosd(2*L0) ...
      - 0.5*y.^2.*sind(4*L0) - 1.25*e.^2.*sind(2*M) );           % minutes
tst = mod(mod(dn_utc,1)*1440 + eot + 4*lon, 1440);                % true solar time
ha  = tst/4 - 180;                                                % hour angle
cz  = sind(lat)*sind(decl) + cosd(lat)*cosd(decl).*cosd(ha);
zen = acosd(max(min(cz, 1), -1));
az  = mod(atan2d(sind(ha), cosd(ha)*sind(lat) - tand(decl)*cosd(lat)) + 180, 360);
end
