function cf = v150_cf_est(U100, hub, curve, k, alpha, loss)
%V150_CF_EST  Quick net capacity-factor estimate for a turbine from a mean
%100 m wind speed (used to compare candidate land before hourly data):
%Weibull distribution with shape k, mean scaled to hub height with the
%power law (exponent alpha), integrated over the power curve, minus losses.
%   U100 : vector of mean wind speeds at 100 m (m/s)
v  = (0:0.25:30)';
Pc = interp1(curve(:,1), curve(:,2), v, 'linear', 0);
Pc(v < curve(1,1) | v > curve(end,1)) = 0;
rated = max(curve(:,2));
cf = zeros(size(U100));
for i = 1:numel(U100)
    Uh = U100(i) * (hub/100)^alpha;
    c  = Uh / gamma(1 + 1/k);
    f  = (k/c) * (v/c).^(k-1) .* exp(-(v/c).^k);
    cf(i) = trapz(v, f .* Pc) / rated * (1 - loss);
end
end
