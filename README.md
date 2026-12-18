# Freetown Rainfall & Flood Analysis

> A reproducible and scalable R workflow for combining rainfall, flood,
> population and spatial data at city level and above. Uses Freetown,
> Sierra Leone as the initial case, designed for extension to other
> cities and regions.

**Author:** Rajith Lakshman
**Last updated:** December 2026
**Status:** Work in progress

---

## Design Philosophy

This project was inspired by settlement-level disaster-risk research in
Freetown, but recognises that the approximately 5 km rainfall data
(CHIRPS) cannot support fine-grained comparisons between neighbouring
settlements. The pipeline therefore operates at city level and above.

To switch to a different city or country, edit one file: `R/config.R`.
Geographic parameters (bounding box, centre point, UTM zone, JRC tile
names) are derived automatically from the GADM boundary after script 01
downloads it — see `R/derive_params.R`.

---

## Study Area and Data Grid

![Study extent over the Western Urban boundary, with the CHIRPS 0.05 degree grid](docs/figures/study_extent_chirps_grid.png)

The map shows the GADM district boundary (dark red outline), the study box
derived from it (blue dashed), and the CHIRPS 0.05 degree grid. The derived box
is the bounding box of the district and is what the pipeline uses. It is
covered by four CHIRPS cells, none of them nodata. Grey cells hold the CHIRPS
nodata value (-9999), which lie over the Atlantic and outside coverage.

The input data audit for this extent is in
[docs/data_audit.md](docs/data_audit.md). Regenerate the map with
`scripts/10_plot_study_extent.R` and the audit with `scripts/11_audit_inputs.R`.

---

## Research Questions

1. What are the historical rainfall patterns in the study area?
2. What are the major extreme rainfall events?
3. How do extreme rainfall events align with recorded flood events?
4. Which areas and populations may have experienced the greatest exposure to flooding?
5. What lessons does this provide for climate resilience and public health planning?

---

## Data Sources

| Category | Dataset | Source | Access |
|---|---|---|---|
| Rainfall | CHIRPS Monthly (~5 km) | UCSB CHG | Free download |
| Flood events | Global Active Archive of Large Flood Events | Dartmouth Flood Observatory | Free download |
| Flood extent | Global Surface Water | JRC / Google | Free download |
| Admin boundaries | GADM Level 0–3 | gadm.org | Free |
| Elevation | SRTM 30 m | NASA / USGS via elevatr | Free |
| Population | WorldPop 100 m (2020) | WorldPop / HDX | Free download |
| Health facilities | HOT OSM / HDX | Various | Free |

---

## Project Structure

```
freetown-secondary-data/
│
├── R/                  # Reusable functions and configuration
│   ├── config.R        # Study-area parameters (edit this to change city)
│   ├── derive_params.R # Derives bbox, centre, UTM zone from GADM
│   └── utils.R         # Shared helpers (download, validation)
│
├── data_raw/           # Unmodified source files — never edited by hand
│   ├── climate/        # CHIRPS rainfall rasters
│   ├── flood/          # Flood event tables and flood extent rasters
│   ├── boundaries/     # Admin boundary shapefiles
│   ├── elevation/      # SRTM DEM tiles
│   ├── population/     # WorldPop grids
│   └── health/         # Health facility point data
│
├── data_processed/     # Cleaned, cropped, and joined outputs from scripts
│   ├── climate/
│   ├── flood/
│   ├── boundaries/
│   └── population/
│
├── scripts/            # Numbered R scripts — run in order
│   ├── 00_setup.R                  # Load config, install packages, set paths
│   ├── 01_download_boundaries.R    # Admin boundaries + derive params
│   ├── 02_download_climate.R       # CHIRPS rainfall download
│   ├── 03_download_flood.R         # Flood event data
│   ├── 04_download_supporting.R    # Elevation, population, health facilities
│   ├── 05_process_climate.R        # Extract, clean, aggregate rainfall
│   ├── 06_process_flood.R          # Clean and geocode flood events
│   ├── 07_analysis_rainfall.R      # Time-series plots, extremes analysis
│   ├── 08_analysis_flood_exposure.R # Population exposure, maps
│   ├── 09_render_report.R          # Render the Quarto report
│   ├── 10_plot_study_extent.R      # Study extent map
│   ├── 11_audit_inputs.R           # Input data audit
│   └── 12_plot_health_floods.R     # Health facilities and flood map
│
├── outputs/
│   ├── figures/        # PNG/SVG plots
│   └── tables/         # CSV summary tables
│
├── maps/               # Static and interactive map outputs
│
├── reports/
│   └── freetown_rainfall_floods.qmd  # Main Quarto report
│
├── docs/
│   ├── benchmarks/README.md            # Sequential vs parallel clipping benchmark
│   ├── data_audit.md                   # Input data audit for the study box
│   ├── linux_r_geospatial_toolkit.md   # Linux and R geospatial reference
│   └── project_plan.md                 # Project plan and decisions log
│
├── run_pipeline.sh     # Optional one-command runner (Linux, WSL2, Git Bash)
├── run_pipeline.ps1    # Optional one-command runner (Windows PowerShell)
├── .gitignore
├── renv.lock           # Package snapshot for reproducibility
└── README.md           # This file
```

---

## How to Reproduce

### Prerequisites

- R >= 4.3
- Positron or RStudio
- Quarto CLI (for rendering the report)

### Steps

