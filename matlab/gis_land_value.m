function LV = gis_land_value(counties, cacheDir, nassKey)
%GIS_LAND_VALUE  Farmland value ($/acre) for every NC county.
%Source: USDA NASS 2022 Census of Agriculture, county level,
%"AG LAND, INCL BUILDINGS - ASSET VALUE, MEASURED IN $ / ACRE"
%(Table 8 of the NC county report), through the Quick Stats API.
%   counties : cell array of county names (as in TIGERweb, e.g. 'Wake County')
%   LV       : vector of $/acre, same order. Counties without published
%              data get the state median.
%A free Quick Stats key: https://quickstats.nass.usda.gov/api
%Alternative without a key: put land_value_nc.csv (two columns:
%County,USD_per_acre) in the data folder.

cacheFile = fullfile(cacheDir, 'land_value_nc.mat');
if exist(cacheFile, 'file')
    S = load(cacheFile); names = S.names; vals = S.vals;
else
    local = fullfile(cacheDir, 'land_value_nc.csv');
    if exist(local, 'file')
        txt = regexp(fileread(local), '\r?\n', 'split'); txt = txt(2:end);
        txt = txt(~cellfun(@isempty, strtrim(txt)));
        p = cellfun(@(s) strsplit(s, ','), txt, 'UniformOutput', false);
        names = cellfun(@(c) strtrim(c{1}), p, 'UniformOutput', false);
        vals  = cellfun(@(c) str2double(c{2}), p);
    elseif ~isempty(nassKey)
        sd = 'AG LAND, INCL BUILDINGS - ASSET VALUE, MEASURED IN $ / ACRE';
        sd = strrep(strrep(strrep(strrep(sd, ' ', '%20'), ',', '%2C'), '$', '%24'), '/', '%2F');
        url = ['https://quickstats.nass.usda.gov/api/api_GET/?key=' nassKey ...
               '&source_desc=CENSUS&year=2022&state_alpha=NC&agg_level_desc=COUNTY' ...
               '&domain_desc=TOTAL&short_desc=' sd '&format=JSON'];
        J = jsondecode(webread(url, weboptions('Timeout', 120, 'ContentType', 'text')));
        d = J.data; if isstruct(d); d = num2cell(d); end
        names = cellfun(@(x) x.county_name, d, 'UniformOutput', false);
        vals  = cellfun(@(x) str2double(strrep(x.Value, ',', '')), d);
    else
        warning(['No land values: set NASS_API_KEY or provide data/land_value_nc.csv. ' ...
                 'Land cost is set equal for all counties, so it drops out of the score.']);
        names = {}; vals = [];
    end
    save(cacheFile, 'names', 'vals');
end
norm = @(s) upper(regexprep(strtrim(s), '\s+COUNTY$', '', 'ignorecase'));
key = cellfun(norm, names, 'UniformOutput', false);
LV = nan(numel(counties), 1);
for i = 1:numel(counties)
    j = find(strcmp(key, norm(counties{i})), 1);
    if ~isempty(j); LV(i) = vals(j); end
end
fill = median(vals(isfinite(vals)));
if isempty(fill) || ~isfinite(fill); fill = 5482; end   % NC average 2022 Census of Agriculture
LV(~isfinite(LV)) = fill;
end
