function M = gis_rasterize_lines(F, G)
%GIS_RASTERIZE_LINES  Mark every grid cell that a line (or point) feature
%passes through. Lines are densified to half a cell so no cell is skipped.
M = false(numel(G.lat), numel(G.lon));
for i = 1:numel(F)
    for k = 1:numel(F(i).rings)
        L = F(i).rings{k};
        if size(L, 1) == 1
            xy = L;
        else
            xy = zeros(0, 2);
            for s = 1:size(L,1)-1
                n = max(1, ceil(hypot(L(s+1,1)-L(s,1), L(s+1,2)-L(s,2)) / (G.res/2)));
                t = (0:n).'/n;
                xy = [xy; L(s,:) + t.*(L(s+1,:) - L(s,:))]; %#ok<AGROW>
            end
        end
        c = round((xy(:,1) - G.lon(1))/G.res) + 1;
        r = round((G.lat(1) - xy(:,2))/G.res) + 1;
        ok = c >= 1 & c <= numel(G.lon) & r >= 1 & r <= numel(G.lat);
        M(sub2ind(size(M), r(ok), c(ok))) = true;
    end
end
end
