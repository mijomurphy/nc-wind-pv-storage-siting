function robust_websave(fname, url, timeout, tries)
%ROBUST_WEBSAVE  websave with retries and a check that the server sent a file,
%not an error page. Waits 10, 20, 40, 60, 90... seconds between attempts.
%Errors only after every attempt has failed.
if nargin < 3 || isempty(timeout); timeout = 300; end
if nargin < 4 || isempty(tries); tries = 6; end
waits = [10 20 40 60 90 120 180];
lastMsg = '';
for a = 1:tries
    try
        websave(fname, url, weboptions('Timeout', timeout));
        fid = fopen(fname, 'r'); head = fread(fid, 64, '*char')'; fclose(fid);
        h = strtrim(head);
        if ~isempty(h) && h(1) ~= '<' && h(1) ~= '{'
            return                                    % looks like a real image/data file
        end
        lastMsg = sprintf('server sent an error page: %s', h(1:min(end, 60)));
    catch err
        lastMsg = err.message;
    end
    if exist(fname, 'file'); delete(fname); end
    w = waits(min(a, numel(waits)));
    fprintf('    download attempt %d/%d failed (%s); retrying in %d s\n', a, tries, lastMsg, w);
    pause(w);
end
error('Download failed after %d attempts: %s\n  URL: %s', tries, lastMsg, url);
end
