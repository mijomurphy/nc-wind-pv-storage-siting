function finish_map(P, ttl)
%FINISH_MAP  Axes, aspect ratio (lon/lat at NC's latitude), title, credits.
set(gca, 'YDir', 'normal', 'Layer', 'top'); axis([P.bbox(1) P.bbox(3) P.bbox(2) P.bbox(4)]);
daspect([1 cosd(35.3) 1]); box on;
xlabel('Longitude'); ylabel('Latitude'); title(ttl);
txt = 'Data: NLR WIND Toolkit, USGS PAD-US/NLCD/3DEP, USFWS, NCNHP, FAA, Census TIGER, OSM';
if ~strcmpi(P.basemap, 'none'); txt = [txt '; basemap Esri']; end
text(P.bbox(1)+0.05, P.bbox(2)+0.08, txt, 'FontSize', 7, 'Color', [0.2 0.2 0.2], 'BackgroundColor', 'w');
end
