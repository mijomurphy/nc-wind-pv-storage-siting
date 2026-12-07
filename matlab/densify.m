function xy = densify(L, step)
%DENSIFY  Add points along a polyline so no gap exceeds step (degrees).
xy = zeros(0, 2);
for s = 1:size(L,1)-1
    n = max(1, ceil(hypot(L(s+1,1)-L(s,1), L(s+1,2)-L(s,2))/step)); t = (0:n-1).'/n;
    xy = [xy; L(s,1:2) + t.*(L(s+1,1:2) - L(s,1:2))]; %#ok<AGROW>
end
xy = [xy; L(end, 1:2)];
end
