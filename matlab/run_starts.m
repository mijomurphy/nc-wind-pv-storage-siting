function s = run_starts(flag)
%RUN_STARTS  Index of the first hour of every run of consecutive true values.
d = diff([0; flag(:); 0]); s = find(d == 1);
end
