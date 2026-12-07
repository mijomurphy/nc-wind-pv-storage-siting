function write_csv(fname, C)
%WRITE_CSV  Save candidate/finalist struct array as CSV (scalar fields only).
f = fieldnames(C); keep = {};
for k = 1:numel(f)
    v = C(1).(f{k});
    if (isnumeric(v) && isscalar(v)) || ischar(v); keep{end+1} = f{k}; end %#ok<AGROW>
end
fid = fopen(fname, 'w');
fprintf(fid, 'rank,%s\n', strjoin(keep, ','));
for i = 1:numel(C)
    fprintf(fid, '%d', i);
    for k = 1:numel(keep)
        v = C(i).(keep{k});
        if ischar(v); fprintf(fid, ',"%s"', v); else, fprintf(fid, ',%.6g', v); end
    end
    fprintf(fid, '\n');
end
fclose(fid);
end
