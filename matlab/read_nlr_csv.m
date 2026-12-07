function D = read_nlr_csv(fname)
%READ_NLR_CSV  Parse a WIND Toolkit or NSRDB CSV from the NLR API.
%   D.dn     : datenum of each row (UTC)
%   D.names  : cell array of data column headers (after Year..Minute)
%   D.X      : numeric matrix, one column per header (N/A -> NaN)
%   D.meta   : the metadata lines above the data header (text)
%
%   Works whatever the number of metadata rows: it looks for the line
%   that starts with "Year".

txt = fileread(fname);
lines = regexp(txt, '\r?\n', 'split');
hdr = 0;
for i = 1:min(10, numel(lines))
    if strncmpi(strtrim(lines{i}), 'Year', 4); hdr = i; break; end
end
if hdr == 0; error('No "Year" header line in %s', fname); end
D.meta  = lines(1:hdr-1);
cols    = strtrim(strsplit(lines{hdr}, ','));
D.names = cols(6:end);

body = lines(hdr+1:end);
body = body(~cellfun(@isempty, strtrim(body)));
body = strrep(body, 'N/A', 'NaN');
nc = numel(cols);
M = sscanf(strjoin(strrep(body, ',', ' '), ' '), '%f');
M = reshape(M, nc, []).';
D.dn = datenum(M(:,1), M(:,2), M(:,3), M(:,4), M(:,5), 0); %#ok<DATNM> % serial dates used throughout
D.X  = M(:, 6:end);

% WIND Toolkit files sometimes carry N/A for a whole height (e.g. 120 m in some
% 2014 files). Fill missing speeds hour by hour with a power law (log-log
% interpolation) between the heights that are present, so hub-height speeds stay valid.
tok = regexp(D.names, 'wind speed at (\d+)m', 'tokens', 'once');
iw = find(~cellfun(@isempty, tok));
if numel(iw) >= 2
    H = cellfun(@(t) str2double(t{1}), tok(iw));
    V = D.X(:, iw); V(V <= 0) = 0.01;
    bad = ~isfinite(V);
    if any(bad(:))
        [pat, ~, g] = unique(bad, 'rows');
        for k = 1:size(pat, 1)
            ok = ~pat(k, :);
            if sum(ok) < 2 || all(ok); continue; end
            r = g == k;
            V(r, ~ok) = exp(interp1(log(H(ok)), log(V(r, ok)).', log(H(~ok)), 'linear', 'extrap').');
        end
        nFill = sum(bad(:) & isfinite(V(:)));
        fprintf('    note: %s had %d missing wind-speed values; filled by power-law interpolation between heights\n', fname, nFill);
        D.X(:, iw) = V;
    end
end
end
