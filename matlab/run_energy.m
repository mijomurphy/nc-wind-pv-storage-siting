function E = run_energy(flag, val)
%RUN_ENERGY  Sum of val over each run of consecutive true values (MWh per deficit run).
d = diff([0; flag(:); 0]); s = find(d == 1); e = find(d == -1) - 1; %#ok<FNDSB> % start/end indices are needed
cs = [0; cumsum(val(:))]; E = cs(e+1) - cs(s);
end
