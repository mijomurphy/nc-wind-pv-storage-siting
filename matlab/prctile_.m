function q = prctile_(x, p)
%PRCTILE_  Percentile without the Statistics Toolbox.
x = sort(x(isfinite(x))); if isempty(x); q = NaN; return; end
q = x(max(1, min(numel(x), round(p/100*numel(x)))));
end
