function fname = nlr_download(kind, lat, lon, yr, cacheDir, apiKey, email)
%NLR_DOWNLOAD  Download one point / one year of hourly data from the NLR
%developer API (formerly NREL) and cache it as a CSV file.
%
%   kind = 'wtk'   -> WIND Toolkit v2 (2007-2014), wind speed at 80-200 m,
%                     temperature and pressure at 100 m
%   kind = 'nsrdb' -> NSRDB GOES aggregated v4.0.0 (1998-2025), 60-min
%                     GHI, DNI, DHI, air temperature, wind speed, albedo
%
%   If the file already exists in cacheDir it is NOT downloaded again, so
%   re-running the scripts costs no API calls.
%
%   Timestamps are requested in UTC so wind and solar line up hour by hour.

if ~exist(cacheDir, 'dir'); mkdir(cacheDir); end
fname = fullfile(cacheDir, sprintf('%s_%0.4f_%0.4f_%d.csv', kind, lat, lon, yr));
if exist(fname, 'file')
    fprintf('  cached: %s\n', fname);
    return
end
if isempty(apiKey)
    error(['No API key. In MATLAB run  setenv(''NLR_API_KEY'',''your-key'')  ' ...
           'before running the script (do not save the key in the file).']);
end

base = 'https://developer.nlr.gov/api';
wkt  = sprintf('POINT(%0.4f%%20%0.4f)', lon, lat);   % lon first, space -> %20
switch lower(kind)
    case 'wtk'
        url = [base '/wind-toolkit/v2/wind/wtk-download.csv'];
        attrs = ['windspeed_80m,windspeed_100m,windspeed_120m,windspeed_140m,' ...
                 'windspeed_160m,windspeed_200m,winddirection_100m,' ...
                 'temperature_100m,pressure_100m'];
        q = sprintf(['?api_key=%s&wkt=%s&names=%d&attributes=%s&interval=60' ...
                     '&utc=true&leap_day=false&email=%s'], ...
                     apiKey, wkt, yr, attrs, email);
    case 'nsrdb'
        url = [base '/nsrdb/v2/solar/nsrdb-GOES-aggregated-v4-0-0-download.csv'];
        attrs = 'ghi,dni,dhi,air_temperature,wind_speed,surface_albedo,solar_zenith_angle';
        q = sprintf(['?api_key=%s&wkt=%s&names=%d&attributes=%s&interval=60' ...
                     '&utc=true&leap_day=false&email=%s'], ...
                     apiKey, wkt, yr, attrs, email);
    otherwise
        error('kind must be wtk or nsrdb');
end

opts = weboptions('Timeout', 240, 'ContentType', 'text');
txt = '';
for attempt = 1:4
    try
        txt = webread([url q], opts);
        break
    catch err
        fprintf('  attempt %d failed (%s); retrying in %d s\n', attempt, err.message, 5*attempt);
        pause(5*attempt);
    end
end
if isempty(txt) || isempty(strfind(txt, 'Year'))
    error('Download failed for %s at (%g, %g) %d. Server said:\n%s', kind, lat, lon, yr, ...
          txt(1:min(end,500)));
end
fid = fopen(fname, 'w'); fwrite(fid, txt); fclose(fid);
fprintf('  downloaded: %s\n', fname);
pause(1.2);   % API limit: at most 1 CSV request per second
end
