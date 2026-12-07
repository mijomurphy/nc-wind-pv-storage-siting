function r = run_lengths(flag)
%RUN_LENGTHS  Lengths (hours) of every run of consecutive true values.
d = diff([0; flag(:); 0]); s = find(d == 1); e = find(d == -1) - 1; r = e - s + 1;
end
