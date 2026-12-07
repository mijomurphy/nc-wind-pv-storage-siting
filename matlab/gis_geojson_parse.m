function F = gis_geojson_parse(G)
%GIS_GEOJSON_PARSE  Turn a decoded GeoJSON FeatureCollection into a struct
%array with .rings (cell of Nx2 [lon lat] arrays), .type and .props.
%Handles Point, LineString, MultiLineString, Polygon and MultiPolygon, and
%the different shapes jsondecode gives to ragged coordinate arrays.

F = struct('rings', {}, 'type', {}, 'props', {});
if ~isfield(G, 'features') || isempty(G.features); return; end
feats = G.features;
if isstruct(feats); feats = num2cell(feats); end
for i = 1:numel(feats)
    f = feats{i};
    if ~isfield(f, 'geometry') || isempty(f.geometry); continue; end
    g = f.geometry;
    switch g.type
        case 'Point';                              t = 'Point';
        case {'LineString', 'MultiLineString'};    t = 'Line';
        case {'Polygon', 'MultiPolygon'};          t = 'Polygon';
        otherwise;                                 continue
    end
    r = to_rings(g.coordinates);
    if isempty(r); continue; end
    p = struct();
    if isfield(f, 'properties') && isstruct(f.properties); p = f.properties; end
    F(end+1) = struct('rings', {r}, 'type', t, 'props', p); %#ok<AGROW>
end
end

function R = to_rings(c)
% Recursively collect every Nx2 coordinate list.
R = {};
if iscell(c)
    for k = 1:numel(c); R = [R, to_rings(c{k})]; end %#ok<AGROW>
    return
end
if ~isnumeric(c) || isempty(c); return; end
sz = size(c);
if numel(sz) == 2 && sz(2) == 2
    if sz(1) == 1 && numel(c) == 2      % a single point [x y]
        R = {c};
    else
        R = {c};
    end
elseif numel(sz) == 2 && sz(1) == 2 && sz(2) ~= 2
    R = {c.'};
elseif sz(end) == 2
    lead = sz(1:end-2);
    c2 = reshape(c, [prod(lead), sz(end-1), 2]);
    for k = 1:size(c2, 1)
        R{end+1} = reshape(c2(k, :, :), sz(end-1), 2); %#ok<AGROW>
    end
end
end
