function core = sel_tile(id, bbCore, core, P, Lyr, Gg, gateCode)
%SEL_TILE  Fine-resolution (~100 m) exclusions inside one tile.
%   bbCore : tile box [lonMin latMin lonMax latMax] aligned to the fine grid
%   core   : uint8 exclusion codes for the tile (from the 2 km gate)
%   The tile is processed with a margin (P.tilePad) so that setbacks from
%   features just outside the tile are applied correctly, then cropped.
%   Layers run from cheapest to most data-heavy; once no viable cell is
%   left in the tile, the remaining downloads are skipped.
%   Exclusion codes: see P.codeNames in site_selection.m

r = P.fineRes; pad = round(P.tilePad/r)*r;
G.res = r;
G.lon = (bbCore(1)-pad+r/2 : r : bbCore(3)+pad);
G.lat = (bbCore(4)+pad-r/2 : -r : bbCore(2)-pad).';
nr = numel(G.lat); nc = numel(G.lon); np = round(pad/r);
ci = np + (1:size(core, 2)); ri = np + (1:size(core, 1));
[LON, LAT] = meshgrid(G.lon, G.lat);
bb = [G.lon(1) G.lat(end) G.lon(end) G.lat(1)];
tag = sprintf('t%03d', id);
C = P.code;

code = uint8(interp2(Gg.lon, Gg.lat, double(gateCode), LON, LAT, 'nearest', C.outsideNC));
code(ri, ci) = core;
setc = @(code, M, c) code + uint8(c) .* uint8(M & code == 0);
alive = @(code) any(any(code(ri, ci) == 0));
B = P.setback;

% --- exact versions of the coarse legal layers ---
code = setc(code, ~gis_rasterize(Lyr.state, G), C.outsideNC);
d = dist_to_points(LON, LAT, Lyr.airports, bb, 0.1);
code = setc(code, d*1000 < B.airport_m, C.airport);
code = setc(code, gis_rasterize(pick(Lyr.suaHard, bb), G), C.airspace);
d = dist_to_points(LON, LAT, Lyr.nexrad, bb, 0.1);
code = setc(code, d*1000 < B.nexrad_m, C.nexrad);
if ~alive(code); core = code(ri, ci); return; end

% --- statewide vector layers (already downloaded once) ---
code = setc(code, gis_buffer(gis_rasterize(pick(Lyr.padus, bb), G), B.boundary_m, G), C.protected);
code = setc(code, gis_buffer(gis_rasterize(pick(Lyr.nhpManaged, bb), G), B.boundary_m, G), C.managed);
code = setc(code, gis_buffer(gis_rasterize(pick(Lyr.nhpNatural, bb), G), B.boundary_m, G), C.natural);
code = setc(code, gis_buffer(gis_rasterize(pick(Lyr.critHab, bb), G), B.boundary_m, G), C.habitat);
cult = gis_rasterize(pick(Lyr.nrhpPoly, bb), G) | gis_rasterize_lines(pick(Lyr.nrhpPts, bb), G) | ...
       gis_rasterize(pick(Lyr.cemetery, bb), G) | gis_rasterize_lines(pick(Lyr.cemetery, bb), G);
code = setc(code, gis_buffer(cult, B.boundary_m, G), C.cultural);
if ~alive(code); core = code(ri, ci); return; end

% --- FEMA floodway and coastal high-hazard (V/VE) zones (per tile) ---
% Optional layer: two quick tries; if FEMA does not answer, it is skipped for the
% rest of the run (flag file) and recorded once in results\data_gaps.txt.
floodFlag = fullfile(P.gisDir, 'FEMA_flood_unavailable.flag');
if ~exist(floodFlag, 'file')
    try
        F = gis_arcgis_query(P.url.flood, bb, P.floodWhere, fullfile(P.gisDir, [tag '_flood.mat']), 0.0002, 'FLD_ZONE,ZONE_SUBTY', 2);
        code = setc(code, gis_rasterize(F, G), C.flood);
    catch err
        fid = fopen(floodFlag, 'w'); fprintf(fid, '%s\n', err.message); fclose(fid);
        note_gap(sprintf(['FEMA flood zones not applied from tile %d onward: the FEMA NFHL service did not answer (%s). ' ...
            'Delete data\\gis\\FEMA_flood_unavailable.flag and rerun to try again.'], id, err.message));
    end
end

% --- land cover: water, wetlands, developed ---
NL = gis_nlcd(G, P.nlcdFactor, P.gisDir, tag);
code = setc(code, gis_buffer(NL.fracWater >= 0.5, B.water_m, G), C.water);
code = setc(code, gis_buffer(NL.fracWet >= 0.5, B.wetland_m, G), C.wetland);
if ~alive(code); core = code(ri, ci); return; end

