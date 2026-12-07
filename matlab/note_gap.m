function note_gap(msg)
%NOTE_GAP  Record a data layer that had to be skipped, in results\data_gaps.txt,
%so the report can state exactly what was not applied and where.
d = fullfile(pwd, 'results'); if ~exist(d, 'dir'); mkdir(d); end
fid = fopen(fullfile(d, 'data_gaps.txt'), 'a');
fprintf(fid, '%s  %s\n', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), msg);
fclose(fid);
warning('%s', msg);
end
