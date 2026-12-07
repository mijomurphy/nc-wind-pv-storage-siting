function [I, ok] = gis_basemap(bbox, W, H, style, cacheDir)
%GIS_BASEMAP  Background image of the state for the maps (Esri basemap,
%lon/lat projection). style = 'imagery', 'topo', 'gray' or 'none'.
%Attribution for the report: "Basemap: Esri, Maxar, Earthstar Geographics
%and the GIS User Community" (imagery) or "Esri, HERE, Garmin, USGS" (topo/gray).
ok = false; I = [];
if strcmpi(style, 'none'); return; end
svc = struct('imagery', 'World_Imagery', 'topo', 'World_Topo_Map', 'gray', 'Canvas/World_Light_Gray_Base');
f = fullfile(cacheDir, sprintf('basemap_%s_%dx%d.png', strrep(style, '/', '_'), W, H));
if ~exist(f, 'file')
    url = sprintf(['https://services.arcgisonline.com/arcgis/rest/services/%s/MapServer/export?' ...
        'bbox=%.6f,%.6f,%.6f,%.6f&bboxSR=4326&imageSR=4326&size=%d,%d&format=png24&f=image'], ...
        svc.(lower(style)), bbox, W, H);
    try
        robust_websave(f, url, 120, 3);
    catch err
        fprintf('  basemap not available (%s); maps use a plain background\n', err.message); return
    end
end
try
    [I, map] = imread(f); if ~isempty(map); I = uint8(255*ind2rgb(I, map)); end; ok = true;
catch
    fprintf('  basemap file unreadable; maps use a plain background\n');
end
end
