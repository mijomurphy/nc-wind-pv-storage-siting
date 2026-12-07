function write_matrix(fname, M, rowv, colv, corner)
%WRITE_MATRIX  Save a table with row and column headings as CSV.
fid = fopen(fname, 'w');
fprintf(fid, '%s%s\n', corner, sprintf(',%g', colv));
for i = 1:numel(rowv); fprintf(fid, '%g%s\n', rowv(i), sprintf(',%.6g', M(i,:))); end
fclose(fid);
end
