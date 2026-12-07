%% SITE_PLAN  Site plan of the selected site on satellite imagery (final report, Parts B and D).
% Shows the buildable land of the project area, the turbine positions, the land the
% recommended PV plant needs (placed on buildable land next to the substation, among the
% turbines), the substation, transmission lines of 115 kV and above, and nearby protected land.
% Run after run_all (uses results\final_site.mat and the cached GIS layers). About 1 minute.
clc; close all;
try, s_ = settings; s_.matlab.appearance.figure.GraphicsTheme.TemporaryValue = 'light'; catch, end
S = load(fullfile('results', 'final_site.mat')); site = S.site; P = S.params;
pvMWac = 30; acresPerMWac = 6.5;                         % recommended PV size (Part D) and tracker land use
pvKm2 = pvMWac*acresPerMWac*0.0040469;                   % acres -> km2
nTurb = site.N;
dLat = 0.075; dLon = 0.095;                               % map extent around the site
bb = [site.lon - dLon, site.lat - dLat, site.lon + dLon, site.lat + dLat];

% buildable land from the saved stage-2 result (design case)
ck = fullfile(P.gisDir, sprintf('stage2_wetland%g_res%g.mat', P.setback.wetland_m, P.fineRes));
if ~exist(ck, 'file'); ck = fullfile(pwd, 'data', 'gis', 'stage2_wetland305_res0.001.mat'); end
K = load(ck); G = K.Gf;
cI = find(G.lon >= bb(1) & G.lon <= bb(3)); rI = find(G.lat >= bb(2) & G.lat <= bb(4));
code = K.code(rI, cI); lon = G.lon(cI); lat = G.lat(rI);
buildable = code == 0 | code == 22;

% PV blocks: buildable cells closest to the substation, outside a 1 rotor-diameter ring around each turbine
tx = site.turbXY(1:nTurb, :);
[LON, LAT] = meshgrid(lon, lat);
kmx = 111.32*cosd(site.lat); kmy = 110.57;
nearT = false(size(LON));
for t = 1:nTurb
    nearT = nearT | hypot((LON - tx(t,1))*kmx, (LAT - tx(t,2))*kmy) < 0.15;
end
% substation: buildable cell of the project area closest to a >=115 kV line
L = load(fullfile(P.gisDir, 'osm_power_lines.mat')); F = L.F;
hv = false(numel(F), 1);
for j = 1:numel(F)
    v = regexp(char(field_or(F(j).props, 'voltage', '0')), '\d+', 'match');
    hv(j) = ~isempty(v) && max(str2double(v))/1000 >= 115;
end
F = F(hv);
lineXY = zeros(0, 2);
for j = 1:numel(F)
    R = F(j).rings; if ~iscell(R); R = {R}; end
    for k = 1:numel(R); lineXY = [lineXY; densify(R{k}, 0.002); NaN NaN]; end %#ok<AGROW>
end
inBox = lineXY(:,1) >= bb(1) & lineXY(:,1) <= bb(3) & lineXY(:,2) >= bb(2) & lineXY(:,2) <= bb(4);
cand = find(buildable & hypot((LON - site.lon)*kmx, (LAT - site.lat)*kmy) < 4);
dBest = inf; sub = [site.lon site.lat];
pts = lineXY(inBox & ~isnan(lineXY(:,1)), :);
for i = 1:20:numel(cand)
    d = min(hypot((pts(:,1) - LON(cand(i)))*kmx, (pts(:,2) - LAT(cand(i)))*kmy));
    if d < dBest; dBest = d; sub = [LON(cand(i)) LAT(cand(i))]; end
end
cellKm2 = (G.res*kmx)*(G.res*kmy);
ok = find(buildable & ~nearT);
[~, ord] = sort(hypot((LON(ok) - sub(1))*kmx, (LAT(ok) - sub(2))*kmy));
nPV = min(numel(ok), ceil(pvKm2/cellKm2));
pv = false(size(LON)); pv(ok(ord(1:nPV))) = true;

