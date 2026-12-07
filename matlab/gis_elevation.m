function [Z, zLon, zLat] = gis_elevation(bbox, res, cacheDir, tag)
%GIS_ELEVATION  Ground elevation (m) on a lon/lat grid from the USGS 3DEP
%ImageServer (exportImage, 32-bit float GeoTIFF). Row 1 = north.
if nargin < 4; tag = 'all'; end
cacheFile = fullfile(cacheDir, sprintf('elev_%s_%g.mat', tag, res));
zLon = bbox(1)+res/2 : res : bbox(3);
zLat = (bbox(4)-res/2 : -res : bbox(2)).';
if exist(cacheFile, 'file'); S = load(cacheFile); Z = S.Z; return; end
W = numel(zLon); H = numel(zLat);
url = sprintf(['https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer/exportImage?' ...
    'bbox=%.6f,%.6f,%.6f,%.6f&bboxSR=4326&imageSR=4326&size=%d,%d&format=tiff&pixelType=F32' ...
    '&interpolation=RSP_BilinearInterpolation&noData=-9999&f=image'], ...
    zLon(1)-res/2, zLat(end)-res/2, zLon(end)+res/2, zLat(1)+res/2, W, H);
tf = fullfile(cacheDir, sprintf('elev_%s_%g.tif', tag, res));
robust_websave(tf, url, 300, 6);
try
    t = Tiff(tf, 'r'); Z = double(read(t)); close(t);
catch
    Z = double(imread(tf));
end
Z(Z < -1000) = NaN;
if ~isequal(size(Z), [H W]); error('Elevation image is %dx%d, expected %dx%d', size(Z,1), size(Z,2), H, W); end
save(cacheFile, 'Z');
end
