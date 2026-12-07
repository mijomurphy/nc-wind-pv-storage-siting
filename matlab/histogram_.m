function histogram_(x, edges)
%HISTOGRAM_  Bar chart of counts per bin, labelled with bin edges.
c = histcounts_(x, edges);
bar(1:numel(c), c);
set(gca, 'XTick', 1:numel(c), 'XTickLabel', arrayfun(@(a, b) sprintf('%d-%d', a, b), edges(1:end-1), edges(2:end)-1, 'UniformOutput', false));
end