% figure
f = figure('Color', 'w', 'Position', [60 60 1300 1000]); hold on;
[BM, okBM] = gis_basemap(bb, 1600, round(1600*dLat/dLon/cosd(site.lat)), 'imagery', P.gisDir);
if okBM; image([bb(1) bb(3)], [bb(4) bb(2)], BM); end
A = zeros([size(buildable) 3]); A(:,:,2) = 1;                       % buildable land: green
h = image(lon, lat, A); set(h, 'AlphaData', 0.35*double(buildable & ~pv));
pvRGB = zeros([size(pv) 3]); pvRGB(:,:,1) = 1; pvRGB(:,:,2) = 0.85;              % PV blocks: yellow
h2 = image(lon, lat, pvRGB); set(h2, 'AlphaData', 0.85*double(pv));
% protected land outlines (PAD-US)
try
    Q = load(fullfile(P.gisDir, 'padus.mat')); Fp = Q.F;
    for j = 1:numel(Fp)
        R = Fp(j).rings; if ~iscell(R); R = {R}; end
        for k = 1:numel(R)
            r = R{k}; if any(r(:,1) > bb(1) & r(:,1) < bb(3) & r(:,2) > bb(2) & r(:,2) < bb(4))
                plot(r(:,1), r(:,2), '-', 'Color', [1 0.3 0.3], 'LineWidth', 1); end
        end
    end
catch
end
plot(lineXY(:,1), lineXY(:,2), '-', 'Color', [1 0.6 0], 'LineWidth', 2.2);
th = linspace(0, 2*pi, 60);
for t = 1:nTurb
    plot(tx(t,1) + 0.075/kmx*cos(th), tx(t,2) + 0.075/kmy*sin(th), 'w-', 'LineWidth', 1);
    plot(tx(t,1), tx(t,2), 'o', 'MarkerSize', 9, 'MarkerFaceColor', [0.1 0.4 1], 'MarkerEdgeColor', 'w', 'LineWidth', 1.5);
    text(tx(t,1) + 0.0025, tx(t,2) + 0.002, sprintf('T%d', t), 'Color', 'w', 'FontWeight', 'bold', 'FontSize', 10);
end
plot(sub(1), sub(2), 's', 'MarkerSize', 14, 'MarkerFaceColor', 'r', 'MarkerEdgeColor', 'w', 'LineWidth', 1.5);
text(sub(1) + 0.003, sub(2) - 0.003, 'Project substation', 'Color', 'w', 'FontWeight', 'bold', 'FontSize', 10);
% scale bar 2 km
x0 = bb(1) + 0.01; y0 = bb(2) + 0.008;
plot([x0 x0 + 2/kmx], [y0 y0], 'w-', 'LineWidth', 4); text(x0, y0 + 0.004, '2 km', 'Color', 'w', 'FontWeight', 'bold');
axis([bb(1) bb(3) bb(2) bb(4)]); set(gca, 'DataAspectRatio', [1 cosd(site.lat) 1], 'YDir', 'normal'); box on;
xlabel('Longitude'); ylabel('Latitude');
hl = [plot(NaN, NaN, 's', 'MarkerFaceColor', [0.55 0.9 0.55], 'MarkerEdgeColor', 'none', 'MarkerSize', 10), ...
      plot(NaN, NaN, 's', 'MarkerFaceColor', [1 0.85 0], 'MarkerEdgeColor', 'none', 'MarkerSize', 10), ...
      plot(NaN, NaN, 'o', 'MarkerFaceColor', [0.1 0.4 1], 'MarkerEdgeColor', 'w'), ...
      plot(NaN, NaN, 's', 'MarkerFaceColor', 'r', 'MarkerEdgeColor', 'w'), ...
      plot(NaN, NaN, '-', 'Color', [1 0.6 0], 'LineWidth', 2.2), plot(NaN, NaN, '-', 'Color', [1 0.3 0.3])];
legend(hl, {'buildable land (after all exclusions and setbacks)', sprintf('PV plant, %d MWac (%.1f km^2, %.0f acres)', pvMWac, nPV*cellKm2, nPV*cellKm2/0.0040469), ...
    sprintf('V150-4.2 turbine (%d)', nTurb), 'project substation', 'transmission line >= 115 kV', 'protected land (PAD-US)'}, 'Location', 'northeastoutside');
title(sprintf('Site plan: %s, %.4f N, %.4f W', site.county, site.lat, -site.lon));
if ~exist('results_analysis', 'dir'); mkdir('results_analysis'); end
try, exportgraphics(f, fullfile('results_analysis', 'F_site_plan.png'), 'Resolution', 200); catch, print(f, fullfile('results_analysis', 'F_site_plan.png'), '-dpng', '-r200'); end
fprintf('Saved results_analysis\\F_site_plan.png  (PV: %.2f km2 needed, %.2f km2 placed; substation %.4f N %.4f W, %.2f km from the line)\n', ...
    pvKm2, nPV*cellKm2, sub(2), -sub(1), dBest);
