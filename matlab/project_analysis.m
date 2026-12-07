%% PROJECT_ANALYSIS  Midterm redo (Phases 2-5) + Final project (Parts A-G)
% Wind + PV + storage for the 14 MW off-grid data center, at the site chosen
% by site_selection.m (results/final_site.mat).
%
% BEFORE RUNNING:  setenv('NLR_API_KEY','...');  setenv('NLR_EMAIL','...')
% Outputs go to .\results_analysis (figures, CSV tables, summary.txt, analysis.mat)

clc; close all;
% figures in light theme (newer MATLAB defaults to the desktop's dark theme, which makes labels pale in saved PNGs)
try, s_ = settings; s_.matlab.appearance.figure.GraphicsTheme.TemporaryValue = 'light'; catch, end
try, set(groot, 'defaultFigureColor', 'w', 'defaultAxesColor', 'w', 'defaultAxesXColor', 'k', 'defaultAxesYColor', 'k', ...
    'defaultAxesZColor', 'k', 'defaultTextColor', 'k', 'defaultLegendTextColor', 'k', 'defaultLegendColor', 'w', ...
    'defaultColorbarColor', 'k', 'defaultAxesGridColor', [0.15 0.15 0.15]); catch, end

%% ======================= SETTINGS =======================
if exist('my_keys.m', 'file'); my_keys; end          % keys are read from my_keys.m
P.apiKey = getenv('NLR_API_KEY'); P.email = getenv('NLR_EMAIL');
P.dataDir = fullfile(pwd, 'data'); P.out = fullfile(pwd, 'results_analysis');
if ~exist(P.out, 'dir'); mkdir(P.out); end

S = load(fullfile(pwd, 'results', 'final_site.mat'));     % from site_selection.m
site = S.site; SP = S.params;
P.lat = site.lat; P.lon = site.lon;
P.year = 2013; if isfield(site, 'typicalYear'); P.year = site.typicalYear; end
P.years = 2007:2014;

P.loadMW = 14; P.annualLoad = P.loadMW*8760;           % 10 MW IT x PUE 1.4
P.curve = SP.curve; P.ratedMW = 4.2; P.rotor = 150;
P.hubList = [105 123 145 155 166];                     % V150-4.2 hub heights offered
P.hub = SP.hub;                                         % design hub height (see Phase 3 output)
P.lossWind = 0.10;                                      % availability, electrical, other (no wake, per brief)
P.utcOffset = -5;                                       % EST for plots

% storage technology: lithium-ion (NREL ATB 2024 / Cole et al. 2025)
P.rte = 0.85; P.socMin = 0.10; P.batMW = 14;           % power sized to the full load

% costs (2023-2024 $) - sources in the README / report
C.wind_perkW = 1968; C.windOM_perkWyr = 43;            % 2023 market-average land-based wind (Stehly et al. 2024)
C.pv_perkWac = 1560; C.pvOM_perkWyr = 22;              % ATB 2024 utility PV, single-axis, 2023
C.bat_perkWh = 241;  C.bat_perkW = 372;                % Li-ion energy + power components (Cole et al. 2025)
C.batOM_frac = 0.025; C.batLife = 15; C.batReplFrac = 221/334;   % FOM 2.5%/yr; replacement at 2040 mid cost
C.interconnect = 6e6;                                  % substation + short tie to the data center (screening)
C.grid_perMWh = 77.7;                                  % NC industrial average 2024, 7.77 c/kWh (EIA)
C.rate = 0.07; C.life = 25;

pv = default_pv_params('tracker');

%% ======================= DATA =======================
fprintf('Site %.4f N %.4f W, design year %d\n', P.lat, -P.lon, P.year);
W = read_nlr_csv(nlr_download('wtk', P.lat, P.lon, P.year, P.dataDir, P.apiKey, P.email));
Sn = read_nlr_csv(nlr_download('nsrdb', P.lat, P.lon, P.year, P.dataDir, P.apiKey, P.email));
n = numel(W.dn); L = P.loadMW*ones(n, 1);
dvL = datevec(W.dn + P.utcOffset/24);                   % local standard time
tL = W.dn + P.utcOffset/24;
if ~exist(P.out, 'dir'); mkdir(P.out); end
out = fopen(fullfile(P.out, 'summary.txt'), 'w');
if out < 0; error('Could not open %s for writing (is it open in another program?)', fullfile(P.out, 'summary.txt')); end
say = @(varargin) cellfun(@(f) fprintf(f, varargin{:}), {1, out}, 'UniformOutput', false);   % print to screen and summary.txt

%% ======================= MIDTERM PHASE 2: WIND RESOURCE =======================
say('\n===== MIDTERM PHASE 2: WIND RESOURCE =====\n');
H = [80 100 120 140 160 200]; Um = zeros(size(H));
for j = 1:numel(H); Um(j) = mean(getcol(W, sprintf('speed at %dm', H(j)))); end
pf = polyfit(log(H), log(Um), 1); alpha = pf(1);
[Pt, vh, rho] = wind_turbine_power(W, P.hub, P.curve);
nll = @(p) -sum(log(max(realmin, (p(1)/p(2))*(vh/p(2)).^(p(1)-1).*exp(-(vh/p(2)).^p(1)))));
kc = fminsearch(@(p) nll(abs(p)), [2 mean(vh)/0.886]); kc = abs(kc);
if mean(vh) >= 10; iec = 'I'; elseif mean(vh) >= 8.5; iec = 'II'; else, iec = 'III'; end
say('Mean speed by height (m/s): %s\n', sprintf('%dm %.2f  ', [H; Um]));
say('Shear exponent (power law fit 80-200 m): %.3f\n', alpha);
say('Hub %d m: mean %.2f m/s, Weibull k = %.2f, c = %.2f m/s (MLE), mean air density %.3f kg/m3\n', ...
    P.hub, mean(vh), kc(1), kc(2), mean(rho));
say('IEC 61400-1 class by annual mean at hub: Class %s (Vave limit 7.5/8.5/10 m/s); V150-4.2 is IEC IIIB\n', iec);
say('Turbulence intensity: not in hourly WIND Toolkit data; IEC category B (Iref 0.14) assumed, consistent with the V150 rating\n');

f = figure('Color', 'w', 'Position', [50 50 1200 380]);
subplot(1,3,1); plot(Um, H, 'o-', exp(polyval(pf, log(60:210))), 60:210, '--'); grid on;
xlabel('Mean speed (m/s)'); ylabel('Height (m)'); title(sprintf('Shear, \\alpha = %.3f', alpha)); legend('WTK', 'power law', 'Location', 'southeast');
subplot(1,3,2); histc_ = histcounts_(vh, 0:1:25); bar(0.5:1:24.5, histc_/n, 1); hold on;
v = 0:0.1:25; plot(v, (kc(1)/kc(2))*(v/kc(2)).^(kc(1)-1).*exp(-(v/kc(2)).^kc(1)), 'r', 'LineWidth', 1.5);
xlabel(sprintf('Speed at %d m (m/s)', P.hub)); ylabel('Probability'); title(sprintf('Weibull k=%.2f c=%.2f', kc)); grid on;
subplot(1,3,3);
plot(1:12, accumarray(dvL(:,2), vh, [12 1], @mean), 'o-', 0:23, accumarray(dvL(:,4)+1, vh, [24 1], @mean), '.-');
xlabel('Month (o)  /  hour of day, EST (.)'); ylabel(sprintf('Mean speed at %d m (m/s)', P.hub));
title('Seasonal and diurnal pattern'); grid on; legend('monthly', 'hourly', 'Location', 'best');
saveas(f, fullfile(P.out, 'M2_resource.png'));
% wind rose (energy-weighted direction at 100 m)
dir100 = getcol(W, 'direction at 100m');
sec = mod(round(dir100/22.5), 16) + 1;
freq = accumarray(sec, 1, [16 1])/n; ewt = accumarray(sec, vh.^3, [16 1]); ewt = ewt/sum(ewt);
[~, iPrev] = max(ewt); prevailDir = (iPrev-1)*22.5;
f = figure('Color', 'w'); th = deg2rad((0:15)*22.5);
polarplot_safe([th th(1)], [freq; freq(1)]', [ewt; ewt(1)]');
title(sprintf('Direction at 100 m: frequency (blue), energy (red); prevailing energy from %.0f deg', prevailDir));
saveas(f, fullfile(P.out, 'M2_wind_rose.png'));

%% ======================= MIDTERM PHASE 3: TURBINE, HUB, LAYOUT =======================
say('\n===== MIDTERM PHASE 3: TURBINE, HUB HEIGHT AND LAYOUT =====\n');
cfH = zeros(size(P.hubList)); NH = cfH;
for j = 1:numel(P.hubList)
    Ph = wind_turbine_power(W, P.hubList(j), P.curve);
    cfH(j) = mean(Ph)/1000/P.ratedMW*(1 - P.lossWind);
    NH(j) = ceil(P.annualLoad/(cfH(j)*P.ratedMW*8760));
end
j0 = find(P.hubList == P.hub);
turbCost = P.ratedMW*1000*C.wind_perkW;
say('Hub (m) | net CF | turbines for 122,640 MWh/yr | break-even extra tower cost per turbine vs %d m\n', P.hub);
for j = 1:numel(P.hubList)
    be = (NH(j0) - NH(j))*turbCost / NH(j);
    say('  %3d   | %5.1f%% | %2d | $%.2f M\n', P.hubList(j), 100*cfH(j), NH(j), be/1e6);
end
N = NH(j0); farmMW = N*P.ratedMW;
% turbine comparison with the midterm turbine (Vestas V112-3.3), if its manufacturer
% power curve is supplied as turbine_V112_3300.csv (two columns: m/s, kW; no header)
if exist(fullfile(pwd, 'turbine_V112_3300.csv'), 'file')
    c112 = readmatrix(fullfile(pwd, 'turbine_V112_3300.csv'));
    say('\nTurbine comparison at %d m hub (same wind data, same 10%% losses):\n', P.hub);
    for tq = 1:2
        if tq == 1; cv = P.curve; rt = P.ratedMW; nm = 'V150-4.2 (IEC IIIB, 150 m rotor)';
        else, cv = c112; rt = max(c112(:,2))/1000; nm = 'V112-3.3 (IEC IIA / S, 112 m rotor)'; end
        pq = wind_turbine_power(W, P.hub, cv); cq = mean(pq)/1000/rt*(1 - P.lossWind);
        nq = ceil(P.annualLoad/(cq*rt*8760));
        say('  %-36s net CF %.1f%%, %2d turbines = %.1f MW, capital $%.0f M\n', nm, 100*cq, nq, nq*rt, nq*rt*1000*C.wind_perkW/1e6);
    end
end
say('Design: %d x Vestas V150-4.2 = %.1f MW at %d m hub (tip %d m)\n', N, farmMW, P.hub, P.hub + 75);
% layout: rows perpendicular to the prevailing energy direction
nRow = ceil(sqrt(N/1.6)); nPer = ceil(N/nRow);
[cx, ry] = meshgrid((0:nPer-1)*5*P.rotor, (0:nRow-1)*8*P.rotor);
xy = [cx(:) ry(:)]; xy = xy(1:N, :); xy = xy - mean(xy, 1);
a = deg2rad(prevailDir); R = [cos(a) sin(a); -sin(a) cos(a)];
xy = (R*xy.').';
f = figure('Color', 'w'); plot(xy(:,1)/1000, xy(:,2)/1000, 'k^', 'MarkerFaceColor', 'b', 'MarkerSize', 9); axis equal; grid on;
hold on; quiver(0, 0, -sind(prevailDir)*1.5, -cosd(prevailDir)*1.5, 0, 'r', 'LineWidth', 2);
xlabel('East (km)'); ylabel('North (km)');
title(sprintf('%d turbines, 5D crosswind x 8D downwind (arrow: prevailing energy wind from %.0f deg)', N, prevailDir));
saveas(f, fullfile(P.out, 'M3_layout.png'));
footprint_km2 = N*(5*P.rotor)*(8*P.rotor)/1e6;
say('Layout footprint %.1f km2 (patch available %.1f km2)\n', footprint_km2, site.area_km2);

%% ======================= MIDTERM PHASE 4: ENERGY AND GRID BACKUP =======================
say('\n===== MIDTERM PHASE 4: ANNUAL ENERGY AND GRID BACKUP =====\n');
wind = N*Pt/1000*(1 - P.lossWind);                      % MW, hourly, net
aep = sum(wind);
cfY = zeros(size(P.years)); aepY = cfY;
for j = 1:numel(P.years)
    Wy = read_nlr_csv(nlr_download('wtk', P.lat, P.lon, P.years(j), P.dataDir, P.apiKey, P.email));
    py = wind_turbine_power(Wy, P.hub, P.curve);
    aepY(j) = N*sum(py)/1000*(1 - P.lossWind); cfY(j) = aepY(j)/(farmMW*8760);
end
p50 = mean(aepY); p90 = p50 - 1.282*std(aepY);
% hand calculation: Weibull distribution x manufacturer power curve
v = (0:0.1:30)'; fW = (kc(1)/kc(2))*(v/kc(2)).^(kc(1)-1).*exp(-(v/kc(2)).^kc(1));
Pv = interp1(P.curve(:,1), P.curve(:,2), v, 'linear', 0); Pv(v < P.curve(1,1) | v > P.curve(end,1)) = 0;
aepWeib = N * 8760 * trapz(v, fW.*Pv)/1000 * (1 - P.lossWind);
[~, iw] = min(aepY);
say('Gross AEP %.0f MWh, net AEP %.0f MWh (%d), net CF %.1f%%\n', aep/(1-P.lossWind), aep, P.year, 100*aep/(farmMW*8760));
say('2007-2014: P50 %.0f MWh, P90 (1-yr) %.0f MWh; lowest year %d (%.0f MWh = %.0f%% of load)\n', ...
    p50, p90, P.years(iw), aepY(iw), 100*aepY(iw)/P.annualLoad);
say('Annual energy vs load: %.0f%% (design year)\n', 100*aep/P.annualLoad);
say('Hand check: AEP = N x 8760 x integral(f_Weibull(v) P(v) dv) x (1 - losses) = %d x 8760 x %.0f kW x %.2f = %.0f MWh (hourly simulation %.0f MWh, %+.1f%%)\n', ...
    N, trapz(v, fW.*Pv), 1 - P.lossWind, aepWeib, aep, 100*(aepWeib/aep - 1));
say('Grid connection: up to %.1f MW import (whole load when calm); up to %.1f MW export if surplus is sold\n', ...
    P.loadMW, max(0, farmMW*(1-P.lossWind) - P.loadMW));
f = figure('Color', 'w'); bar(P.years, aepY/1000); hold on; yline_(P.annualLoad/1000, 'r--');
ylabel('Net AEP (GWh)'); title('Annual energy by year vs data-center load (red)'); grid on;
saveas(f, fullfile(P.out, 'M4_aep_by_year.png'));

%% ======================= MIDTERM PHASE 5: ECONOMICS (WIND ONLY) =======================
say('\n===== MIDTERM PHASE 5: ECONOMICS, WIND ONLY =====\n');
dA = struct('windMW', farmMW, 'pvMWac', 0, 'batMW', 0, 'batMWh', 0, 'deliveredMWh', aep, 'gridMWh', 0);
EA = econ_eval(dA, C);
selfUse = sum(min(wind, L));
dB = dA; dB.deliveredMWh = selfUse; dB.gridMWh = P.annualLoad - selfUse;
EB = econ_eval(dB, C);
say('CapEx $%.1f M (wind $%.1f M + interconnection $%.1f M), O&M $%.2f M/yr\n', EA.capex/1e6, EA.capWind/1e6, C.interconnect/1e6, EA.om/1e6);
crf = C.rate*(1+C.rate)^C.life/((1+C.rate)^C.life - 1);
say('Hand LCOE = (CRF x CapEx + O&M) / AEP, CRF = r(1+r)^n/((1+r)^n-1) = %.4f (r = 7%%, n = %d)\n', crf, C.life);
say('          = (%.4f x $%.1f M + $%.2f M) / %.0f MWh = $%.1f/MWh\n', crf, EA.capex/1e6, EA.om/1e6, aep, (crf*EA.capex + EA.om)/aep);
say('(a) All energy valued at the grid price (annual matching, as in the midterm): LCOE $%.1f/MWh, NPV $%.1f M, IRR %s\n', ...
    EA.lcoe, EA.npv/1e6, pct(EA.irr));
say('(b) Only energy used hour by hour (%.0f%% of load), surplus unpaid: LCOE $%.1f/MWh delivered, NPV $%.1f M, IRR %s\n', ...
    100*selfUse/P.annualLoad, EB.lcoe, EB.npv/1e6, pct(EB.irr));
say('Grid power: $%.1f/MWh -> $%.2f M/yr for the full load\n', C.grid_perMWh, P.annualLoad*C.grid_perMWh/1e6);

%% ======================= FINAL PART A: WIND ALONE, HOUR BY HOUR =======================
say('\n===== FINAL PART A: CAN THE WIND FARM DO IT ALONE? =====\n');
net = L - wind; def = max(net, 0); sur = max(-net, 0); isDef = def > 0;
[runMax, eMax] = longest_run(isDef, def);
runs = run_lengths(isDef);
[~, iE] = max(run_energy(isDef, def));
say('Deficit %.0f MWh (%.0f%% of load) in %d hours; surplus %.0f MWh\n', sum(def), 100*sum(def)/P.annualLoad, sum(isDef), sum(sur));
say('Longest deficit run %d h (%.1f days); largest energy missing in one run %.0f MWh\n', runMax, runMax/24, eMax);
say('Deficit runs: %d total; %d longer than 12 h, %d longer than 48 h, %d longer than 96 h\n', ...
    numel(runs), sum(runs > 12), sum(runs > 48), sum(runs > 96));
monthDef = accumarray(dvL(:,2), def, [12 1]); hourDefShare = accumarray(dvL(:,4)+1, isDef, [24 1], @mean);
say('Monthly deficit (MWh): %s\n', sprintf('%.0f ', monthDef));
say('DECISION A: wind alone cannot run the data center off-grid: it meets %.0f%% of the load hour by hour. ', 100*selfUse/P.annualLoad);
say('The shortfalls are multi-day calm spells (up to %.1f days), not just nightly dips.\n', runMax/24);
f = figure('Color', 'w', 'Position', [50 50 1200 650]);
wk = {datenum(P.year,1,8), datenum(P.year,7,8)}; %#ok<DATNM> % serial dates match the time axis ttl = {'Winter week', 'Summer week'};
for k = 1:2
    subplot(2,1,k); m = tL >= wk{k} & tL < wk{k} + 7;
    area(tL(m), wind(m), 'FaceColor', [0.5 0.7 1]); hold on; plot(tL(m), L(m), 'r', 'LineWidth', 1.5);
    datetick('x', 'ddd dd mmm', 'keeplimits'); ylabel('MW'); grid on; title(ttl{k}); legend('wind', 'load'); %#ok<DATIC>
end
saveas(f, fullfile(P.out, 'A_weeks.png'));
f = figure('Color', 'w', 'Position', [50 50 1200 380]);
subplot(1,3,1); bar(monthDef/1000); xlabel('Month'); ylabel('Deficit (GWh)'); grid on; title('Monthly deficit');
subplot(1,3,2); bar(0:23, 100*hourDefShare); xlabel('Hour (EST)'); ylabel('% of hours in deficit'); grid on; title('By hour of day');
subplot(1,3,3); histogram_(runs, [1 3 6 12 24 48 96 192 400]); xlabel('Deficit run length (h)'); ylabel('Count'); grid on; title('Deficit run lengths');
saveas(f, fullfile(P.out, 'A_patterns.png'));

%% ======================= FINAL PART B: PV =======================
say('\n===== FINAL PART B: IS PV NEEDED, AND HOW BIG? =====\n');
[pvT, oT] = pv_power_1mw(Sn, P.lat, P.lon, pv);
pvF = pv_power_1mw(Sn, P.lat, P.lon, default_pv_params('fixed'));
pv0 = pv; pv0.gamma = 0; pvT0 = pv_power_1mw(Sn, P.lat, P.lon, pv0);
say('1 MWac PV (%.2f MWdc), single-axis tracker: %.0f MWh/yr (CF %.1f%%); fixed 25 deg: %.0f MWh/yr\n', ...
    pv.dcac, sum(pvT), 100*sum(pvT)/8760, sum(pvF));
say('Cell-temperature loss: %.1f%% of annual energy (cells reach %.0f C); clipping %.0f MWh/MWac\n', ...
    100*(1 - sum(pvT)/sum(pvT0)), max(oT.Tc), oT.clip_MWh);
say('Check against PVWatts (same site, %.2f DC/AC, 14%% losses, 1-axis): enter %.4f, %.4f at pvwatts.nlr.gov\n', pv.dcac, P.lat, P.lon);
pvSizes = 0:5:200; servB = zeros(size(pvSizes)); curtB = servB;
for j = 1:numel(pvSizes)
    g = wind + pvSizes(j)*pvT;
    servB(j) = sum(min(g, L))/P.annualLoad; curtB(j) = sum(max(g - L, 0));
end
nightShare = sum(def(oT.zen >= 90))/sum(def);
say('PV size (MWac) -> share of load met without storage: %s\n', sprintf('%d:%.1f%% ', [pvSizes(1:4:end); 100*servB(1:4:end)]));
say('%.0f%% of the wind deficit falls at night, when PV produces nothing: PV alone cannot close the gap; the curve flattens\n', 100*nightShare);
landAcres = pv.acres_per_MWac*pvSizes;
f = figure('Color', 'w', 'Position', [50 50 1100 400]);
subplot(1,2,1); plot(pvSizes, 100*(1 - servB), 'o-'); grid on; xlabel('PV size (MWac)'); ylabel('Load not met (%)');
title('Remaining deficit vs PV size (no storage)');
subplot(1,2,2); plot(pvSizes, curtB/1000, 's-'); grid on; xlabel('PV size (MWac)'); ylabel('Curtailed energy (GWh)'); title('Curtailment grows');
saveas(f, fullfile(P.out, 'B_pv_sweep.png'));
say('Land: %.1f acres per MWac (tracking); PV can sit among the turbines on the %.1f km2 (%.0f acres) site\n', ...
    pv.acres_per_MWac, site.area_km2, site.area_km2*247.1);

%% ======================= FINAL PART C: STORAGE =======================
say('\n===== FINAL PART C: IS STORAGE NEEDED, AND HOW BIG? =====\n');
nightE = P.loadMW*12;
Elist = [0 14 28 56 112 224 448 896 1792 3584 7168];
servC = zeros(size(Elist)); fullDays = servC;
for j = 1:numel(Elist)
    r = dispatch_battery(wind, L, P.batMW, max(Elist(j), 1e-6), P.rte, P.socMin);
    servC(j) = r.served;
    if Elist(j) > 0
        dsoc = reshape(r.soc(1:floor(n/24)*24), 24, []); fullDays(j) = mean(max(dsoc) >= 0.999*Elist(j));
    end
end
say('One night at full load needs %.0f MWh; the worst calm spell needs %.0f MWh (%.0f nights)\n', nightE, eMax, eMax/nightE);
say('Battery (14 MW) energy -> share of load met with wind only: %s\n', sprintf('%d MWh:%.1f%% ', [Elist; 100*servC]));
say('Share of days the battery reaches full charge: %s\n', sprintf('%.0f%% ', 100*fullDays(2:end)));
Pl = [7 14 21 28]; servP = zeros(size(Pl));
for j = 1:numel(Pl); r = dispatch_battery(wind, L, Pl(j), 448, P.rte, P.socMin); servP(j) = r.served; end
say('Power at 448 MWh: %s\n', sprintf('%d MW:%.1f%% ', [Pl; 100*servP]));
f = figure('Color', 'w'); semilogx(max(Elist, 7), 100*servC, 'o-'); grid on;
xlabel('Battery energy (MWh), 14 MW'); ylabel('Load met without grid (%)'); title('Wind + battery'); xline_(nightE, 'g--'); xline_(eMax, 'r--');
saveas(f, fullfile(P.out, 'C_storage_sweep.png'));

%% ======================= FINAL PART D: COMBINED SYSTEM =======================
say('\n===== FINAL PART D: WIND + PV + STORAGE =====\n');
pvG = [0:10:100 125 150 200];
EG  = [0 28 56 84 112 168 224 336 448 672 896 1344 1792 2688 3584 5376 7168 10752 14336];
SV = zeros(numel(pvG), numel(EG)); CU = SV; AC = SV; GH = SV;
for i = 1:numel(pvG)
    for j = 1:numel(EG)
        g = wind + pvG(i)*pvT;
        r = dispatch_battery(g, L, P.batMW*(EG(j) > 0), max(EG(j), 1e-6), P.rte, P.socMin);
        SV(i,j) = r.served; CU(i,j) = r.curt_MWh; GH(i,j) = r.grid_hours;
        d = struct('windMW', farmMW, 'pvMWac', pvG(i), 'batMW', P.batMW*(EG(j) > 0), 'batMWh', EG(j), ...
                   'deliveredMWh', P.annualLoad - r.grid_MWh, 'gridMWh', r.grid_MWh);
        e = econ_eval(d, C); AC(i,j) = e.annualizedCost + r.grid_MWh*C.grid_perMWh;   % hybrid + leftover grid, $/yr
    end
    fprintf('  PV %d MW done\n', pvG(i));
end
write_matrix(fullfile(P.out, 'D_share_met.csv'), SV*100, pvG, EG, 'PV_MWac\\Battery_MWh');
write_matrix(fullfile(P.out, 'D_curtailed_MWh.csv'), CU, pvG, EG, 'PV_MWac\\Battery_MWh');
write_matrix(fullfile(P.out, 'D_total_cost_MUSDyr.csv'), AC/1e6, pvG, EG, 'PV_MWac\\Battery_MWh');
say('Share of load met (%%), rows PV MWac %s, columns battery MWh %s:\n', mat2str(pvG), mat2str(EG));
for i = 1:numel(pvG); say('  %4d | %s\n', pvG(i), sprintf('%6.2f', 100*SV(i,:))); end
targets = [0.80 0.85 0.90 0.95 0.97 0.99 0.995 0.999 1.0];
best = struct('t', {}, 'pv', {}, 'E', {}, 'served', {}, 'cost', {});
for t = targets
    ok = SV >= t - 1e-9;
    if ~any(ok(:)); continue; end
    c = AC; c(~ok) = inf; [cmin, k] = min(c(:)); [i, j] = ind2sub(size(c), k);
    best(end+1) = struct('t', t, 'pv', pvG(i), 'E', EG(j), 'served', SV(i,j), 'cost', cmin); %#ok<SAGROW>
end
for b = best; say('  cheapest design for >= %.1f%%: PV %d MWac + battery %d MWh -> %.2f%% met, total $%.2f M/yr\n', 100*b.t, b.pv, b.E, 100*b.served, b.cost/1e6); end
full = best([best.t] == 1.0);
if isempty(full)
    say('DECISION D: 100%% off-grid is NOT reached within %d MWac PV and %d MWh of storage (best %.2f%%).\n', max(pvG), max(EG), 100*max(SV(:)));
else
    say('DECISION D: 100%% off-grid needs PV %d MWac + %d MWh battery (smallest-cost combination tested).\n', full.pv, full.E);
end
f = figure('Color', 'w', 'Position', [50 50 900 500]);
imagesc(1:numel(EG), 1:numel(pvG), 100*SV); set(gca, 'XTick', 1:numel(EG), 'XTickLabel', EG, 'YTick', 1:numel(pvG), 'YTickLabel', pvG);
xlabel('Battery energy (MWh, 14 MW)'); ylabel('PV (MWac)'); colorbar; title('Share of load met without the grid (%)');
for i = 1:numel(pvG); for j = 1:numel(EG); text(j, i, sprintf('%.1f', 100*SV(i,j)), 'HorizontalAlignment', 'center', 'FontSize', 7); end; end
saveas(f, fullfile(P.out, 'D_table_heatmap.png'));
% recommended design (set after looking at Part G; default: cheapest >= 99%)
rec = best(find([best.t] >= 0.99, 1)); if isempty(rec); rec = best(end); end
g = wind + rec.pv*pvT; rR = dispatch_battery(g, L, P.batMW*(rec.E > 0), max(rec.E, 1e-6), P.rte, P.socMin);
gh = rR.grid > 1e-6;
say('Recommended (cheapest >= 99%%): PV %d MWac + %d MW / %d MWh: grid %.0f MWh in %d h; curtailed %.0f MWh (%.0f%% of generation)\n', ...
    rec.pv, P.batMW, rec.E, rR.grid_MWh, sum(gh), rR.curt_MWh, 100*rR.curt_MWh/sum(g));
if any(gh)
    say('Grid hours by month: %s; mean hub wind in those hours %.1f m/s vs %.1f overall\n', ...
        sprintf('%d ', accumarray(dvL(gh,2), 1, [12 1])), mean(vh(gh)), mean(vh));
end
f = figure('Color', 'w', 'Position', [50 50 1200 420]);
plot(tL, rR.soc/max(rec.E,1)*100, 'b'); hold on; plot(tL(gh), zeros(sum(gh),1), 'r.', 'MarkerSize', 10);
datetick('x', 'mmm'); ylabel('Battery state of charge (%)'); grid on; title('Recommended design: state of charge, grid hours in red'); %#ok<DATIC>
saveas(f, fullfile(P.out, 'D_soc_year.png'));

%% ======================= FINAL PART E: ECONOMICS =======================
say('\n===== FINAL PART E: ECONOMICS =====\n');
say('Grid only: $%.2f M/yr (%.1f $/MWh)\n', P.annualLoad*C.grid_perMWh/1e6, C.grid_perMWh);
sel = best(ismember([best.t], [0.9 0.95 0.99 1.0]));
designs = struct('name', 'wind only', 'pv', 0, 'E', 0);
for b = sel; designs(end+1) = struct('name', sprintf('>=%.1f%%', 100*b.t), 'pv', b.pv, 'E', b.E); end %#ok<SAGROW>
fid = fopen(fullfile(P.out, 'E_designs.csv'), 'w');
fprintf(fid, 'design,PV_MWac,battery_MWh,share_met,capex_MUSD,LCOE_USD_per_MWh_delivered,cost_per_load_MWh,NPV_MUSD,IRR\n');
for d0 = designs
    g = wind + d0.pv*pvT; r = dispatch_battery(g, L, P.batMW*(d0.E > 0), max(d0.E, 1e-6), P.rte, P.socMin);
    dd = struct('windMW', farmMW, 'pvMWac', d0.pv, 'batMW', P.batMW*(d0.E > 0), 'batMWh', d0.E, ...
                'deliveredMWh', P.annualLoad - r.grid_MWh, 'gridMWh', r.grid_MWh);
    e = econ_eval(dd, C);
    say('  %-9s PV %3d MW, %5d MWh: met %.2f%%, CapEx $%.0f M, LCOE $%.0f/MWh delivered, all-in $%.0f/MWh of load, NPV $%.0f M, IRR %s\n', ...
        d0.name, d0.pv, d0.E, 100*r.served, e.capex/1e6, e.lcoe, e.costPerLoadMWh, e.npv/1e6, pct(e.irr));
    fprintf(fid, '%s,%d,%d,%.4f,%.2f,%.1f,%.1f,%.2f,%.4f\n', d0.name, d0.pv, d0.E, r.served, e.capex/1e6, e.lcoe, e.costPerLoadMWh, e.npv/1e6, e.irr);
end
fclose(fid);

%% ======================= PART G (GRADUATE): COST OF THE LAST FEW PERCENT =======================
say('\n===== PART G: COST VS SHARE OF LOAD MET =====\n');
tG = [0.80 0.85 0.90 0.92 0.94 0.96 0.97 0.98 0.99 0.995 0.999 1.0];
cG = nan(size(tG)); pG = cG; eG = cG;
for k = 1:numel(tG)
    ok = SV >= tG(k) - 1e-9; if ~any(ok(:)); continue; end
    c = AC; c(~ok) = inf; [cG(k), q] = min(c(:)); [i, j] = ind2sub(size(c), q); pG(k) = pvG(i); eG(k) = EG(j);
end
f = figure('Color', 'w'); plot(100*tG, cG/1e6, 'o-', 'LineWidth', 1.5); grid on;
xlabel('Share of load met without the grid (%)'); ylabel('Total cost incl. remaining grid power ($M/yr)');
title('Cost of the last few percent'); yline_(P.annualLoad*C.grid_perMWh/1e6, 'r--');
for k = 1:numel(tG); if isfinite(cG(k)); text(100*tG(k), cG(k)/1e6, sprintf('  %d/%d', pG(k), eG(k)), 'FontSize', 7); end; end
saveas(f, fullfile(P.out, 'G_cost_curve.png'));
say('target | PV MWac | battery MWh | $M/yr | marginal $ per extra MWh served\n');
for k = 1:numel(tG)
    if ~isfinite(cG(k)); say('  %.1f%% | not reached in the tested range\n', 100*tG(k)); continue; end
    mc = NaN; if k > 1 && isfinite(cG(k-1)); mc = (cG(k) - cG(k-1)) / ((tG(k) - tG(k-1))*P.annualLoad); end
    say('  %5.1f%% | %3d | %5d | %.2f | %s\n', 100*tG(k), pG(k), eG(k), cG(k)/1e6, num2str(mc, '%.0f'));
end
[~, iWorst] = max(run_energy(isDef, def));
rs = run_starts(isDef);
say('Worst calm spell starts %s (local) and lasts %d h: this single event sets the storage size at the top of the curve\n', ...
    datestr(tL(rs(iWorst))), runMax); %#ok<DATST>

% robustness: the recommended (>=99%) and the 100% designs in every year 2007-2014
say('\nDesigns re-run with each year of wind and solar data (same year for both):\n');
chkD = best(ismember([best.t], [0.99 1.0]));
yrRes = nan(numel(P.years), numel(chkD));
for j = 1:numel(P.years)
    Wy = read_nlr_csv(nlr_download('wtk', P.lat, P.lon, P.years(j), P.dataDir, P.apiKey, P.email));
    Sy = read_nlr_csv(nlr_download('nsrdb', P.lat, P.lon, P.years(j), P.dataDir, P.apiKey, P.email));
    wy = N*wind_turbine_power(Wy, P.hub, P.curve)/1000*(1 - P.lossWind);
    py = pv_power_1mw(Sy, P.lat, P.lon, pv);
    for k = 1:numel(chkD)
        r = dispatch_battery(wy + chkD(k).pv*py, P.loadMW*ones(size(wy)), P.batMW*(chkD(k).E > 0), max(chkD(k).E, 1e-6), P.rte, P.socMin);
        yrRes(j, k) = r.served;
    end
    say('  %d: %s\n', P.years(j), sprintf('PV %d/%d MWh -> %.2f%%   ', [[chkD.pv]; [chkD.E]; 100*yrRes(j,:)]));
end
vars_ = whos; keep_ = {};
for k_ = 1:numel(vars_)   % numbers, text and structs only: no figure handles (keeps the file small)
    if ~any(strcmp(vars_(k_).class, {'matlab.ui.Figure', 'matlab.graphics.axis.Axes', 'function_handle'})) && ~isa(eval(vars_(k_).name), 'handle')
        keep_{end+1} = vars_(k_).name; %#ok<SAGROW>
    end
end
save(fullfile(P.out, 'analysis.mat'), keep_{:});
fclose(out);
fprintf('\nDone. See %s\n', P.out);
