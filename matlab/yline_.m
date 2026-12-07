function yline_(y, spec)
%YLINE_  Horizontal reference line (works where yline is missing).
xl = xlim; hold on; plot(xl, [y y], spec, 'LineWidth', 1.2);
end
