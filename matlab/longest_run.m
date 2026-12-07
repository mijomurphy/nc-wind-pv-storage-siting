function [runMax, eMax] = longest_run(flag, val)
%LONGEST_RUN  Longest run of consecutive true hours, and the largest
%energy (sum of val) accumulated in any single run.
runMax = 0; eMax = 0; r = 0; e = 0;
for t = 1:numel(flag)
    if flag(t); r = r + 1; e = e + val(t); else; r = 0; e = 0; end
    runMax = max(runMax, r); eMax = max(eMax, e);
end
end
