function print_table(C, n, ttl)
%PRINT_TABLE  Console table of candidate sites.
fprintf('\n%s\n', ttl);
fprintf('%4s %-14s %8s %9s %6s %6s %4s %8s %8s %7s %7s %9s %6s\n', 'rank', 'county', 'lat', 'lon', ...
        'U100', 'CF', 'N', 'area', 'needs', 'gridkm', '$/acre', 'cost$M/yr', 'score');
for i = 1:n
    fprintf('%4d %-14s %8.4f %9.4f %6.2f %5.1f%% %4d %8.1f %8.1f %7.1f %7.0f %9.2f %6.3f\n', i, ...
        C(i).county, C(i).lat, C(i).lon, C(i).U100, 100*C(i).cf, C(i).N, C(i).area_km2, C(i).req_km2, ...
        C(i).gridKm, C(i).landValue, C(i).annCost/1e6, C(i).score);
end
end
