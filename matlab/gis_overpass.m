function F = gis_overpass(qTemplate, bbox, cacheFile, nTiles)
%GIS_OVERPASS  OpenStreetMap features through the Overpass API, robustly.
%   qTemplate : Overpass QL with the text {{BBOX}} where the bounding box goes,
%               e.g. '[out:json][timeout:300];way["power"="line"]{{BBOX}};out tags geom;'
%   bbox      : [lonMin latMin lonMax latMax]
%   cacheFile : .mat file for the merged result (each tile is also cached)
%   nTiles    : [nx ny] split of the box (default [4 2]) to keep each request small
%   F         : ways as features (.rings, .type 'Line'/'Polygon', .props = tags + osm_id)
%
%   Each tile is tried on several public Overpass servers, several times, with
%   growing pauses. A reply that is not JSON (an HTML error page from a busy
%   server) counts as a failure and is retried. Finished tiles are cached, so a
%   rerun only repeats what failed.

if exist(cacheFile, 'file'); S = load(cacheFile); F = S.F; return; end
if nargin < 4 || isempty(nTiles); nTiles = [4 2]; end
endpoints = {'https://overpass-api.de/api/interpreter', ...
             'https://overpass.private.coffee/api/interpreter', ...
             'https://maps.mail.ru/osm/tools/overpass/api/interpreter', ...
             'https://overpass.kumi.systems/api/interpreter'};
opts = weboptions('Timeout', 400, 'ContentType', 'text');
xs = linspace(bbox(1), bbox(3), nTiles(1)+1); ys = linspace(bbox(2), bbox(4), nTiles(2)+1);
[cdir, cname] = fileparts(cacheFile);
F = struct('rings', {}, 'type', {}, 'props', {});
seen = [];
for ix = 1:nTiles(1)
    for iy = 1:nTiles(2)
        tileFile = fullfile(cdir, sprintf('%s_tile%d%d.mat', cname, ix, iy));
        if exist(tileFile, 'file')
            S = load(tileFile); Ft = S.Ft;
        else
            bb = sprintf('(%.4f,%.4f,%.4f,%.4f)', ys(iy), xs(ix), ys(iy+1), xs(ix+1));
            q = strrep(qTemplate, '{{BBOX}}', bb);
            txt = '';
            for attempt = 1:3
                for e = 1:numel(endpoints)
                    try
                        t = webwrite(endpoints{e}, 'data', q, opts);
                        t = strtrim(t);
                        if ~isempty(t) && t(1) == '{'
                            txt = t; break
                        end
                        fprintf('    Overpass %s returned a non-JSON page (server busy)\n', endpoints{e});
                    catch err
                        fprintf('    Overpass %s failed: %s\n', endpoints{e}, err.message);
                    end
                end
                if ~isempty(txt); break; end
                fprintf('    all Overpass servers busy for tile %d,%d; waiting %d s (attempt %d of 3)\n', ix, iy, 30*attempt, attempt);
                pause(30*attempt);
            end
            if isempty(txt)
                error(['Overpass (OpenStreetMap) servers did not answer for tile %d,%d after several tries. ' ...
                       'They are public and sometimes overloaded: wait 10-15 minutes and type run_all again ' ...
                       '(finished tiles are kept).'], ix, iy);
            end
            Ft = parse_(jsondecode(txt));
            save(tileFile, 'Ft');
            fprintf('  OSM tile %d,%d: %d features\n', ix, iy, numel(Ft));
            pause(2);
        end
        for k = 1:numel(Ft)                                   % merge, dropping ways that cross tile edges twice
            id = Ft(k).props.osm_id;
            if any(seen == id); continue; end
            seen(end+1) = id; F(end+1) = Ft(k); %#ok<AGROW>
        end
    end
end
save(cacheFile, 'F');
end

function F = parse_(J)
F = struct('rings', {}, 'type', {}, 'props', {});
if ~isfield(J, 'elements') || isempty(J.elements); return; end
el = J.elements; if isstruct(el); el = num2cell(el); end
for i = 1:numel(el)
    w = el{i};
    if ~isfield(w, 'geometry') || isempty(w.geometry); continue; end
    g = w.geometry; if iscell(g); g = [g{:}]; end
    xy = [[g.lon].' [g.lat].'];
    tags = struct(); if isfield(w, 'tags') && isstruct(w.tags); tags = w.tags; end
    tags.osm_id = double(w.id);
    if size(xy,1) > 3 && all(xy(1,:) == xy(end,:)); t = 'Polygon'; else, t = 'Line'; end
    F(end+1) = struct('rings', {{xy}}, 'type', t, 'props', tags); %#ok<AGROW>
end
end
