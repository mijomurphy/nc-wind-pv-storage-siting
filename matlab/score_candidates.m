function C = score_candidates(C, P)
%SCORE_CANDIDATES  Weighted score of candidate sites (used only after every
%exclusion has been applied). Each criterion is scaled 0 (worst) to 1
%(best) across the candidates, then combined with the weights in P.w.
%
%  cost  : total annual cost of operation, $/yr
%          = CRF x (turbine capital + grid line + substation)
%            + turbine O&M + land (acres needed x county $/acre x required return)
%          The number of turbines comes from the site's own wind, so
%          better wind means fewer turbines and lower cost.
%  wind  : available wind, net capacity factor of a V150-4.2
%  area  : contiguous area / area required (capped at 3x)
%  airsp : share of the patch under military training airspace
crf = P.cost.rate / (1 - (1 + P.cost.rate)^-P.cost.life);
for i = 1:numel(C)
    kW = C(i).N * P.ratedMW * 1000;
    acres = C(i).req_km2 * 247.105;
    C(i).capex   = kW*P.cost.wind_perkW + C(i).gridKm*P.cost.line_perkm + P.cost.substation;
    C(i).annCost = crf*C(i).capex + kW*P.cost.windOM_perkWyr + acres*C(i).landValue*P.cost.rate;
    C(i).areaRatio = min(C(i).area_km2 / C(i).req_km2, 3);
end
s_cost  = scale01(-[C.annCost]);
s_wind  = scale01([C.cf]);
s_area  = scale01([C.areaRatio]);
s_airsp = scale01(-[C.softFrac]);
for i = 1:numel(C)
    C(i).s_cost = s_cost(i); C(i).s_wind = s_wind(i); C(i).s_area = s_area(i); C(i).s_airsp = s_airsp(i);
    C(i).score = P.w.cost*s_cost(i) + P.w.wind*s_wind(i) + P.w.area*s_area(i) + P.w.airsp*s_airsp(i);
end
end

function s = scale01(x)
r = max(x) - min(x);
if r <= 0; s = ones(size(x)); else, s = (x - min(x)) / r; end
end
