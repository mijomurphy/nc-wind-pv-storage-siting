function s = wrap_text(s, width)
%WRAP_TEXT  Insert line breaks so no line is longer than width characters.
words = strsplit(s, ' '); lines = {}; cur = '';
for k = 1:numel(words)
    if isempty(cur); t = words{k}; else; t = [cur ' ' words{k}]; end
    if numel(t) > width && ~isempty(cur); lines{end+1} = cur; cur = words{k}; else; cur = t; end %#ok<AGROW>
end
lines{end+1} = cur;
s = strjoin(lines, sprintf('\n'));
end
