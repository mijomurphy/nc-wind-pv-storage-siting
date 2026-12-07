function s = pct(x)
%PCT  Fraction as a percent string, 'n/a' if NaN.
if isnan(x); s = 'n/a'; else, s = sprintf('%.1f%%', 100*x); end
end
