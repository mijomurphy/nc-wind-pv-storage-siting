function F = gis_arcgis_query(layerUrl, bbox, where, cacheFile, simplifyDeg, fields, maxTries)
%GIS_ARCGIS_QUERY  Download every feature of an ArcGIS REST layer that
%intersects a lon/lat box (GeoJSON, WGS84), paging by object ID.
%   layerUrl    : .../FeatureServer/0  or  .../MapServer/0
%   bbox        : [lonMin latMin lonMax latMax]
%   where       : SQL filter, e.g. '1=1'
%   cacheFile   : .mat file; if it exists nothing is downloaded
%   simplifyDeg : generalization tolerance in degrees (0 = none)
%   fields      : (optional) comma-separated attribute list, default '*'
%   F           : struct array with .rings (cell of Nx2 [lon lat]),
%                 .type ('Polygon','Point','Line') and .props
%
%   Object-ID paging works on FeatureServer and MapServer layers whatever
%   their record limit. Feature requests are sent as POST so long ID lists
%   are not cut off.

if exist(cacheFile, 'file')
    S = load(cacheFile); F = S.F; fprintf('  cached: %s (%d features)\n', short(cacheFile), numel(F)); return
end
if nargin < 5 || isempty(simplifyDeg); simplifyDeg = 0; end
if nargin < 6 || isempty(fields); fields = '*'; end
if nargin < 7 || isempty(maxTries); maxTries = 7; end
opts = weboptions('Timeout', 300, 'ContentType', 'text', ...
    'UserAgent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) MATLAB AEEE5250-student-wind-siting');
env  = sprintf('%.6f,%.6f,%.6f,%.6f', bbox);

qa = {'f', 'json', 'returnIdsOnly', 'true', 'where', where, 'geometry', env, ...
      'geometryType', 'esriGeometryEnvelope', 'inSR', '4326', 'spatialRel', 'esriSpatialRelIntersects'};
J = jsondecode(retry(@() post_or_get([layerUrl '/query'], qa, opts), layerUrl, maxTries));
if isfield(J, 'error'); error('ArcGIS error from %s: %s', layerUrl, J.error.message); end
ids = [];
if isfield(J, 'objectIds'); ids = J.objectIds(:); end
fprintf('  %s: %d features\n', layerUrl, numel(ids));

F = struct('rings', {}, 'type', {}, 'props', {});
chunk = 500;
for k = 1:chunk:numel(ids)
    idk = ids(k:min(k+chunk-1, end));
    args = {'f', 'geojson', 'outFields', fields, 'outSR', '4326', 'returnGeometry', 'true', ...
            'objectIds', strjoin(arrayfun(@(x) sprintf('%d', x), idk, 'UniformOutput', false), ',')};
    if simplifyDeg > 0; args = [args, {'maxAllowableOffset', sprintf('%g', simplifyDeg)}]; end %#ok<AGROW>
    G = jsondecode(retry(@() post_or_get([layerUrl '/query'], args, opts), layerUrl, maxTries));
    F = [F, gis_geojson_parse(G)]; %#ok<AGROW>
    if numel(ids) > chunk; fprintf('    %d/%d\n', min(k+chunk-1, numel(ids)), numel(ids)); end
end
save(cacheFile, 'F');
end

function txt = retry(fn, url, maxTries)
% retries with growing waits; an empty reply or an HTML error page counts as a failure
waits = [5 10 20 40 60 90 120]; waits = waits(1:min(maxTries, end));
msg = '';
for a = 1:numel(waits)
    try
        txt = strtrim(fn());
        if ~isempty(txt) && txt(1) == '{'; return; end
        msg = sprintf('reply was not JSON: "%s"', txt(1:min(end, 60)));
    catch err
        msg = err.message;
    end
    fprintf('    retry %d for %s (%s); waiting %d s\n', a, url, msg, waits(a)); pause(waits(a));
end
error('Could not read %s after %d tries (%s)', url, numel(waits), msg);
end

function txt = post_or_get(url, args, opts)
% POST first (long ID lists fit); if the server answers with nothing, try GET.
txt = '';
try
    txt = strtrim(webwrite(url, args{:}, opts));
catch
end
if isempty(txt)
    txt = webread(url, args{:}, opts);
end
end

function s = short(f)
[~, n, e] = fileparts(f); s = [n e];
end
