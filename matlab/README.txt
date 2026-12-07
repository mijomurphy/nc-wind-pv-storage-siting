WIND + PV + STORAGE FOR THE 14 MW DATA CENTER (MATLAB)
=====================================================
UNATTENDED RUN: put your key and email in my_keys.m, set this folder as MATLAB's
Current Folder, then type  run_all  (log saved to run_all_log.txt). Keep my_keys.m
out of anything you submit.

TWO SCRIPTS, RUN IN THIS ORDER (same folder, same MATLAB session):
  1. site_selection     -> results\  (selected site, maps, candidate tables)
  2. project_analysis   -> results_analysis\  (midterm Phases 2-5 + final Parts A-G)
Upload both results folders (plus data\wtk_*.csv and data\nsrdb_*.csv) when done.

Optional: to compare your midterm turbine, save the Vestas V112-3.3 power curve as
turbine_V112_3300.csv in this folder (two columns, no header: wind speed m/s, power kW).


HOW TO RUN (site_selection)
1. Unzip, and make this folder MATLAB's current folder (R2020b or newer; no toolboxes
   needed. If the Image Processing Toolbox is installed it is used to speed up one step).
2. Put your own keys in my_keys.m (not included in this package):
       setenv('NLR_API_KEY',  'your NLR key')                % free: developer.nlr.gov/signup
       setenv('NLR_EMAIL',    'you@school.edu')
       setenv('NASS_API_KEY', 'your USDA Quick Stats key')   % free: quickstats.nass.usda.gov/api
3. Run:   run_all     (site selection, analysis, then the wetland comparison)
4. Results: results\, results_analysis\, results_wetland0\ and run_all_log.txt.

RUN TIME: the first full run downloads a lot of map data (100 m resolution, statewide
where land survives). Expect roughly 1-3 hours depending on the servers. Everything is
cached in .\data, so an interrupted run picks up where it stopped and re-runs take minutes.
For a quick trial first, set  P.fineRes = 0.004  (about 400 m) near the top of the script.

ORDER OF WORK (exclusions first, weights last)
STAGE 1  2 km legal gate, statewide
STAGE 2  100 m tiles, only where land survived; within a tile, once nothing is left,
         the remaining (heavier) downloads are skipped
STAGE 3  wind read only for land that survived every exclusion
STAGE 4  contiguous patches large enough for the turbines (5D x 8D spacing; PV not
         counted - it can go among the turbines and is decided in the storage step)
