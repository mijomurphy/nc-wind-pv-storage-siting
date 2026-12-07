function E = econ_eval(d, C)
%ECON_EVAL  Life-cycle economics of a wind + PV + battery design compared
%with buying all power from the grid.
%   d : design struct with fields
%       windMW, pvMWac, batMW, batMWh      installed sizes
%       deliveredMWh   energy from the hybrid plant to the data center per year
%       gridMWh        energy still bought from the grid per year
%   C : cost struct (see project_analysis.m settings)
%   E : capex, annual O&M, LCOE ($/MWh DELIVERED to the load, curtailed energy
%       earns nothing), NPV and IRR of the savings versus buying grid power,
%       simple payback, and the full cash-flow vector.
%
%   Cash flows (real dollars, no escalation):
%     year 0     : - capital (wind + PV + battery + interconnection)
%     years 1..L : + grid purchases avoided (deliveredMWh x grid price)
%                  - O&M (wind, PV, battery)
%     battery replacement every C.batLife years (energy part at C.batReplFrac
%     of today's price, i.e. the NREL mid projection), none in the final year.

L = C.life; r = C.rate;
capWind = d.windMW*1000*C.wind_perkW;
capPV   = d.pvMWac*1000*C.pv_perkWac;
capBat  = d.batMWh*1000*C.bat_perkWh + d.batMW*1000*C.bat_perkW;
capex   = capWind + capPV + capBat + C.interconnect;
om = d.windMW*1000*C.windOM_perkWyr + d.pvMWac*1000*C.pvOM_perkWyr + C.batOM_frac*capBat;
benefit = d.deliveredMWh * C.grid_perMWh;
cf = zeros(L+1, 1);
cf(1) = -capex;
cf(2:end) = benefit - om;
repl = 0;
if d.batMWh > 0
    for y = C.batLife:C.batLife:L-1
        cost = d.batMWh*1000*C.bat_perkWh*C.batReplFrac + d.batMW*1000*C.bat_perkW;
        cf(y+1) = cf(y+1) - cost; repl = repl + cost/(1+r)^y;
    end
end
disc = (1+r).^-(0:L)';
E.capex = capex; E.om = om; E.capWind = capWind; E.capPV = capPV; E.capBat = capBat;
pvCost = capex + sum(om*disc(2:end)) + repl;              % present value of all costs
pvMWh  = sum(d.deliveredMWh*disc(2:end));
E.lcoe = pvCost / pvMWh;                                    % $/MWh delivered
% total cost of serving the WHOLE load (hybrid + remaining grid purchases), $/MWh of load
E.costPerLoadMWh = (pvCost + sum(d.gridMWh*C.grid_perMWh*disc(2:end))) / sum((d.deliveredMWh + d.gridMWh)*disc(2:end));
E.annualizedCost = pvCost / sum(disc(2:end));               % $/yr equivalent
E.npv = sum(cf.*disc);
E.irr = irr_(cf);
cum = cumsum(cf); k = find(cum >= 0, 1);
if isempty(k); E.payback = NaN; else; E.payback = k - 1; end
E.cf = cf;
end

function x = irr_(cf)
f = @(r) sum(cf ./ (1+r).^(0:numel(cf)-1)');
if f(-0.99) * f(1) > 0
    x = NaN;                  % no sign change: IRR undefined (never pays back or always positive)
    return
end
try
    x = fzero(f, [-0.99 1]);
catch
    x = NaN;
end
end
