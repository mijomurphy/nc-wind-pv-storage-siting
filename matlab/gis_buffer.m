function B = gis_buffer(M, dist_m, Gd)
%GIS_BUFFER  Grow a logical mask outward by dist_m metres (a setback).
%Uses repeated 3x3 dilation (alternating square and cross, which gives a
%near-circular octagon). The cell size in metres is taken as the smaller
%of its east-west and north-south sides, so the setback is never short.
%Needs no toolboxes.
B = M;
if dist_m <= 0; return; end
dx = Gd.res * 111320 * cosd(mean(Gd.lat));  dy = Gd.res * 110574;
n = ceil(dist_m / min(dx, dy));
sq = ones(3); cr = [0 1 0; 1 1 1; 0 1 0];
for k = 1:n
    if mod(k, 2); K = sq; else; K = cr; end
    B = conv2(double(B), K, 'same') > 0;
end
end
