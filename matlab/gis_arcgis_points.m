function T = gis_arcgis_points(layerUrl, bbox, where, latF, lonF, attrF, cacheFile)
%GIS_ARCGIS_POINTS  Point locations (from latitude/longitude attribute
%fields, no geometry) of every feature of an ArcGIS layer in a box.
%Much lighter than full footprints; used for building locations.
%   T.lon, T.lat : vectors;  T.attr : cell array of attrF values
if exist(cacheFile, 'file'); S = load(cacheFile); T = S.T; return; end
opts = weboptions('Timeout', 300, 'ContentType', 'text');
env  = sprintf('%.6f,%.6f,%.6f,%.6f', bbox);
J = jsondecode(retry_json(@() webwrite([layerUrl '/query'], 'f', 'json', 'returnIdsOnly', 'true', 'where', where, ...
    'geometry', env, 'geometryType', 'esriGeometryEnvelope', 'inSR', '4326', ...
    'spatialRel', 'esriSpatialRelIntersects', opts), layerUrl));
if isfield(J, 'error'); error('ArcGIS error from %s: %s', layerUrl, J.error.message); end
ids = []; if isfield(J, 'objectIds'); ids = J.objectIds(:); end
T.lon = zeros(numel(ids), 1); T.lat = T.lon; T.attr = cell(numel(ids), 1); n = 0;
chunk = 1000;
for k = 1:chunk:numel(ids)
    idk = ids(k:min(k+chunk-1, end));
    R = jsondecode(retry_json(@() webwrite([layerUrl '/query'], 'f', 'json', 'returnGeometry', 'false', ...
        'outFields', strjoin({latF, lonF, attrF}, ','), ...
        'objectIds', strjoin(arrayfun(@(x) sprintf('%d', x), idk, 'UniformOutput', false), ','), opts), layerUrl));
    fe = R.features; if isstruct(fe); fe = num2cell(fe); end
    for i = 1:numel(fe)
        at = fe{i}.attributes; n = n + 1;
        T.lat(n) = num(at.(latF)); T.lon(n) = num(at.(lonF)); T.attr{n} = at.(attrF);
    end
end
T.lon = T.lon(1:n); T.lat = T.lat(1:n); T.attr = T.attr(1:n);
ok = isfinite(T.lon) & isfinite(T.lat);
T.lon = T.lon(ok); T.lat = T.lat(ok); T.attr = T.attr(ok);
save(cacheFile, 'T');
end

function txt = retry_json(fn, url)
waits = [5 10 20 40 60 90 120]; msg = '';
for a = 1:numel(waits)
    try
        txt = strtrim(fn());
        if ~isempty(txt) && txt(1) == '{'; return; end
        msg = 'reply was not JSON';
    catch err
        msg = err.message;
    end
    fprintf('    retry %d for %s (%s); waiting %d s\n', a, url, msg, waits(a)); pause(waits(a));
end
error('Could not read %s after %d tries (%s)', url, numel(waits), msg);
end

function v = num(x)
if ischar(x); v = str2double(x); elseif isempty(x); v = NaN; else; v = double(x); end
end
