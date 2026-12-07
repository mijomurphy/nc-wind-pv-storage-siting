function M = gis_rasterize(F, Gd, valueOut)
%GIS_RASTERIZE  Burn polygon features into a grid (scanline fill).
%   F   : features from gis_arcgis_query (only 'Polygon' features are used)
%   Gd  : grid struct (lon, lat vectors of cell centres, lat descending; res)
%   valueOut (optional): if given, returns a double grid where cells of
%         feature i get valueOut(i) (later features overwrite earlier ones);
%         otherwise returns a logical mask.
%
%   For every grid row the crossings of all ring edges with the row's
%   latitude are sorted and the cells between pairs are filled (even-odd
%   rule), so holes and multipart polygons come out right. Fast enough for
%   millions of cells and polygons with thousands of vertices.
%   A feature too small to cover any cell centre still marks the cell under
%   its first vertex.

labelMode = nargin >= 3;
if labelMode; M = zeros(numel(Gd.lat), numel(Gd.lon)); else; M = false(numel(Gd.lat), numel(Gd.lon)); end
lon0 = Gd.lon(1); res = Gd.res; nc = numel(Gd.lon);
for i = 1:numel(F)
    if ~strcmp(F(i).type, 'Polygon'); continue; end
    R = F(i).rings;
    E = zeros(0, 4);                                   % edges [x1 y1 x2 y2]
    for k = 1:numel(R)
        P = R{k};
        if size(P,1) < 3; continue; end
        if any(P(1,:) ~= P(end,:)); P(end+1,:) = P(1,:); end %#ok<AGROW>
        E = [E; P(1:end-1,:) P(2:end,:)]; %#ok<AGROW>
    end
    if isempty(E); continue; end
    yMin = min(min(E(:,2)), min(E(:,4))); yMax = max(max(E(:,2)), max(E(:,4)));
    rows = find(Gd.lat >= yMin & Gd.lat <= yMax);
    hit = false;
    for r = rows(:).'
        y = Gd.lat(r);
        c = (E(:,2) <= y & E(:,4) > y) | (E(:,4) <= y & E(:,2) > y);
        if ~any(c); continue; end
        e = E(c, :);
        x = sort(e(:,1) + (y - e(:,2)) .* (e(:,3) - e(:,1)) ./ (e(:,4) - e(:,2)));
        for p = 1:2:numel(x)-1
            c1 = max(1, ceil((x(p)   - lon0)/res + 1 - 1e-9));
            c2 = min(nc, floor((x(p+1) - lon0)/res + 1 + 1e-9));
            if c2 >= c1
                if labelMode; M(r, c1:c2) = valueOut(i); else; M(r, c1:c2) = true; end
                hit = true;
            end
        end
    end
    if ~hit
        [~, c0] = min(abs(Gd.lon - E(1,1)));  [~, r0] = min(abs(Gd.lat - E(1,2)));
        if abs(Gd.lon(c0) - E(1,1)) <= res && abs(Gd.lat(r0) - E(1,2)) <= res
            if labelMode; M(r0, c0) = valueOut(i); else; M(r0, c0) = true; end
        end
    end
end
end
