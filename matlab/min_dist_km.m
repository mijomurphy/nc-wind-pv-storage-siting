function d = min_dist_km(xy, vxy)
%MIN_DIST_KM  Shortest distance (km) from any point in xy to any point in
%vxy (both [lon lat]); equirectangular approximation, fine at these scales.
if isempty(vxy); d = Inf; return; end
lat0 = mean(xy(:,2)); kx = 111.32*cosd(lat0); ky = 110.57;
box = [min(xy(:,1)) max(xy(:,1)) min(xy(:,2)) max(xy(:,2))];
d = Inf; rad = 0.5;
while ~isfinite(d)
    k = vxy(:,1) > box(1)-rad & vxy(:,1) < box(2)+rad & vxy(:,2) > box(3)-rad & vxy(:,2) < box(4)+rad;
    V = vxy(k, :);
    for s = 1:500:size(xy,1)
        X = xy(s:min(s+499, end), :);
        if isempty(V); break; end
        D2 = ((X(:,1) - V(:,1).')*kx).^2 + ((X(:,2) - V(:,2).')*ky).^2;
        d = min(d, sqrt(min(D2(:))));
    end
    if rad > 5; break; end
    rad = rad*2;
end
end
