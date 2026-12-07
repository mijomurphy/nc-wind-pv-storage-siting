%% SITE_SELECTION  GIS site selection for the 14 MW off-grid data center wind farm
% AEEE 4250/5250 - midterm Phase 1 (redo) and input to the final project
%
% Order of work (coarse to fine; exclusions first, weights last):
%   STAGE 1  2 km gate, statewide, legal exclusions only
%            outside NC | Mountain Ridge Protection Act | airport setback |
%            restricted/prohibited airspace | NEXRAD radar no-build zone
%   STAGE 2  ~100 m tiles, only where the gate left land
%            protected land | conservation/managed areas & easements |
%            Natural Heritage areas | critical habitat | historic places &
%            cemeteries | FEMA floodway & V/VE | water | wetlands | slope |
%            developed land | transmission, rail and road setbacks |
%            building setbacks (actual building locations)
%   STAGE 3  wind (WIND Toolkit) read ONLY for the land that survived
%   STAGE 4  contiguous patches large enough for the turbines
%   STAGE 5  candidates scored with weights: total annual cost (turbines
%            needed at that site's wind + land + grid connection), available
%            wind, contiguous area, military airspace/route/radar overlap
%   STAGE 6  top finalists re-scored with hourly WIND Toolkit data -> site
%   PV is not part of site selection: it can go among the turbines and is
%   decided in the storage-sizing step of the final project.
%
% BEFORE RUNNING (keys stay out of this file):
%   setenv('NLR_API_KEY','...');  setenv('NLR_EMAIL','you@school.edu');
%   setenv('NASS_API_KEY','...');   % free key: quickstats.nass.usda.gov/api
% Everything downloaded is cached in .\data; an interrupted run resumes.

clc; close all;
clear P B   % start from fresh parameter structures (scripts share the workspace with earlier runs)
% figures in light theme (newer MATLAB defaults to the desktop's dark theme, which makes labels pale in saved PNGs)
try, s_ = settings; s_.matlab.appearance.figure.GraphicsTheme.TemporaryValue = 'light'; catch, end
try, set(groot, 'defaultFigureColor', 'w', 'defaultAxesColor', 'w', 'defaultAxesXColor', 'k', 'defaultAxesYColor', 'k', ...
    'defaultAxesZColor', 'k', 'defaultTextColor', 'k', 'defaultLegendTextColor', 'k', 'defaultLegendColor', 'w', ...
    'defaultColorbarColor', 'k', 'defaultAxesGridColor', [0.15 0.15 0.15]); catch, end

%% ======================= SETTINGS =======================
if exist('my_keys.m', 'file'); my_keys; end          % keys are read from my_keys.m
P.apiKey  = getenv('NLR_API_KEY');  P.email = getenv('NLR_EMAIL');
P.nassKey = getenv('NASS_API_KEY');
P.dataDir = fullfile(pwd, 'data');  P.gisDir = fullfile(P.dataDir, 'gis');
P.outDir  = fullfile(pwd, 'results');
if ~exist(P.gisDir, 'dir'); mkdir(P.gisDir); end
if ~exist(P.outDir, 'dir'); mkdir(P.outDir); end

P.bbox     = [-84.40 33.80 -75.40 36.62];   % lon/lat box around NC
P.gateRes  = 0.02;     % deg (~2 km)
P.fineRes  = 0.001;    % deg (~100 m)
P.tileDeg  = 0.5;      % fine stage works tile by tile
P.tilePad  = 0.01;     % margin so setbacks from features just outside a tile are kept
P.nlcdFactor = 2;      % NLCD sampled at ~50 m inside each 100 m cell
P.year     = 2013;     % hourly year for finalists (WTK 2007-2014)
P.loadMW = 14;  P.annualLoad = P.loadMW*8760;

% Turbine: Vestas V150-4.2 MW (mode PO1, 1.225 kg/m3)
% Vestas Performance Specification V150-4.0/4.2 MW, doc. 0067-7067 V09 (2018), Tables 7-1/7-2
P.curve = [3.0 81; 3.5 172; 4.0 285; 4.5 424; 5.0 597; 5.5 809; 6.0 1062; 6.5 1361;
           7.0 1709; 7.5 2101; 8.0 2545; 8.5 3014; 9.0 3458; 9.5 3807; 10.0 4038;
           10.5 4143; 11.0 4191; 11.5 4199; 12.0 4200; 20.0 4200; 20.5 4186; 21.0 3870;
           21.5 3373; 22.0 2745; 22.5 2154; 23.0 1805; 23.5 1526; 24.0 1283; 24.5 1116];
P.ratedMW = 4.2; P.rotor = 150; P.hub = 105; P.tip = P.hub + P.rotor/2;   % 180 m tip (590 ft)
P.lossWind = 0.10; P.weibullK = 2.2; P.shearAlpha = 0.20;

% ---- exclusion rules and setbacks (sources in the README) ----
B.airport_m      = 6096;          % 20,000 ft, FAA 14 CFR 77.9 notice distance
B.nexrad_m       = 4000;          % NOAA ROC NEXRAD no-build zone
B.residence_m    = 2.5*P.tip;     % occupied buildings (NC model-style county ordinance, e.g. Tyrrell Co.)
B.otherBuilding_m= 1.1*P.tip;     % other structures (NREL reference siting: 1.1 x tip height)
B.boundary_m     = 1.5*P.tip;     % land of other owners (property line, ordinance 1.5 x)
B.row_m          = 1.5*P.tip;     % public road and railroad rights-of-way (ordinance 1.5 x)
B.transmission_m = 1.1*P.tip;     % transmission lines (NREL reference)
B.water_m        = 305;           % open water (NREL reference siting)
B.wetland_m      = 305;           % design case: NREL's 305 m wetland buffer (corporate-responsibility standard); 0 m (wetlands only, Section 404 basis) runs as a comparison
P.setback = B;
P.maxSlopePct = 25;               % NREL reference siting (erosion)
P.devThresh   = 0.25;             % cell >= 25% NLCD developed (22-24) is excluded outright
P.ridge.minElev_ft = 3000; P.ridge.relief_ft = 500;   % G.S. 113A-206(6)
P.suaHardTypes = {'R', 'P'};      % restricted/prohibited airspace ...
P.suaFloor_ft  = P.tip*3.28084 + 500;   % ... whose floor is below tip height + 500 ft
P.softAsExclusion = false;        % true = treat MOA/W/A, military training routes and the
                                  % NEXRAD 4-36 km zone as exclusions instead of penalties
P.windFloor = 0;                  % optional technical floor (m/s at 100 m), applied AFTER all legal exclusions; 0 = off
P.floodWhere = 'FLD_ZONE IN (''V'',''VE'') OR ZONE_SUBTY LIKE ''%FLOODWAY%''';
% NEXRAD WSR-88D sites in/near NC (lat/lon from NOAA NCEI station list)
P.nexrad = [-78.4898 35.6655; -76.8763 34.7759; -78.4291 33.9892; -77.0073 36.9840; -80.2737 37.0242];
P.nexradMit_m = 36000;            % ROC mitigation zone outer radius (penalty)

% ---- farm footprint -> minimum contiguous area (turbines only) ----
P.km2PerTurbine = (5*P.rotor)*(8*P.rotor)/1e6;   % 5D x 8D = 0.90 km2
P.minPatchKm2Abs = 2;
P.bridge_m = 600;            % buildable land within 2 x 600 m belongs to the same project area
                             % (a public road plus its two 1.5 x tip setbacks is ~0.55 km wide)
P.minSpacingD = 5;           % minimum distance between turbine positions, rotor diameters
P.siteWindowKm = 6.5;        % candidate sites are compact windows of about this size within a project area
P.finalistSepKm = 15;        % finalists must be at least this far apart
% smallest wind farm that could ever meet the load (all turbines at an optimistic 50% CF):
P.minFarmKm2 = ceil(P.annualLoad/(P.ratedMW*8760*0.50)) * P.km2PerTurbine;   % used to skip downloads early

% ---- scoring (used only among candidates; costs are screening values, Part E refines them) ----
P.cost.wind_perkW = 1600;  P.cost.windOM_perkWyr = 45;
P.cost.line_perkm = 1.25e6; P.cost.substation = 6e6;
P.cost.rate = 0.07; P.cost.life = 25; P.minKV = 115;
P.w.cost = 0.45; P.w.wind = 0.25; P.w.area = 0.15; P.w.airsp = 0.15;
P.nFinal = 5;

% ---- data sources ----
U_.tiger = 'https://tigerweb.geo.census.gov/arcgis/rest/services/TIGERweb/';
P.url.state     = [U_.tiger 'State_County/MapServer/0'];
P.url.county    = [U_.tiger 'State_County/MapServer/1'];
P.url.roadsPrim = [U_.tiger 'Transportation/MapServer/2'];
P.url.roadsSec  = [U_.tiger 'Transportation/MapServer/6'];
P.url.roadsLocal= [U_.tiger 'Transportation/MapServer/8'];
P.url.rail      = [U_.tiger 'Transportation/MapServer/9'];
P.url.airport   = 'https://services6.arcgis.com/ssFJjBXIUyZDrSYZ/arcgis/rest/services/US_Airport/FeatureServer/0';
P.url.sua       = 'https://services6.arcgis.com/ssFJjBXIUyZDrSYZ/arcgis/rest/services/Special_Use_Airspace/FeatureServer/0';
P.url.mtr       = 'https://services6.arcgis.com/ssFJjBXIUyZDrSYZ/arcgis/rest/services/MTRSegment/FeatureServer/0';
P.url.padus     = 'https://edits.nationalmap.gov/arcgis/rest/services/PAD-US/PAD_US_4_1/MapServer/0';
P.url.nhpManaged= 'https://ncnhde.natureserve.org/arcgis/rest/services/NC_Public/Managed_Areas/MapServer/0';
P.url.nhpNatural= 'https://ncnhde.natureserve.org/arcgis/rest/services/NC_Public/Natural_Areas/MapServer/0';
P.url.critHab   = 'https://services.arcgis.com/QVENGdaPbd4LUkLV/arcgis/rest/services/USFWS_Critical_Habitat/FeatureServer/0';
P.url.nrhpPts   = 'https://mapservices.nps.gov/arcgis/rest/services/cultural_resources/nrhp_locations/MapServer/0';
P.url.nrhpPoly  = 'https://mapservices.nps.gov/arcgis/rest/services/cultural_resources/nrhp_locations/MapServer/1';
P.url.flood     = 'https://hazards.fema.gov/arcgis/rest/services/public/NFHL/MapServer/28';
P.url.structures= 'https://services2.arcgis.com/FiaPA4ga0iQKduv3/ArcGIS/rest/services/USA_Structures_View/FeatureServer/0';
P.basemap = 'imagery';
% sensitivity runs (set by run_all): change selected settings and write to another folder
if exist('OVERRIDE', 'var') && isstruct(OVERRIDE)
    if isfield(OVERRIDE, 'wetland_m'); P.setback.wetland_m = OVERRIDE.wetland_m; end
    if isfield(OVERRIDE, 'outDir'); P.outDir = fullfile(pwd, OVERRIDE.outDir); if ~exist(P.outDir, 'dir'); mkdir(P.outDir); end; end
    fprintf('*** SENSITIVITY RUN: wetland buffer %g m, results in %s ***\n', P.setback.wetland_m, P.outDir);
end
% earlier candidate sites to report against the same rules (midterm Site B and the partner's Site C)
P.checkSites = {'Midterm Site B (Murphy)', 36.2100, -76.4421; 'Partner Site C (Franklin Co.)', 36.04918, -78.17938};

% exclusion codes (first reason that applies wins, coarse to fine)
names = {'viable', 'outside NC', 'Ridge Law', 'airport setback', 'restricted airspace', 'NEXRAD no-build', ...
         'protected land', 'managed areas/easements', 'Natural Heritage area', 'critical habitat', ...
         'historic place/cemetery', 'floodway / V zone', 'open water', 'wetland', 'slope > 25%', ...
         'developed land', 'transmission setback', 'railroad setback', 'road setback', 'building setback', ...
         'military/radar (if excluded)', 'wind below floor', 'patch too small'};
f = {'viable','outsideNC','ridge','airport','airspace','nexrad','protected','managed','natural','habitat', ...
     'cultural','flood','water','wetland','slope','developed','transmission','rail','road','building', ...
     'military','windFloor','tooSmall'};
for k = 1:numel(f); P.code.(f{k}) = k - 1; end
C = P.code;
setc = @(code, M, c) code + uint8(c) .* uint8(M & code == 0);
bboxN = P.bbox + [-0.15 -0.15 0.15 0.15];

%% ======================= STAGE 1: 2 km LEGAL GATE =======================
fprintf('===== STAGE 1: 2 km legal gate =====\n');
Lyr.state  = add_bb(gis_arcgis_query(P.url.state,  P.bbox, 'STATE=''37''', fullfile(P.gisDir, 'nc_state.mat'), 0.0005));
Lyr.county = add_bb(gis_arcgis_query(P.url.county, P.bbox, 'STATE=''37''', fullfile(P.gisDir, 'nc_counties.mat'), 0.001));

Gg.res = P.gateRes;
Gg.lon = P.bbox(1)+Gg.res/2 : Gg.res : P.bbox(3);
Gg.lat = (P.bbox(4)-Gg.res/2 : -Gg.res : P.bbox(2)).';
[GLON, GLAT] = meshgrid(Gg.lon, Gg.lat);
gateCode = zeros(size(GLON), 'uint8');
f4 = round(P.gateRes/0.005);
anyblk = @(M) squeeze(any(any(reshape(M(1:f4*floor(end/f4), 1:f4*floor(size(M,2)/f4)), ...
                f4, floor(size(M,1)/f4), f4, floor(size(M,2)/f4)), 1), 3));
put = @(A, Bm) A | padarray_(Bm, size(A));

% outside NC: a 2 km cell is dropped only if no part of it is in the state
Gs.res = 0.005; Gs.lon = P.bbox(1)+Gs.res/2 : Gs.res : P.bbox(3); Gs.lat = (P.bbox(4)-Gs.res/2 : -Gs.res : P.bbox(2)).';
ncGate = put(false(size(GLON)), anyblk(gis_rasterize(Lyr.state, Gs)));
gateCode = setc(gateCode, ~ncGate, C.outsideNC);

% Mountain Ridge Protection Act (G.S. 113A-206): >= 3,000 ft and >= 500 ft above the valley floor
[Z, ~, ~] = gis_elevation(P.bbox, 0.005, P.gisDir, 'state');
Zft = Z*3.28084; Zmin = Zft;
for di = -3:3; for dj = -3:3; Zmin = min(Zmin, circshift(Zft, [di dj])); end; end
ridge = Zft >= P.ridge.minElev_ft & (Zft - Zmin) >= P.ridge.relief_ft;
gateCode = setc(gateCode, put(false(size(GLON)), anyblk(ridge)), C.ridge);

% airports: public-use aerodromes plus military airfields
Fa = gis_arcgis_query(P.url.airport, bboxN, 'TYPE_CODE=''AD''', fullfile(P.gisDir, 'airports.mat'), 0, '*');
keep = arrayfun(@(s) field_or(s.props, 'PRIVATEUSE', 0) == 0 || strcmpi(field_or(s.props, 'MIL_CODE', ''), 'MIL'), Fa);
Fa = Fa(keep);
Lyr.airports = cell2mat(arrayfun(@(s) s.rings{1}(1, 1:2), Fa(:), 'UniformOutput', false));
fprintf('  %d public-use and military airports\n', size(Lyr.airports, 1));
halfDiag = hypot(P.gateRes*111.32*cosd(35.5), P.gateRes*110.57)/2;
dG = inf(size(GLON)); dR = inf(size(GLON));
for a = 1:size(Lyr.airports, 1)
    dG = min(dG, hypot((GLON - Lyr.airports(a,1))*111.32.*cosd(GLAT), (GLAT - Lyr.airports(a,2))*110.57));
end
gateCode = setc(gateCode, dG + halfDiag < P.setback.airport_m/1000, C.airport);

% special use airspace: restricted/prohibited with a floor below tip + 500 ft are excluded
Fs = gis_arcgis_query(P.url.sua, bboxN, '1=1', fullfile(P.gisDir, 'sua.mat'), 0.001, '*');
tc  = arrayfun(@(s) upper(strtrim(char(field_or(s.props, 'TYPE_CODE', '')))), Fs, 'UniformOutput', false);
low = arrayfun(@(s) str2double(char(string_(field_or(s.props, 'LOWER_VAL', '0')))), Fs);
hard = ismember(tc, P.suaHardTypes) & (low < P.suaFloor_ft | isnan(low));
fprintf('  airspace types found: %s; %d restricted/prohibited areas reach below %.0f ft\n', ...
        strjoin(unique(tc), ', '), sum(hard), P.suaFloor_ft);
Lyr.suaHard = add_bb(Fs(hard));
Lyr.suaSoft = add_bb(Fs(~hard));
gateCode = setc(gateCode, gis_rasterize(Lyr.suaHard, Gg), C.airspace);

% NEXRAD no-build zone
Lyr.nexrad = P.nexrad;
for a = 1:size(P.nexrad, 1)
    dR = min(dR, hypot((GLON - P.nexrad(a,1))*111.32.*cosd(GLAT), (GLAT - P.nexrad(a,2))*110.57));
end
gateCode = setc(gateCode, dR + halfDiag < P.setback.nexrad_m/1000, C.nexrad);

cellAg = (P.gateRes*111.32*cosd(GLAT)) .* (P.gateRes*110.57);
fprintf('  gate result (km2):');
for c = 0:5; fprintf(' %s %.0f |', names{c+1}, sum(cellAg(gateCode == c))); end
fprintf('\n');

%% ======================= STAGE 2: ~100 m TILES =======================
fprintf('\n===== STAGE 2: fine exclusions in tiles with land left =====\n');
% statewide vector layers (one download each)
Lyr.padus      = add_bb(gis_arcgis_query(P.url.padus,      bboxN, '1=1', fullfile(P.gisDir, 'padus.mat'), 0.0002, 'Unit_Nm'));
Lyr.nhpManaged = add_bb(gis_arcgis_query(P.url.nhpManaged, bboxN, '1=1', fullfile(P.gisDir, 'nhp_managed.mat'), 0.0002, '*'));
Lyr.nhpNatural = add_bb(gis_arcgis_query(P.url.nhpNatural, bboxN, '1=1', fullfile(P.gisDir, 'nhp_natural.mat'), 0.0002, '*'));
Lyr.critHab    = add_bb(gis_arcgis_query(P.url.critHab,    bboxN, '1=1', fullfile(P.gisDir, 'crithab.mat'), 0.0002, '*'));
Lyr.nrhpPts    = add_bb(gis_arcgis_query(P.url.nrhpPts,    bboxN, '1=1', fullfile(P.gisDir, 'nrhp_pts.mat'), 0, '*'));
Lyr.nrhpPoly   = add_bb(gis_arcgis_query(P.url.nrhpPoly,   bboxN, '1=1', fullfile(P.gisDir, 'nrhp_poly.mat'), 0.0002, '*'));
Lyr.rail       = add_bb(gis_arcgis_query(P.url.rail,       bboxN, '1=1', fullfile(P.gisDir, 'rail.mat'), 0.0002, 'MTFCC'));
Lyr.roadsMajor = add_bb([gis_arcgis_query(P.url.roadsPrim, bboxN, '1=1', fullfile(P.gisDir, 'roads_primary.mat'), 0.0002, 'MTFCC'), ...
                         gis_arcgis_query(P.url.roadsSec,  bboxN, '1=1', fullfile(P.gisDir, 'roads_secondary.mat'), 0.0002, 'MTFCC')]);
ovb = sprintf('(%.3f,%.3f,%.3f,%.3f)', bboxN(2), bboxN(1), bboxN(4), bboxN(3));
Lyr.txAll = add_bb(gis_overpass('[out:json][timeout:300];way["power"="line"]{{BBOX}};out tags geom;', bboxN, fullfile(P.gisDir, 'osm_power_lines.mat')));
kv = arrayfun(@(s) max([0, str2double(regexp(char(field_or(s.props, 'voltage', '0')), '\d+', 'match'))])/1000, Lyr.txAll);
Lyr.tx = Lyr.txAll(kv >= 69);
Lyr.cemetery = add_bb(gis_overpass('[out:json][timeout:300];(way["landuse"="cemetery"]{{BBOX}};way["amenity"="grave_yard"]{{BBOX}};);out tags geom;', ...
                      bboxN, fullfile(P.gisDir, 'osm_cemeteries.mat')));

Gf.res = P.fineRes;
Gf.lon = P.bbox(1)+Gf.res/2 : Gf.res : P.bbox(3);
Gf.lat = (P.bbox(4)-Gf.res/2 : -Gf.res : P.bbox(2)).';
code = zeros(numel(Gf.lat), numel(Gf.lon), 'uint8');
rG = min(numel(Gg.lat), floor((P.bbox(4) - Gf.lat)/P.gateRes) + 1);
cG = min(numel(Gg.lon), floor((Gf.lon - P.bbox(1))/P.gateRes) + 1);
tilesN = 0; tilesDone = 0;
nT = round(P.tileDeg/P.fineRes);
% checkpoint: a finished stage 2 with the same wetland buffer and resolution is re-used
ckFile = fullfile(P.gisDir, sprintf('stage2_wetland%g_res%g.mat', P.setback.wetland_m, P.fineRes));
haveCk = false;
if exist(ckFile, 'file')
    CK = load(ckFile);
    if isequal(size(CK.code), size(code)) && abs(CK.Gf.res - Gf.res) < 1e-12
        code = uint8(CK.code); haveCk = true;
        fprintf('  re-using finished tiles from %s\n  (delete that file to redo stage 2)\n', ckFile);
    end
    clear CK
end
if ~haveCk
for r0 = 1:nT:numel(Gf.lat)
    for c0 = 1:nT:numel(Gf.lon)
        rr = r0:min(r0+nT-1, numel(Gf.lat)); cc = c0:min(c0+nT-1, numel(Gf.lon));
        core = gateCode(rG(rr), cG(cc));
        tilesN = tilesN + 1;
        if any(core(:) == 0)
            tilesDone = tilesDone + 1;
            bbT = [Gf.lon(cc(1)) - Gf.res/2, Gf.lat(rr(end)) - Gf.res/2, Gf.lon(cc(end)) + Gf.res/2, Gf.lat(rr(1)) + Gf.res/2];
            tt = tic;
            fprintf('  tile %d (lon %.2f, lat %.2f) - %s\n', tilesN, bbT(1), bbT(2), char(datetime('now', 'Format', 'HH:mm')));
            core = sel_tile(tilesN, bbT, core, P, Lyr, Gg, gateCode);
            ca = (Gf.res*111.32*cosd(bbT(2)))*(Gf.res*110.57);
            cnt = accumarray(double(core(:)) + 1, 1, [numel(names) 1]) * ca;
            [cs, ci] = sort(cnt(3:end), 'descend'); ci = ci + 2;
            fprintf('    done in %.1f min; buildable here: %.0f km2; main exclusions: %s\n', toc(tt)/60, cnt(1), ...
                strjoin(arrayfun(@(k) sprintf('%s %.0f', names{ci(k)}, cs(k)), find(cs(1:4) > 0)', 'UniformOutput', false), ', '));
        end
        code(rr, cc) = core;
    end
end
fprintf('  %d of %d tiles needed fine processing\n', tilesDone, tilesN);
save(ckFile, 'code', 'Gf', '-v7');
fprintf('  stage 2 saved to %s\n', ckFile);
end

%% ======================= STAGE 3: WIND ON VIABLE LAND ONLY =======================
fprintf('\n===== STAGE 3: wind resource on the remaining land =====\n');
viable = code == 0;
[vr, vc] = find(viable);
vbb = [Gf.lon(min(vc)) Gf.lat(max(vr)) Gf.lon(max(vc)) Gf.lat(min(vr))] + [-0.3 -0.3 0.3 0.3];
Wsites = gis_wtk_sites(vbb, P.dataDir);      % only sites around the viable land are read
U = nan(size(code), 'single');
U(viable) = wtk_interp(Wsites.lon, Wsites.lat, Wsites.ws, reshape(Gf.lon(vc), [], 1), Gf.lat(vr));
if P.windFloor > 0
    code = setc(code, viable & U < P.windFloor, C.windFloor); viable = code == 0;
end

%% ======================= STAGE 4: CONTIGUOUS PATCHES =======================
fprintf('\n===== STAGE 4: contiguous land large enough for the turbines =====\n');
[cand, tooSmall, pst] = sel_patches(viable, Gf, U, P);
code = setc(code, tooSmall, C.tooSmall);
siteFound = ~isempty(cand);
if ~siteFound
    % no viable site under these rules: record why, then stop cleanly so run_all can carry on
    cellAf = @(M) sum(sum(M .* ((Gf.res*111.32*cosd(Gf.lat)) * (Gf.res*110.57) * ones(1, numel(Gf.lon)))));
    fid = fopen(fullfile(P.outDir, 'exclusion_area_km2.csv'), 'w'); fprintf(fid, 'reason,area_km2\n');
    for c = 0:numel(names)-1; fprintf(fid, '%s,%.1f\n', names{c+1}, cellAf(code == c)); end
    fclose(fid);
    fid = fopen(fullfile(P.outDir, 'NO_VIABLE_SITE.txt'), 'w');
    fprintf(fid, 'No contiguous site large enough for %d turbines survived the exclusions.\n', ceil(P.minFarmKm2/0.9));
    fprintf(fid, 'Wetland buffer: %g m. Land left before the contiguity test: %.1f km2; %d patches were too small for the farm.\n', ...
        P.setback.wetland_m, cellAf(viable), pst.nSmall);
    fprintf(fid, 'See exclusion_area_km2.csv for what removed the land.\n'); fclose(fid);
    code = int8(code); save(fullfile(P.outDir, 'no_site_state.mat'), 'code', 'Gf', 'names', '-v7');
    fprintf('\n*** NO VIABLE SITE with these rules (wetland buffer %g m). Details in %s ***\n', P.setback.wetland_m, P.outDir);
    return
end
nC = numel(cand);
fprintf('  %d candidate site(s); %d patches too small\n', nC, pst.nSmall);

%% ======================= STAGE 5: SCORE CANDIDATES =======================
fprintf('\n===== STAGE 5: weighted scoring of candidates =====\n');
txHV = Lyr.txAll(kv >= P.minKV);
txXY = cell2mat(arrayfun(@(s) densify(s.rings{1}, 0.0025), txHV(:), 'UniformOutput', false));
% military training routes: centreline +/- published width (nautical miles)
Fm = gis_arcgis_query(P.url.mtr, bboxN, '1=1', fullfile(P.gisDir, 'mtr.mat'), 0.001, 'IDENT,WIDTHLEFT,WIDTHRIGHT');
cNames = arrayfun(@(s) char(field_or(s.props, 'NAME', field_or(s.props, 'BASENAME', '?'))), Lyr.county, 'UniformOutput', false);
cLV = gis_land_value(cNames, P.dataDir, P.nassKey);
for i = 1:nC
    xy = cand(i).cellsXY;
    cand(i).county = '?'; cand(i).landValue = median(cLV);
    for j = 1:numel(Lyr.county)
        in = false;
        for k = 1:numel(Lyr.county(j).rings)
            R = Lyr.county(j).rings{k}; in = xor(in, inpolygon(cand(i).lon, cand(i).lat, R(:,1), R(:,2)));
        end
        if in; cand(i).county = cNames{j}; cand(i).landValue = cLV(j); break; end
    end
    cand(i).gridKm = min_dist_km(xy, txXY);
    inSoft = false(size(xy,1), 1);
    for j = 1:numel(Lyr.suaSoft)
        in = false(size(xy,1), 1);
        for k = 1:numel(Lyr.suaSoft(j).rings)
            R = Lyr.suaSoft(j).rings{k}; in = xor(in, inpolygon(xy(:,1), xy(:,2), R(:,1), R(:,2)));
        end
        inSoft = inSoft | in;
    end
    for j = 1:numel(Fm)
        wnm = max([field_or(Fm(j).props, 'WIDTHLEFT', 4), field_or(Fm(j).props, 'WIDTHRIGHT', 4)]);
        for k = 1:numel(Fm(j).rings)
            d = min_dist_each_km(xy, densify(Fm(j).rings{k}(:,1:2), 0.005));
            inSoft = inSoft | d < wnm*1.852;
        end
    end
    for a = 1:size(P.nexrad, 1)
        dk = hypot((xy(:,1) - P.nexrad(a,1))*111.32.*cosd(xy(:,2)), (xy(:,2) - P.nexrad(a,2))*110.57);
        inSoft = inSoft | dk < P.nexradMit_m/1000;
    end
    cand(i).softFrac = mean(inSoft);
end
if P.softAsExclusion
    cand = cand([cand.softFrac] < 0.5);
    if isempty(cand); error('No candidate left when military/radar zones are exclusions.'); end
    nC = numel(cand);
end
cand = score_candidates(cand, P);
[~, ord] = sort([cand.score], 'descend'); cand = cand(ord);
print_table(cand, min(nC, 15), 'Candidates (screening estimate of wind)');

% --- how the earlier candidate sites fare under the same rules ---
chk = struct([]);
for q = 1:size(P.checkSites, 1)
    la = P.checkSites{q,2}; lo = P.checkSites{q,3};
    [~, rq] = min(abs(Gf.lat - la)); [~, cq] = min(abs(Gf.lon - lo));
    cq_code = code(rq, cq);
    Uq = wtk_interp(Wsites.lon, Wsites.lat, Wsites.ws, lo, la);
    cfq = v150_cf_est(Uq, P.hub, P.curve, P.weibullK, P.shearAlpha, P.lossWind);
    gk = min_dist_km([lo la], txXY);
    inCand = 0;
    for i = 1:nC
        if min(hypot(cand(i).cellsXY(:,1) - lo, cand(i).cellsXY(:,2) - la)) < 0.003; inCand = i; break; end
    end
    chk(q).name = P.checkSites{q,1}; chk(q).lat = la; chk(q).lon = lo; chk(q).U100 = Uq; chk(q).cfV150 = cfq;
    chk(q).Nturb = ceil(P.annualLoad/(P.ratedMW*8760*cfq)); chk(q).gridKm = gk;
    chk(q).status = names{cq_code + 1}; chk(q).candidateRank = inCand;
    fprintf('  %s: %s; WTK mean wind %.2f m/s at 100 m, V150 CF %.1f%% (%d turbines), %.1f km to >=%d kV; candidate rank %d\n', ...
        chk(q).name, chk(q).status, Uq, 100*cfq, chk(q).Nturb, gk, P.minKV, inCand);
end
write_csv(fullfile(P.outDir, 'earlier_sites_check.csv'), chk);

%% ======================= STAGE 6: FINALISTS WITH HOURLY WIND =======================
fprintf('\n===== STAGE 6: finalists with hourly WIND Toolkit data (2007-2014) =====\n');
% finalists: best-scored candidates that are at least P.finalistSepKm apart
pickF = 1;
for i = 2:nC
    if numel(pickF) >= P.nFinal; break; end
    d = hypot(([cand(pickF).lon] - cand(i).lon)*111.32*cosd(cand(i).lat), ([cand(pickF).lat] - cand(i).lat)*110.57);
    if all(d >= P.finalistSepKm); pickF(end+1) = i; end %#ok<SAGROW>
end
fin = cand(pickF); nF = numel(fin);
% every finalist is judged on all 8 WIND Toolkit years (2007-2014), not one year,
% so a single unusually windy or calm year cannot decide the site
yrs = 2007:2014;
for i = 1:nF
    cfY = zeros(size(yrs)); wo = zeros(size(yrs));
    for j = 1:numel(yrs)
        Wh = read_nlr_csv(nlr_download('wtk', fin(i).lat, fin(i).lon, yrs(j), P.dataDir, P.apiKey, P.email));
        P1 = wind_turbine_power(Wh, P.hub, P.curve);
        cfY(j) = sum(P1)/1000*(1 - P.lossWind)/(P.ratedMW*numel(P1));
        Nj = ceil(P.annualLoad/(cfY(j)*P.ratedMW*8760));
        wo(j) = sum(min(Nj*P1/1000*(1 - P.lossWind), P.loadMW))/(P.loadMW*numel(P1));
    end
    fin(i).cfHourly = mean(cfY);
    fin(i).cf = mean(cfY);
    fin(i).N  = ceil(P.annualLoad/(fin(i).cf*P.ratedMW*8760));
    fin(i).req_km2 = fin(i).N*P.km2PerTurbine;
    fin(i).windOnly = mean(wo);                                 % share of load met hour by hour, wind alone
    fin(i).cfByYear = cfY;
end
keep = [fin.area_km2] >= [fin.req_km2] & [fin.nFit] >= [fin.N];   % must still fit with the hourly turbine count
for i = find(~keep)
    fprintf(['  dropped %s (%.4f N, %.4f W): hourly data give CF %.1f%% (screening estimate %.1f m/s at 100 m), ' ...
             'so %d turbines are needed but only %d fit\n'], fin(i).county, fin(i).lat, -fin(i).lon, 100*fin(i).cf, fin(i).U100, fin(i).N, min(fin(i).nFit, floor(fin(i).area_km2/P.km2PerTurbine)));
end
fin = fin(keep);
fin = score_candidates(fin, P);
[~, ord] = sort([fin.score], 'descend'); fin = fin(ord); nF = numel(fin);
print_table(fin, nF, 'Finalists (hourly data, mean of 2007-2014)');
best = fin(1);
cfY = best.cfByYear;
[~, iTyp] = min(abs(cfY - mean(cfY)));
best.cfByYear = cfY; best.years = yrs; best.typicalYear = yrs(iTyp);
fprintf(['\n>>> SELECTED SITE: %s, %.4f N, %.4f W\n' ...
         '    %d x V150-4.2 (%.1f MW) at %d m hub, net CF %.1f%% in %d (typical year), %.1f%% mean 2007-2014\n' ...
         '    contiguous area %.1f km2 (turbines need %.1f), %.1f km to >=%d kV line, land $%.0f/acre\n' ...
         '    total annual cost $%.2f M/yr; wind alone meets %.1f%% of the load hour by hour\n'], ...
         best.county, best.lat, -best.lon, best.N, best.N*P.ratedMW, P.hub, 100*cfY(iTyp), yrs(iTyp), ...
         100*mean(cfY), best.area_km2, best.req_km2, best.gridKm, P.minKV, best.landValue, best.annCost/1e6, 100*best.windOnly);

%% ======================= FIGURES =======================
ds = 3;                                               % plot every 3rd cell (~300 m) to keep figures light
pl.lon = Gf.lon(1:ds:end); pl.lat = Gf.lat(1:ds:end);
pl.code = code(1:ds:end, 1:ds:end); pl.U = U(1:ds:end, 1:ds:end);
[BM, okBM] = gis_basemap(P.bbox, 2400, round(2400*(P.bbox(4)-P.bbox(2))/(P.bbox(3)-P.bbox(1))/cosd(35.3)), P.basemap, P.gisDir);
cl = [prctile_(double(U(viable)), 1) prctile_(double(U(viable)), 99)];
cellAf = @(M) sum(sum(M .* ((Gf.res*111.32*cosd(Gf.lat)) * (Gf.res*110.57) * ones(1, numel(Gf.lon)))));
potKm2  = cellAf(code == 0 | code == C.tooSmall);
contKm2 = cellAf(code == 0);
passage = sprintf(['Why the second mask: the upper map shows all %.0f km2 of land where a turbine may stand after every legal and ' ...
    'physical exclusion and setback. That is not enough, because the whole wind farm must fit in one project area. ' ...
    'Roads, homes and ditches inside a project area are normal - turbines just keep their setbacks - so buildable land ' ...
    'separated by gaps of up to %.1f km is treated as one area, while wider gaps separate sites. Meeting the 122,640 MWh/yr ' ...
    'load takes %d to %d V150-4.2 turbines depending on the local wind (fewer where it is stronger); each needs a 5 x 8 ' ...
    'rotor-diameter share (%.2f km2) of the project area and a buildable position at least %d diameters (%.0f m) from the others. ' ...
    'The lower map removes the %d areas where the turbines do not fit; %.0f km2 of buildable land in %d candidate site(s) remains, ' ...
    'and only these are scored. (PV is not counted: it can go among the turbines if the storage step shows it is worth adding.)'], ...
    potKm2, 2*P.bridge_m/1000, min([cand.N]), max([cand.N]), P.km2PerTurbine, P.minSpacingD, P.minSpacingD*P.rotor, ...
    pst.nSmall, contKm2, nC);
fid = fopen(fullfile(P.outDir, 'map_passage.txt'), 'w'); fprintf(fid, '%s\n', passage); fclose(fid);

for fig = 1:3
    if fig < 3
        hf = figure('Position', [40 40 1400 640], 'Color', 'w');
        axs = {axes('Position', [0.06 0.10 0.84 0.80])}; steps = fig;
    else
        hf = figure('Position', [40 20 1300 1250], 'Color', 'w');
        axs = {axes('Position', [0.06 0.57 0.84 0.40]), axes('Position', [0.06 0.05 0.84 0.40])}; steps = [1 2];
    end
    for a = 1:numel(steps)
        axes(axs{a}); hold on; %#ok<LAXES>
        base_map(BM, okBM, P, Lyr);
        if steps(a) == 1; show = pl.code == 0 | pl.code == C.tooSmall; else, show = pl.code == 0; end
        h = imagesc(pl.lon, pl.lat, pl.U); set(h, 'AlphaData', 0.9*double(show & isfinite(pl.U)));
        try, colormap(turbo); catch, colormap(jet); end
        clim(cl); cb = colorbar; ylabel(cb, 'Mean wind speed at 100 m (m/s), WIND Toolkit 2007-2013');
        if steps(a) == 1
            finish_map(P, sprintf('Wind on all land left after every exclusion and setback (%.0f km2)', potKm2));
        else
            for i = 1:nC
                plot(cand(i).turbXY(:,1), cand(i).turbXY(:,2), 'k.', 'MarkerSize', 5);
                text(cand(i).lon, cand(i).lat, sprintf(' %d', i), 'FontSize', 8, 'FontWeight', 'bold', 'Color', 'w');
            end
            plot(best.lon, best.lat, 'p', 'MarkerSize', 20, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', 'k', 'LineWidth', 1.5);
            finish_map(P, sprintf('Only project areas where the turbines fit (%.0f km2, %d sites; dots = turbine positions, star = selected)', contKm2, nC));
        end
    end
    if fig == 3
        annotation(hf, 'textbox', [0.06 0.452 0.84 0.115], 'String', {passage}, 'FitBoxToText', 'off', ...   % MATLAB wraps to the box
            'EdgeColor', [0.4 0.4 0.4], 'BackgroundColor', [0.97 0.97 0.94], 'FontSize', 9.5, 'Color', 'k', ...
            'VerticalAlignment', 'middle', 'Interpreter', 'none');
    end
    fn = {'map2_wind_all_potential_land.png', 'map3_wind_contiguous_candidates.png', 'map2-3_wind_narrowing_with_passage.png'};
    saveas(hf, fullfile(P.outDir, fn{fig}));
end

% exclusion map
f3 = figure('Position', [40 40 1400 640], 'Color', 'w'); hold on;
base_map(BM, okBM, P, Lyr);
cmap = [0.13 0.70 0.20; 1.00 1.00 1.00; 0.55 0.35 0.20; 1.00 0.55 0.00; 0.85 0.10 0.10; 0.70 0.00 0.40;
        0.05 0.40 0.10; 0.45 0.65 0.35; 0.55 0.25 0.75; 1.00 0.55 0.75; 0.00 0.55 0.55; 0.30 0.60 0.85;
        0.10 0.25 0.85; 0.55 0.85 0.95; 0.80 0.70 0.55; 0.25 0.25 0.25; 0.95 0.85 0.00; 0.50 0.50 0.50;
        0.72 0.72 0.72; 0.95 0.35 0.35; 0.45 0.00 0.00; 0.90 0.90 0.60; 1.00 0.00 1.00];
h = imagesc(pl.lon, pl.lat, double(pl.code)); set(h, 'AlphaData', 0.8*double(pl.code ~= C.outsideNC));
colormap(cmap); clim([-0.5 numel(names)-0.5]);
cb = colorbar;
try, set(cb, 'Ticks', 0:numel(names)-1, 'TickLabels', names); catch, set(cb, 'YTick', 0:numel(names)-1, 'YTickLabel', names); end
finish_map(P, 'Exclusions, applied first (first reason that applies): 2 km gate, then 100 m tiles');
saveas(f3, fullfile(P.outDir, 'map1_exclusions.png'));
% remove map files saved under the earlier numbering, so the folder shows one consistent set
oldNames = {'map1_wind_all_potential_land.png', 'map2_wind_contiguous_candidates.png', 'map1-2_wind_narrowing_with_passage.png', 'map3_exclusions.png'};
for k = 1:numel(oldNames); f_ = fullfile(P.outDir, oldNames{k}); if exist(f_, 'file'); delete(f_); end; end

% candidates, transmission, finalists
f4 = figure('Position', [40 40 1400 640], 'Color', 'w'); hold on;
base_map(BM, okBM, P, Lyr);
for k = 1:numel(txHV); plot(txHV(k).rings{1}(:,1), txHV(k).rings{1}(:,2), '-', 'Color', [0.15 0.15 0.15], 'LineWidth', 0.6); end
scatter([cand.lon], [cand.lat], 30 + 3*[cand.area_km2], [cand.score], 'filled', 'MarkerEdgeColor', 'k');
try, colormap(turbo); catch, colormap(jet); end
cb = colorbar; ylabel(cb, 'Weighted score (screening)');
for i = 1:nF; text(fin(i).lon + 0.04, fin(i).lat + 0.04, sprintf('F%d', i), 'FontWeight', 'bold', 'BackgroundColor', 'w'); end
plot(best.lon, best.lat, 'p', 'MarkerSize', 24, 'MarkerFaceColor', 'y', 'MarkerEdgeColor', 'k');
finish_map(P, sprintf('Candidates (size = contiguous area), >=%d kV lines, finalists F1-F%d, star = selected', P.minKV, nF));
saveas(f4, fullfile(P.outDir, 'map4_candidates.png'));

f5 = figure('Position', [40 40 1100 420], 'Color', 'w');
bar([[fin.s_cost]; [fin.s_wind]; [fin.s_area]; [fin.s_airsp]; [fin.score]].');
set(gca, 'XTickLabel', arrayfun(@(i) sprintf('F%d %s', i, fin(i).county), 1:nF, 'UniformOutput', false));
grid on; ylim([0 1.05]); legend({'cost', 'wind', 'area', 'military/radar', 'weighted total'}, 'Location', 'eastoutside');
title('Finalist scores (0 = worst, 1 = best among finalists)');
saveas(f5, fullfile(P.outDir, 'fig5_finalist_scores.png'));
f6 = figure('Color', 'w'); bar(yrs, 100*cfY); grid on; ylabel('Net capacity factor (%)');
title(sprintf('Selected site: V150-4.2 at %d m hub, by year', P.hub));
saveas(f6, fullfile(P.outDir, 'fig6_selected_site_by_year.png'));

%% ======================= SAVE =======================
write_csv(fullfile(P.outDir, 'candidates.csv'), rmfield(cand, {'cellsXY', 'turbXY'}));
write_csv(fullfile(P.outDir, 'finalists.csv'), rmfield(fin, {'cellsXY', 'turbXY', 'cfByYear'}));
fid = fopen(fullfile(P.outDir, 'exclusion_area_km2.csv'), 'w'); fprintf(fid, 'reason,area_km2\n');
for c = 0:numel(names)-1; fprintf(fid, '%s,%.1f\n', names{c+1}, cellAf(code == c)); end
fclose(fid);
site = rmfield(best, 'cellsXY'); params = P;   % site.turbXY = turbine positions
save(fullfile(P.outDir, 'final_site.mat'), 'site', 'params');
fprintf('\n%s\n\nDone. Results in %s\n', passage, P.outDir);
