function A = padarray_(Bm, sz)
%PADARRAY_  Place logical block Bm in the top-left of a false array of size sz.
A = false(sz);
A(1:min(sz(1), size(Bm,1)), 1:min(sz(2), size(Bm,2))) = Bm(1:min(sz(1), size(Bm,1)), 1:min(sz(2), size(Bm,2)));
end
