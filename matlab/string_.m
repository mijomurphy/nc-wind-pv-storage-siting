function s = string_(x)
%STRING_  Numeric value to text (leaves text unchanged).
if isnumeric(x); s = num2str(x); else; s = x; end
end
