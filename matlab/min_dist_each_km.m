function d = min_dist_each_km(xy, V)
%MIN_DIST_EACH_KM  Distance (km) from each point in xy to the nearest point in V.
d = inf(size(xy,1), 1);
if isempty(V); return; end
for s = 1:2000:size(V,1)
    Vs = V(s:min(s+1999, end), :);
    D2 = ((xy(:,1) - Vs(:,1).')*111.32.*cosd(xy(:,2))).^2 + ((xy(:,2) - Vs(:,2).')*110.57).^2;
    d = min(d, sqrt(min(D2, [], 2)));
end
end
