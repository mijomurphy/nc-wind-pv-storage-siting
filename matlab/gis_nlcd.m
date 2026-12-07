function C = gis_nlcd(Gd, fineFactor, cacheDir, tag)
%GIS_NLCD  NLCD 2021 land-cover class for every cell of the analysis grid.
%   The map is requested at fineFactor x the grid resolution (default 5,
%   i.e. ~50 m for a 0.0025 deg grid) in tiles, decoded from the official
%   NLCD colour legend, and summarized per grid cell:
%     C.cls      : majority class of each cell
%     C.fracDev  : fraction of the cell that is developed (classes 22-24)
%     C.fracWet  : fraction that is wetland (90, 95)
%     C.fracWater: fraction that is open water (11)
%   Requested from the MRLC GeoServer WMS; if that fails, from the USDA FAS
%   ArcGIS map service of the same data.

if nargin < 4; tag = 'all'; end
cacheFile = fullfile(cacheDir, sprintf('nlcd_%s_%g_%d.mat', tag, Gd.res, fineFactor));
if exist(cacheFile, 'file'); S = load(cacheFile); C = S.C; fprintf('  cached: %s\n', cacheFile); return; end

% official NLCD legend colours
legend_ = [11 70 107 159; 12 209 222 248; 21 222 197 197; 22 217 146 130;
           23 235 0 0;    24 171 0 0;     31 179 172 159; 41 104 171 95;
           42 28 95 44;   43 181 197 143; 52 204 184 121; 71 223 223 194;
           81 220 217 57; 82 171 108 40;  90 184 217 235; 95 108 159 184];

nr = numel(Gd.lat); nc = numel(Gd.lon);
tileCells = 1000;                    % grid cells per tile side
C.cls = zeros(nr, nc, 'uint8'); C.fracDev = zeros(nr, nc, 'single');
C.fracWet = C.fracDev; C.fracWater = C.fracDev;
nT = ceil(nr/tileCells) * ceil(nc/tileCells); t = 0;
for r0 = 1:tileCells:nr
    for c0 = 1:tileCells:nc
        t = t + 1;
        rr = r0:min(r0+tileCells-1, nr); cc = c0:min(c0+tileCells-1, nc);
        bb = [Gd.lon(cc(1)) - Gd.res/2, Gd.lat(rr(end)) - Gd.res/2, ...
              Gd.lon(cc(end)) + Gd.res/2, Gd.lat(rr(1)) + Gd.res/2];
        W = numel(cc)*fineFactor; H = numel(rr)*fineFactor;
        tf = fullfile(cacheDir, sprintf('nlcd_%s_tile_%g_%d_%d_%d.png', tag, Gd.res, fineFactor, r0, c0));
        if ~exist(tf, 'file'); fetch_tile(bb, W, H, tf); end
        [I, map] = imread(tf);
        if ~isempty(map); I = uint8(255*ind2rgb(I, map)); end      % palette PNG
        if size(I, 3) == 1; I = repmat(I, [1 1 3]); end
        I = double(I(:, :, 1:3));
        % nearest legend colour (tolerance 40 in RGB distance), on unique colours only
        P = reshape(I, [], 3);
        key = P(:,1)*65536 + P(:,2)*256 + P(:,3);
        [uk, ~, ic] = unique(key);
        U3 = [floor(uk/65536), mod(floor(uk/256), 256), mod(uk, 256)];
        D = zeros(size(U3,1), size(legend_,1));
        for k = 1:size(legend_,1); D(:,k) = sum((U3 - legend_(k,2:4)).^2, 2); end
        [dmin, kmin] = min(D, [], 2);
        ucls = legend_(kmin, 1); ucls(dmin > 40^2) = 0;
        cls = ucls(ic);
        cls = reshape(cls, H, W);
        % aggregate fine pixels to grid cells
        blk = @(A) squeeze(mean(mean(reshape(A, fineFactor, H/fineFactor, fineFactor, W/fineFactor), 1), 3));
        C.fracDev(rr, cc)   = blk(double(cls >= 22 & cls <= 24));
        C.fracWet(rr, cc)   = blk(double(cls == 90 | cls == 95));
        C.fracWater(rr, cc) = blk(double(cls == 11 | cls == 0));
        % majority class per cell
        cl4 = reshape(cls, fineFactor, H/fineFactor, fineFactor, W/fineFactor);
        cl4 = reshape(permute(cl4, [1 3 2 4]), fineFactor^2, []);
        C.cls(rr, cc) = reshape(uint8(mode(cl4, 1)), numel(rr), numel(cc));
        fprintf('  NLCD tile %d/%d\n', t, nT);
    end
end
save(cacheFile, 'C');
end

function fetch_tile(bb, W, H, fname)
urls = { sprintf(['https://www.mrlc.gov/geoserver/mrlc_display/NLCD_2021_Land_Cover_L48/wms?' ...
          'service=WMS&version=1.1.1&request=GetMap&layers=NLCD_2021_Land_Cover_L48&styles=' ...
          '&srs=EPSG:4326&bbox=%.6f,%.6f,%.6f,%.6f&width=%d&height=%d&format=image/png'], bb, W, H), ...
         sprintf(['https://geo.fas.usda.gov/arcgis2/rest/services/G_Land_Cover/NLCD/MapServer/export?' ...
          'bbox=%.6f,%.6f,%.6f,%.6f&bboxSR=4326&imageSR=4326&size=%d,%d&format=png24' ...
          '&layers=show:2&transparent=false&f=image'], bb, W, H) };
waits = [10 20 40 60 90 120];
for a = 1:numel(waits)
    for u = 1:numel(urls)
        try
            websave(fname, urls{u}, weboptions('Timeout', 300));
            [I, map] = imread(fname);              % fails if the server sent an error page
            if size(I,1) == H && size(I,2) == W; return; end
        catch err
            fprintf('    NLCD source %d, round %d failed: %s\n', u, a, err.message);
        end
    end
    fprintf('    NLCD servers busy; retrying in %d s\n', waits(a)); pause(waits(a));
end
if exist(fname, 'file'); delete(fname); end
error('Could not download NLCD tile [%g %g %g %g]', bb);
end
