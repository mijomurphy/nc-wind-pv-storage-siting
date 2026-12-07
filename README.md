# Wind, PV and storage siting for a 14 MW data center in North Carolina

AEEE 5250 Analysis of Renewable Energy Systems, UNC Charlotte, Fall 2026 - Michael Murphy

This repository holds the complete MATLAB processing behind the revised midterm report and the final project report:
statewide site selection with real geospatial data, wind-resource and energy analysis, economics, and the
wind + PV + battery storage study.

* **Interactive map:** https://mijomurphy.github.io/nc-wind-pv-storage-siting/map.html
* **Project page with static maps:** https://mijomurphy.github.io/nc-wind-pv-storage-siting/

## Contents

| Folder | What it holds |
|---|---|
| `matlab/` | All scripts and functions. Start with `run_all.m`; see `matlab/README.txt` for the method, data sources and settings. |
| `results/` | Site selection, design case (305 m wetland buffer): maps, candidate and finalist tables, exclusion areas. |
| `results_wetland0/` | Site selection repeated with wetlands excluded but no buffer (comparison case). |
| `results_analysis/` | Wind resource, energy, economics and storage analysis for the selected site (`summary.txt` lists every result). |
| `run_all_log.txt` | Complete log of the run that produced these results. |
| `drawings/` | Single-line diagrams: editable draw.io sources (`.drawio`) with PDF and PNG exports. |
| `docs/` | Interactive map and project page (GitHub Pages). |
| `reports/` | Report PDFs. |

## Processing order (`run_all.m`)

1. `site_selection.m` - 2 km legal gate statewide (North Carolina boundary, Mountain Ridge Protection Act, airports,
   restricted airspace, NEXRAD) -> 100 m physical exclusions and setbacks in tiles where land survived (`sel_tile.m`)
   -> WIND Toolkit wind evaluated only on the remaining land -> contiguous project areas and turbine placement
   (`sel_patches.m`) -> weighted ranking of candidates (`score_candidates.m`) -> finalists re-scored with
   8 years of hourly WIND Toolkit data -> maps and tables.
2. `project_analysis.m` - wind resource, turbine and hub height, layout, annual energy with a Weibull hand check,
   grid sizing, hand LCOE / NPV / IRR, and the wind + PV + battery design study (final project Parts A-G).
3. `site_selection.m` again with `OVERRIDE.wetland_m = 0` - the no-buffer comparison.

## Running it

1. Get free keys: NLR developer key (https://developer.nlr.gov/signup/) and, optionally, a USDA Quick Stats key
   (https://quickstats.nass.usda.gov/api).
2. Copy `matlab/my_keys_TEMPLATE.m` to `matlab/my_keys.m` and paste your keys (never commit `my_keys.m`).
3. In MATLAB, set `matlab/` as the current folder and type `run_all`. No toolboxes are required.
   The first run downloads and caches the map and weather data (about 1-3 hours); later runs take minutes.

## Data sources

NLR (formerly NREL) WIND Toolkit and NSRDB; USGS PAD-US 4.1, NLCD 2021 and 3DEP; NC Natural Heritage Program;
USFWS critical habitat; FAA airports, special use airspace and military training routes; FEMA NFHL; FEMA/ORNL
USA Structures; U.S. Census TIGERweb; OpenStreetMap; National Register of Historic Places; USDA NASS;
U.S. EIA. Map library: Leaflet (BSD-2-Clause). Imagery: Esri.
