function v = getcol(D, pattern)
%GETCOL  Return the data column whose header matches a regular expression
%(case-insensitive). Errors if none or more than one match.
hit = find(~cellfun(@isempty, regexpi(D.names, pattern, 'once')));
if numel(hit) ~= 1
    error('Column pattern "%s" matched %d columns. Headers: %s', pattern, numel(hit), strjoin(D.names, ' | '));
end
v = D.X(:, hit);
end
