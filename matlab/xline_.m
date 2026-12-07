function xline_(x, spec)
%XLINE_  Vertical reference line (works where xline is missing).
yl = ylim; hold on; plot([x x], yl, spec, 'LineWidth', 1.2);
end
