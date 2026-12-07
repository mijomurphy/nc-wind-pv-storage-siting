function [L, n] = gis_label(M)
%GIS_LABEL  Label 8-connected regions of a logical mask (contiguous patches).
%Uses bwlabel if the Image Processing Toolbox is present, otherwise a
%plain breadth-first search (no toolbox needed).
if exist('bwlabel', 'file') == 2 || exist('bwlabel', 'builtin') == 5
    [L, n] = bwlabel(M, 8); return
end
[nr, nc] = size(M);
L = zeros(nr, nc); n = 0;
idx = find(M);
off = [-1 1 -nr nr -nr-1 -nr+1 nr-1 nr+1];
queue = zeros(numel(idx), 1);
for s = idx.'
    if L(s) ~= 0; continue; end
    n = n + 1; L(s) = n; head = 1; tail = 1; queue(1) = s;
    while head <= tail
        p = queue(head); head = head + 1;
        [r, c] = ind2sub([nr nc], p);
        nb = p + off;
        okr = [r>1, r<nr, true, true, r>1, r<nr, r>1, r<nr];
        okc = [true, true, c>1, c<nc, c>1, c>1, c<nc, c<nc];
        nb = nb(okr & okc);
        nb = nb(M(nb) & L(nb) == 0);
        L(nb) = n;
        queue(tail+1:tail+numel(nb)) = nb; tail = tail + numel(nb);
    end
end
end
