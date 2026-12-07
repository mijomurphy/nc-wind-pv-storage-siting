function r = dispatch_battery(gen, load, Pbat, Ebat, rte, socMin)
%DISPATCH_BATTERY  Hour-by-hour energy balance with a battery (MW, MWh, 1-h steps).
%   gen, load : hourly vectors (MW)
%   Pbat      : battery power limit (MW, same for charge and discharge)
%   Ebat      : battery energy capacity (MWh)
%   rte       : round-trip efficiency (e.g. 0.86); split equally sqrt(rte)
%   socMin    : minimum state of charge as a fraction (e.g. 0.10)
%
%   Rule each hour: surplus charges the battery (rest is curtailed);
%   deficit is taken from the battery (rest comes from the grid).
%   The year is run twice and the 2nd pass starts from the 1st pass's
%   end state, so the result does not depend on an assumed initial charge.

n = numel(gen);
etac = sqrt(rte); etad = sqrt(rte);
Emin = socMin*Ebat; Emax = Ebat;
E0 = Emax;
for pass = 1:2
    E = E0;
    soc = zeros(n,1); grid = zeros(n,1); curt = zeros(n,1);
    chg = zeros(n,1); dis = zeros(n,1);
    for t = 1:n
        net = gen(t) - load(t);
        if net >= 0
            c = min([net, Pbat, (Emax - E)/etac]);
            E = E + c*etac;  chg(t) = c;  curt(t) = net - c;
        else
            d = min([-net, Pbat, (E - Emin)*etad]);
            E = E - d/etad;  dis(t) = d;  grid(t) = -net - d;
        end
        soc(t) = E;
    end
    E0 = E;
end
r.grid = grid; r.curt = curt; r.soc = soc; r.chg = chg; r.dis = dis;
r.grid_MWh  = sum(grid);
r.curt_MWh  = sum(curt);
r.served    = 1 - sum(grid)/sum(load);          % share of load met without the grid
r.grid_hours = sum(grid > 1e-6);
r.cycles    = sum(dis)/max(Ebat*(1-socMin), eps);
end