% --- slope from 3DEP elevation at the fine resolution ---
try
    Z = gis_elevation(bb + [-r/2 -r/2 r/2 r/2], r, P.gisDir, tag);
    if isequal(size(Z), [nr nc])
        dx = r*111320*cosd(LAT); dy = r*110574;
        [gx, gy] = gradient(Z);
        slope = 100*hypot(gx./dx, gy./dy);
        code = setc(code, slope > P.maxSlopePct, C.slope);
    end
catch err
    note_gap(sprintf('Tile %d [%.2f %.2f %.2f %.2f]: slope limit not applied (%s)', id, bbCore, err.message));
end
code = setc(code, NL.fracDev >= P.devThresh, C.developed);
code = prune_small(code, C, P, G, ri, ci);
if ~alive(code); core = code(ri, ci); return; end

% --- linear infrastructure ---
code = setc(code, gis_buffer(gis_rasterize_lines(pick(Lyr.tx, bb), G), B.transmission_m, G), C.transmission);
code = setc(code, gis_buffer(gis_rasterize_lines(pick(Lyr.rail, bb), G), B.row_m, G), C.rail);
roads = gis_rasterize_lines(pick(Lyr.roadsMajor, bb), G);
if alive(setc(code, gis_buffer(roads, B.row_m, G), C.road))
    F = gis_arcgis_query(P.url.roadsLocal, bb, '1=1', fullfile(P.gisDir, [tag '_localroads.mat']), 0.0002, 'MTFCC');
    roads = roads | gis_rasterize_lines(F, G);
end
code = setc(code, gis_buffer(roads, B.row_m, G), C.road);
code = prune_small(code, C, P, G, ri, ci);
if ~alive(code); core = code(ri, ci); return; end

% --- buildings (FEMA/ORNL USA Structures), applied last ---
S = gis_arcgis_points(P.url.structures, bb, '1=1', 'LATITUDE', 'LONGITUDE', 'OCC_CLS', ...
                      fullfile(P.gisDir, [tag '_structures.mat']));
isRes = ~cellfun(@isempty, regexpi(cellfun(@char_, S.attr, 'UniformOutput', false), 'resid', 'once'));
mRes = gis_points_mask(S.lon(isRes), S.lat(isRes), G);
mOth = gis_points_mask(S.lon(~isRes), S.lat(~isRes), G);
code = setc(code, mRes | mOth, C.building);
code = setc(code, gis_buffer(mRes, B.residence_m, G) | gis_buffer(mOth, B.otherBuilding_m, G), C.building);

core = code(ri, ci);
end

% ---------------------------------------------------------------------
function code = prune_small(code, C, P, G, ri, ci)
% Land whose whole project area (buildable land with gaps up to 2 x P.bridge_m
% bridged, as in sel_patches) is smaller than the smallest possible wind farm can
% never become a candidate, so it is marked 'patch too small' now and the heavier
% downloads are skipped for it. Areas touching the tile edge are kept, because
% they may continue into the next tile.
v = code == 0;
if ~any(v(:)); return; end
cl = gis_buffer(v, P.bridge_m, G); cl = ~gis_buffer(~cl, P.bridge_m, G) | v;
[Lb, n] = gis_label(cl);
cellA = (G.res*111.32*cosd(mean(G.lat))) * (G.res*110.57);
cnt = accumarray(Lb(Lb > 0), 1, [n 1]);
edgeLab = unique([Lb(1,:) Lb(end,:) Lb(:,1).' Lb(:,end).']); edgeLab = edgeLab(edgeLab > 0);
small = find(cnt*cellA < P.minFarmKm2); small = setdiff(small, edgeLab);
if ~isempty(small)
    code(ismember(Lb, small) & v) = C.tooSmall;
end
end

function Fo = pick(F, bb)
% features whose extent intersects the box (extents precomputed by add_bb)
if isempty(F); Fo = F; return; end
E = cat(1, F.bb);
k = E(:,3) >= bb(1) & E(:,1) <= bb(3) & E(:,4) >= bb(2) & E(:,2) <= bb(4);
Fo = F(k);
end

function d = dist_to_points(LON, LAT, xy, bb, margin)
% km from every cell to the nearest point in xy (only points near the box)
d = inf(size(LON));
if isempty(xy); return; end
k = xy(:,1) > bb(1)-margin-0.1 & xy(:,1) < bb(3)+margin+0.1 & xy(:,2) > bb(2)-margin-0.1 & xy(:,2) < bb(4)+margin+0.1;
for a = find(k).'
    d = min(d, hypot((LON - xy(a,1))*111.32.*cosd(LAT), (LAT - xy(a,2))*110.57));
end
end

function s = char_(x)
if ischar(x); s = x; elseif isempty(x); s = ''; else; s = num2str(x); end
end
