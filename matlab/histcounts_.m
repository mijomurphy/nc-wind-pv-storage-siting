function c = histcounts_(x, edges)
%HISTCOUNTS_  Counts of x in bins [edges(k), edges(k+1)) (base MATLAB/Octave).
c = zeros(1, numel(edges)-1);
for k = 1:numel(edges)-1; c(k) = sum(x >= edges(k) & x < edges(k+1)); end
end
