function M = gis_points_mask(lon, lat, G)
%GIS_POINTS_MASK  Mark grid cells that contain at least one point.
M = false(numel(G.lat), numel(G.lon));
c = round((lon - G.lon(1))/G.res) + 1;  r = round((G.lat(1) - lat)/G.res) + 1;
ok = c >= 1 & c <= numel(G.lon) & r >= 1 & r <= numel(G.lat);
M(sub2ind(size(M), r(ok), c(ok))) = true;
end