STAGE 5  weighted score of the candidates: total annual cost of operation 45%
         (turbines needed at that site's wind + land + grid connection), available
         wind 25%, contiguous area 15%, military airspace/route/radar overlap 15%
STAGE 6  top 5 re-scored with hourly WIND Toolkit data; year-to-year check (2007-2014)

OUTPUTS (results folder)
map1_exclusions.png                      Map 1: why each piece of land was excluded (applied first)
map2-3_wind_narrowing_with_passage.png  wind on all viable land, the explanation, then
                                         only contiguous land large enough (2 panels)
map2_..., map3_...                       the two panels on their own
map4_candidates.png                      candidates, >=115 kV lines, finalists, selection
fig5/fig6                                finalist scores; selected site by year
candidates.csv, finalists.csv            all metrics; exclusion_area_km2.csv
map_passage.txt                          the explanation text; final_site.mat for later steps

EXCLUSIONS AND SETBACKS (V150-4.2, 105 m hub, 180 m tip height)
Code | Rule                                   | Data source
1    | outside North Carolina                 | Census TIGERweb states
2    | Mountain Ridge Protection Act:          | USGS 3DEP elevation
     | >= 3,000 ft AND >= 500 ft above valley  | (G.S. 113A-206(6))
3    | airport setback 6,096 m (20,000 ft)     | FAA airports: public use (PRIVATEUSE=0) + military (MIL_CODE=MIL)
4    | restricted/prohibited airspace with a   | FAA Special Use Airspace (TYPE_CODE R or P)
     | floor below tip height + 500 ft         |
5    | NEXRAD no-build zone, 4 km              | NOAA Radar Operations Center; sites from NOAA NCEI list
6    | protected land + 1.5 x tip (270 m)      | USGS PAD-US 4.1 (fee lands)
7    | managed areas & conservation easements  | NC Natural Heritage Program (NatureServe-hosted service)
     | + 270 m                                 |
8    | Natural Heritage natural areas + 270 m  | NC Natural Heritage Program
9    | critical habitat + 270 m                | USFWS (final designations)
10   | historic places, cemeteries + 270 m     | NPS National Register; OpenStreetMap cemeteries
11   | floodway and coastal V/VE zones         | FEMA National Flood Hazard Layer
12   | open water + 305 m                      | NLCD 2021; buffer from NREL reference siting
13   | wetlands + 305 m (design case)          | NLCD 2021; NREL reference siting. Comparison run with
     |                                         | wetlands only, no buffer (results_wetland0)
14   | slope > 25%                             | USGS 3DEP; threshold from NREL reference siting
15   | developed land (>= 25% of a cell)       | NLCD 2021
16   | transmission lines >= 69 kV + 1.1 x tip | OpenStreetMap (federal HIFLD Open was retired in 2025)
17   | railroads + 1.5 x tip (right-of-way)    | Census TIGER
18   | all public roads + 1.5 x tip            | Census TIGER (primary, secondary, local)
19   | homes + 2.5 x tip (450 m);              | FEMA/ORNL USA Structures (building locations)
     | other buildings + 1.1 x tip (198 m)     |
20   | military zones (only if P.softAsExclusion = true)
21   | wind below floor (only if P.windFloor > 0; off by default)
22   | contiguous patch too small for the turbines
Setback multipliers: NC model-style county ordinance (Tyrrell County, substantially
similar to the NC Wind Working Group model ordinance): 2.5 x total height from occupied
buildings on adjacent property, 1.5 x from property lines and rights-of-way. Where no
ordinance value exists, NREL's reference siting regime (Lopez et al. 2021): 1.1 x tip
height from structures, roads, rail and transmission, 4 km around NEXRAD, slope > 25%,
305 m around water and wetlands.

SCORED, NOT EXCLUDED (penalty in the 15% "military" weight)
Military operations areas, warning and alert areas (FAA SUA), military training routes
(FAA, centreline +/- published width), NEXRAD 4-36 km mitigation zone. NC's wind permit
law (G.S. 143-215.115 to .126) sends these to the military and DEQ for case-by-case
review rather than fixing no-build zones. Set P.softAsExclusion = true to exclude them.

CHECKED AGAINST THE LIVE SERVICES / PRIMARY SOURCES
- FAA airspace in NC: TYPE_CODE values are MOA, R, W, A (67 areas). Airports: TYPE_CODE
  AD = aerodrome (others: HP heliport, SP seaplane, UL, BP, GL); PRIVATEUSE 0 = public
  (RDU, CLT, ECG, ILM all 0); military fields are PRIVATEUSE 1 with MIL_CODE MIL.
- Ridge Law definition from G.S. 113A-206 itself. NOTE: the statute exempts "windmills"
  from "tall buildings or structures"; whether that covers utility-scale turbines is
  disputed, so the script applies the Ridge Law conservatively (as an exclusion).
- NC Natural Heritage data now come from the program's own NatureServe-hosted services.
- USA Structures layer holds 5,299,008 structures in NC (STATE_FIPS 37).
- FEMA flood fields FLD_ZONE / ZONE_SUBTY (values VE, "FLOODWAY") match the NFHL schema.
  FEMA's server blocks automated web readers, so the layer number (28) could not be
  opened from here; if the query fails, the script warns and skips flood zones.
- NEXRAD coordinates: KRAX, KMHX, KLTX, KAKQ, KFCX from the NOAA NCEI station list.

KNOWN LIMITS (state them in the report)
- No parcel data: the 1.5 x property-line setback is applied around protected/managed
  land, not around every private parcel (participating landowners are unknown).
- Building occupancy: a structure counts as a home if its FEMA occupancy class contains
  "resid"; everything else gets the smaller 1.1 x setback.
- Wind at screening uses the WIND Toolkit site index (100 m mean, 2007-2013) with a
  Weibull estimate for the V150; finalists use real hourly WIND Toolkit data.
- Costs in the score are screening values (wind $1,600/kW, $45/kW-yr; line $1.25 M/km;
  substation $6 M; land at the 7% required return); Part E replaces them with ATB values.

The PV, battery and solar-position functions in this folder are for the final project's
storage and PV steps; site selection does not use them.

PROJECT_ANALYSIS (run after site_selection)
Reads results\final_site.mat, downloads hourly WIND Toolkit and NSRDB data for the
selected site (design year = the most typical of 2007-2014, all 8 years for checks),
and writes results_analysis\summary.txt plus figures and CSV tables:
  Midterm Phase 2  shear, Weibull (MLE), IEC class, seasonal/diurnal, wind rose
  Phase 3          hub-height comparison, turbine count on ANNUAL ENERGY, 5D x 8D layout
  Phase 4          AEP (hourly) and hand Weibull x power-curve check, P50/P90, grid backup MW
  Phase 5          hand LCOE (CRF formula incl. O&M), NPV and IRR at 7% vs NC grid price
  Part A           hourly deficit/surplus, longest calm spell, winter/summer weeks
  Part B           PV model (tracker vs fixed, cell temperature), PV size sweep, land
  Part C           Li-ion storage sweep, one night vs worst calm spell, recharge frequency
  Part D           PV x storage table (share of load met, curtailment, cost)
  Part E           LCOE per MWh delivered, NPV, IRR for wind-only, 90/95/99/100% designs
  Part G           cost vs share of load met (80-100%), worst event, 8-year robustness
Costs: wind $1,968/kW + $43/kW-yr (2023 market average); PV $1,560/kWac + $22/kWac-yr
(ATB 2024); Li-ion $241/kWh + $372/kW, O&M 2.5%/yr, 85% round trip, replaced at 15 yr
(NREL 2025 update); grid 7.77 c/kWh (EIA 2024 NC industrial); 7%, 25 years.