```r
# 1. Clone the repository
#    git clone https://github.com/YOUR_USERNAME/freetown-secondary-data.git

# 2. Open the project in Positron or RStudio

# 3. Restore the package environment
renv::restore()

# 4. (Optional) Edit R/config.R to change the study area

# 5. Run scripts in order
source("scripts/00_setup.R")
source("scripts/01_download_boundaries.R")
source("scripts/02_download_climate.R")
source("scripts/03_download_flood.R")
source("scripts/04_download_supporting.R")
source("scripts/05_process_climate.R")
source("scripts/06_process_flood.R")
source("scripts/07_analysis_rainfall.R")
source("scripts/08_analysis_flood_exposure.R")
source("scripts/10_plot_study_extent.R")   # study extent map
source("scripts/11_audit_inputs.R")        # input data audit
source("scripts/12_plot_health_floods.R")  # health facilities and flood map

# 6. Render the report to Markdown (readable on GitHub)
quarto::quarto_render("reports/freetown_rainfall_floods.qmd", output_format = "gfm")
```

### Optional: run the pipeline in one command

Two wrapper scripts run steps 5 and 6 above for you. Use the one that matches your system:

- `run_pipeline.sh` for Linux, WSL2 or Git Bash: `bash run_pipeline.sh`
- `run_pipeline.ps1` for Windows PowerShell: `powershell -ExecutionPolicy Bypass -File run_pipeline.ps1`

The `-ExecutionPolicy Bypass` option lets PowerShell run a local script that it would otherwise block.

Each script checks `data_raw/` and runs a download script (01 to 04) only when that stage's files are missing. It then runs the processing and analysis scripts (05 to 08 and 10 to 12), and renders the report (09).

The scripts do not install anything. Complete steps 1 to 3 above first (clone, open the project, restore packages), and make sure `Rscript` and `quarto` are on your PATH. The study settings at the top of each script (country code, place name and years) must match `R/config.R`. To download a stage again, delete its files from `data_raw/` and run the script again.

### Switching to a Different City

1. Edit `R/config.R` — change `iso3`, `adm_name`, and optionally
   `place_name`, `wet_season_months`, `flood_elev_m`
2. Delete `data_processed/derived_params.rds` (forces re-derivation)
3. Re-run scripts 01–08, then 10–12, in order

After running script 01, call `list_available_districts()` to see
valid administrative names for your chosen country.

---

## Key Outputs

- Rainfall time-series plots (annual, seasonal)
- Extreme rainfall event summaries
- Flood event catalogue
- Rainfall–flood comparison charts
- Maps of flood exposure
- Population exposure estimates
- Interactive Leaflet maps
- Quarto HTML report

---

## Package Stack

| Purpose | Package |
|---|---|
| Data manipulation | tidyverse, lubridate |
| Raster data | terra |
| Vector / spatial | sf |
| Maps (static) | tmap |
| Maps (interactive) | leaflet |
| Elevation download | elevatr |
| OSM data | HOT exports via curl |
| Reproducibility | renv |
| Reporting | quarto |

---

## Backend System

The pipeline is parameterised. Study-area settings sit in one file,
`R/config.R`, and the geographic values that depend on them are derived from
the downloaded boundary rather than typed in by hand.

Configuration sets the country code, admin level and name, place name, years,
wet-season months, the elevation threshold for the flood-prone mask, and the
JRC occurrence threshold.

Derivation happens in script 01. It downloads the GADM boundaries and calls
`derive_params()` in `R/derive_params.R`, which computes the bounding box,
centre point, UTM zone, JRC tile names and place name. The result is cached in
`data_processed/derived_params.rds`. Later scripts read the cache through
`load_or_derive_params()`, so GADM is not re-read on every run. After editing
`R/config.R`, delete the cache so the parameters are re-derived.

Shared setup is handled by `scripts/00_setup.R`, which every numbered script
sources. It loads the config and the helpers in `R/utils.R` (download with
retries, file validation) and defines the path constants. Package versions are
pinned in `renv.lock`.

Execution is sequential and runs in numeric order, with each script writing
files that later scripts read. Scripts 10 to 12 produce the study-extent map,
the input audit and the health-facility map. Parallel execution was benchmarked
on the CHIRPS clipping step (132 files) and gave no reliable gain with 2, 4 or
8 workers. Each file takes about 40 ms, so worker start-up and disk access
appear to outweigh the computation. The slowdown at 8 workers is consistent
with disk contention, though this was not tested directly. Parallel or HPC
execution is an open question to revisit if rasters or study extents grow
substantially. It is not part of the current pipeline.

The pipeline was developed and benchmarked on R 4.6.2 under Ubuntu 24.04 on
WSL2, with the project stored on a Windows NTFS drive. The disk-contention
explanation above refers to that file bridge, so timings may differ on a native
Linux machine, a Mac, or a different storage location.

Some elements still assume the Freetown case: the report narrative, the
flood-prone caption in script 12, and the default place name, which stays
`freetown` so that existing filenames still match.

## Documentation

- [Input data audit](docs/data_audit.md): checks on the boundaries, CHIRPS, flood, raster and health inputs for the derived study box
- [Project plan](docs/project_plan.md): phases, data checklist, known limitations and decisions log
- [Parallel clipping benchmark](docs/benchmarks/README.md): sequential versus parallel timings for CHIRPS clipping
- [Linux and R geospatial toolkit](docs/linux_r_geospatial_toolkit.md): command-line and R reference for newcomers to Linux and geographic analysis
- [Rendered report (Markdown)](reports/freetown_rainfall_floods.md): output of the Quarto report

---

## Licence

Code: MIT
Data: Governed by the licences of the respective upstream providers (see Data Sources table above).

---

## Acknowledgements

- CHIRPS data: Funk et al. (2015), *Scientific Data*
- Global Flood Archive: Dartmouth Flood Observatory, University of Colorado
- WorldPop: WorldPop (www.worldpop.org)
- GADM: Global Administrative Areas database
