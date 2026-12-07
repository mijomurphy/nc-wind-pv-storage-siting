function polarplot_safe(th, r1, r2)
%POLARPLOT_SAFE  Two-series wind rose with polarplot (MATLAB) or polar (Octave).
try
    polarplot(th, r1, 'b-o'); hold on; polarplot(th, r2, 'r-s');
    ax = gca; ax.ThetaZeroLocation = 'top'; ax.ThetaDir = 'clockwise';
catch
    polar(pi/2 - th, r1, 'b-o'); hold on; polar(pi/2 - th, r2, 'r-s'); %#ok<POLAR> % fallback for Octave only
end
end
