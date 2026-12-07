function [cand, tooSmall, stats] = sel_patches(viable, Gf, U, P)
%SEL_PATCHES  Candidate project areas and whether the wind farm fits.
%
%   Buildable cells (viable) are the land where a turbine may stand after every
%   exclusion and setback. A wind farm's project area may contain roads, homes
%   with their setbacks, ditches and small wetlands: turbines simply stay out of
%   those. So buildable cells separated by gaps up to 2 x P.bridge_m (a road and
%   its two setbacks is ~0.55 km) belong to the same project area
%   (morphological closing). Land separated by wider gaps is a different site.
%
%   Large project areas are split into compact candidate sites of about
%   P.siteWindowKm x P.siteWindowKm (a wind farm is one compact cluster, not
%   turbines scattered across a region). For each candidate site:
%     footprint  = area of the closed project area (km2)
%     turbines   = greedy placement on buildable cells, best wind first, each
%                  at least P.minSpacingD rotor diameters from the others
%     needed N   = turbines to meet the annual load at the placed turbines' wind
%   A site is a candidate if the needed turbines fit AND the footprint gives each
%   turbine its 5D x 8D share (P.km2PerTurbine). PV is not counted here.

cellArow = (Gf.res*111.32*cosd(Gf.lat(:))) * (Gf.res*110.57);        % km2 per cell, by row
closed = gis_buffer(viable, P.bridge_m, Gf);                           % dilate ...
closed = ~gis_buffer(~closed, P.bridge_m, Gf) | viable;                % ... then erode (closing)
[L, n] = gis_label(closed);
ug = linspace(max(0.5, min(U(viable))-0.01), max(U(viable))+0.01, 80);
cg = v150_cf_est(ug, P.hub, P.curve, P.weibullK, P.shearAlpha, P.lossWind);
sepKm = P.minSpacingD*P.rotor/1000;

idxAll = find(L > 0);
[ra, ca] = ind2sub(size(viable), idxAll);
wdLat = P.siteWindowKm/110.57; wdLon = P.siteWindowKm/(111.32*cosd(mean(Gf.lat)));
wx = floor((reshape(Gf.lon(ca), [], 1) - Gf.lon(1))/wdLon); wy = floor((Gf.lat(1) - Gf.lat(ra))/wdLat);
key = double(L(idxAll))*1e6 + wx*1000 + wy;                 % project area x site window
[lab, o] = sort(key); idxAll = idxAll(o);
edges = [0; find(diff(lab)); numel(lab)];
cand = struct([]); tooSmall = false(size(viable)); stats.nSmall = 0; stats.smallKm2 = 0;
for p = 1:numel(edges)-1
    idx = idxAll(edges(p)+1:edges(p+1));
    [rr, ~] = ind2sub(size(viable), idx);
    foot = sum(cellArow(rr));
    b = idx(viable(idx));                                              % buildable cells in this area
    if foot < P.minPatchKm2Abs || numel(b) < 2
        tooSmall(b) = true; stats.nSmall = stats.nSmall + 1; stats.smallKm2 = stats.smallKm2 + foot; continue
    end
    [br, bc] = ind2sub(size(viable), b);
    lon = reshape(Gf.lon(bc), [], 1); lat = reshape(Gf.lat(br), [], 1);
    cf = interp1(ug, cg, double(U(b)));
    % greedy turbine placement (best wind first), on at most 20,000 best cells
    [~, ord] = sort(cf, 'descend'); ord = ord(1:min(end, 20000));
    capN = max(60, 3*ceil(P.annualLoad/(P.ratedMW*8760*max(cf))));
    pick = zeros(capN, 1); np = 0;
    kx = 111.32*cosd(mean(lat)); ky = 110.57;
    for q = ord.'
        if np == 0 || all(hypot((lon(pick(1:np)) - lon(q))*kx, (lat(pick(1:np)) - lat(q))*ky) >= sepKm)
            np = np + 1; pick(np) = q;
            if np >= capN; break; end
        end
    end
    pick = pick(1:np);
    % turbines needed, using the wind at the best positions that would be used
    N = ceil(P.annualLoad/(P.ratedMW*8760*cf(pick(1))));
    for it = 1:4
        k = min(np, N); cfTop = mean(cf(pick(1:k)));
        N = ceil(P.annualLoad/(P.ratedMW*8760*cfTop));
    end
    req = N*P.km2PerTurbine;
    if np < N || foot < req
        tooSmall(b) = true; stats.nSmall = stats.nSmall + 1; stats.smallKm2 = stats.smallKm2 + foot; continue
    end
    use = pick(1:N);
    [~, j] = min(hypot(lon(use) - mean(lon(use)), lat(use) - mean(lat(use))));
    s = struct('patch', p, 'area_km2', foot, 'buildable_km2', sum(cellArow(br)), 'N', N, 'nFit', np, ...
               'req_km2', req, 'cf', cfTop, 'U100', mean(double(U(b(use)))), ...
               'lon', lon(use(j)), 'lat', lat(use(j)));
    s.turbXY = [lon(use) lat(use)];
    sub = round(linspace(1, numel(b), min(3000, numel(b))));
    s.cellsXY = [lon(sub) lat(sub)];
    if isempty(cand); cand = s; else; cand(end+1) = s; end %#ok<AGROW>
end
end
