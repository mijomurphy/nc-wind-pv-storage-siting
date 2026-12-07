function F = add_bb(F)
%ADD_BB  Store each feature's lon/lat extent in F(i).bb for fast lookups.
for i = 1:numel(F)
    xy = cat(1, F(i).rings{:});
    F(i).bb = [min(xy(:,1)) min(xy(:,2)) max(xy(:,1)) max(xy(:,2))];
end
if isempty(F); F = struct('rings', {}, 'type', {}, 'props', {}, 'bb', {}); end
end
