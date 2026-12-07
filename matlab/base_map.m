function base_map(BM, okBM, P, Lyr)
%BASE_MAP  Background image of the state with county and state outlines.
if okBM
    image([P.bbox(1) P.bbox(3)], [P.bbox(4) P.bbox(2)], BM);
else
    patch([P.bbox(1) P.bbox(3) P.bbox(3) P.bbox(1)], [P.bbox(2) P.bbox(2) P.bbox(4) P.bbox(4)], [0.93 0.93 0.90], 'EdgeColor', 'none');
end
for j = 1:numel(Lyr.county)
    for k = 1:numel(Lyr.county(j).rings)
        R = Lyr.county(j).rings{k}; plot(R(:,1), R(:,2), '-', 'Color', [0.55 0.55 0.55], 'LineWidth', 0.3);
    end
end
for j = 1:numel(Lyr.state)
    for k = 1:numel(Lyr.state(j).rings)
        R = Lyr.state(j).rings{k}; plot(R(:,1), R(:,2), 'k-', 'LineWidth', 1.2);
    end
end
end
