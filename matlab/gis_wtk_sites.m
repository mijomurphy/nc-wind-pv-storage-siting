function W = gis_wtk_sites(bbox, cacheDir)
%GIS_WTK_SITES  WIND Toolkit site index (Draxl & Mathias-Hodge 2016,
%doi:10.7799/1329290): per-site mean 100 m wind speed and capacity factor
%(2007-2013) for the ~126,000 US sites NREL selected as candidate 2 km wind
%plant cells (not a full grid: in NC about 395 onshore sites, ~20-40 km apart
%away from the windiest areas). Offshore sites are dropped so they do not
%inflate coastal land. Returns the onshore sites in bbox.
%   W.lon, W.lat, W.ws (m/s), W.cf (fraction)
cacheFile = fullfile(cacheDir, 'wtk_sites_bbox.mat');
if exist(cacheFile, 'file'); S = load(cacheFile); W = S.W; fprintf('  cached: %s (%d sites)\n', cacheFile, numel(W.lon)); return; end
f = fullfile(cacheDir, 'wtk_site_metadata.csv');
if ~exist(f, 'file')
    % NLR's file server has outages; keep trying for up to 3 hours so an unattended run survives one.
    % If it is down longer: download the file in a browser when it is back and put it in the data folder.
    urls = {'https://data.nlr.gov/system/files/54/wtk_site_metadata.csv', ...
            'https://nrel-datacat-public-prod.s3.us-west-2.amazonaws.com/files/54/wtk_site_metadata.csv', ...
            'https://www.nrel.gov/grid/assets/wtk_site_metadata.csv'};   % the S3 bucket is where the data catalog stores its files
    t0 = tic; ok = false; round_ = 0;
    while ~ok && toc(t0) < 3*3600
        round_ = round_ + 1;
        for u = 1:numel(urls)
            try
                robust_websave(f, urls{u}, 600, 2); ok = true; break
            catch err
                fprintf('    site index not available from %s (%s)\n', urls{u}, err.message);
            end
        end
        if ~ok
            fprintf('    NLR file server still down after %.0f min; trying again in 10 min (%s)\n', toc(t0)/60, char(datetime('now', 'Format', 'HH:mm')));
            pause(600);
        end
    end
    if ~ok
        error(['The WIND Toolkit site index could not be downloaded for 3 hours. When ', ...
               'https://data.nlr.gov/system/files/54/wtk_site_metadata.csv opens in a browser, save it as %s and run again.'], f);
    end
end
txt = fileread(f);
lines = regexp(txt, '\r\n|\r|\n', 'split');   % this file uses old-Mac CR-only line endings
hdr = lower(strtrim(strsplit(lines{1}, ',')));
col = @(pat) find(~cellfun(@isempty, regexp(hdr, pat, 'once')), 1);
iLon = col('^lon'); iLat = col('^lat'); iWS = col('wind_?speed'); iCF = col('capacity_?factor');
if any(cellfun(@isempty, {iLon, iLat, iWS, iCF}))
    error('wtk_site_metadata.csv header not recognized: %s', lines{1});
end
body = lines(2:end); body = body(~cellfun(@isempty, strtrim(body)));
nc = numel(hdr);
fmt = repmat({'%s'}, 1, nc);
Cc = textscan(strjoin(body, newline), strjoin(fmt, ''), 'Delimiter', ',');
lon = str2double(Cc{iLon}); lat = str2double(Cc{iLat});
ws = str2double(Cc{iWS}); cf = str2double(Cc{iCF});
iPC = col('power_?curve');
onshore = true(size(lon));
if ~isempty(iPC); onshore = ~strcmpi(strtrim(Cc{iPC}), 'offshore'); end
if nanmax_(cf) > 1.5; cf = cf/100; end
k = lon >= bbox(1) & lon <= bbox(3) & lat >= bbox(2) & lat <= bbox(4) & isfinite(ws) & isfinite(cf) & onshore;
W.lon = lon(k); W.lat = lat(k); W.ws = ws(k); W.cf = cf(k);
fprintf('  %d onshore WIND Toolkit sites in the box (%d offshore dropped)\n', numel(W.lon), sum(~onshore & lon >= bbox(1) & lon <= bbox(3) & lat >= bbox(2) & lat <= bbox(4)));
save(cacheFile, 'W');
end

function m = nanmax_(x)
m = max(x(isfinite(x)));
end
