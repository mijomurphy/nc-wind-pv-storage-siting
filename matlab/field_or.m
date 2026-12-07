function v = field_or(s, name, default)
%FIELD_OR  s.(name) if it exists and is not empty, otherwise default.
if isstruct(s) && isfield(s, name) && ~isempty(s.(name)); v = s.(name); else, v = default; end
end
