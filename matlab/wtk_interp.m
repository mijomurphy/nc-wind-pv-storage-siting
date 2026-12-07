function Vq = wtk_interp(x, y, v, xq, yq)
%WTK_INTERP  Interpolate scattered WIND Toolkit site values to query points
%(natural-neighbour inside the sites, nearest outside).
if exist('scatteredInterpolant', 'file') || exist('scatteredInterpolant', 'builtin')
    F = scatteredInterpolant(x(:), y(:), v(:), 'natural', 'nearest');
    Vq = F(xq, yq);
else                                    % GNU Octave fallback
    Vq = griddata(x(:), y(:), v(:), xq, yq, 'linear');
    bad = isnan(Vq);
    if any(bad(:))
        Vq(bad) = griddata(x(:), y(:), v(:), xq(bad), yq(bad), 'nearest');
    end
end
end
