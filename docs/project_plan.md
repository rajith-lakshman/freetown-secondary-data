# Project Plan: Freetown Rainfall & Flood Analysis

## Overview

This document is the living project plan. Update it as work progresses. For an overview of the project, see the [project README](../README.md).

---

## Research Questions

| # | Question | Status |
|---|---|---|
| 1 | What are the historical rainfall patterns in Freetown? | In progress |
| 2 | What are the major extreme rainfall events? | In progress |
| 3 | How do extreme rainfall events align with flood events? | Planned |
| 4 | Which areas and populations experienced greatest flood exposure? | Planned |
| 5 | What lessons for climate resilience and public health? | Planned |

---

## Work Phases

### Phase 1 — Project Setup (Complete when: all scripts 00–04 run successfully)

- [x] Create folder structure
- [x] Write 00_setup.R (paths, packages, constants)
- [ ] Run renv::init() and renv::snapshot()
- [ ] Initialise Git repository (`git init`)
- [ ] Create first commit
- [ ] Download admin boundaries (script 01)
- [ ] Download CHIRPS data (script 02)
- [ ] Download flood event data (script 03)
- [ ] Download supporting layers (script 04)
- [ ] Register for EM-DAT account (free, for disaster database)

### Phase 2 — Data Processing (Complete when: all processed files exist)

- [ ] Run script 05: process and explore CHIRPS data
- [ ] Run script 06: process and clean flood event data
- [ ] Review outputs — check for missing data, anomalies

### Phase 3 — Analysis

- [ ] Run script 07: rainfall trend and extreme analysis
- [ ] Run script 08: flood exposure mapping
- [ ] Review all figures in outputs/figures/
- [ ] Review interactive map in maps/

### Phase 4 — Reporting

- [ ] Complete Quarto report (fill in findings, interpretation)
- [ ] Run script 09 to render report
- [ ] Review rendered HTML

### Phase 5 — GitHub Publication

- [ ] Finalise README.md
- [ ] Check .gitignore excludes data_raw/ and data_processed/
- [ ] Add licence file (MIT for code)
- [ ] Push to GitHub
- [ ] Consider GitHub Pages for the HTML report

---

## Data Download Checklist

| Dataset | Script | Downloaded | Notes |
|---|---|---|---|
| GADM boundaries (SLE) | 01 | [ ] | Via geodata package |
| CHIRPS monthly (2015–2025) | 02 | [ ] | 132 files, ~0.6 GB compressed |
| DFO flood archive | 03 | [ ] | Excel file |
| EM-DAT SLE floods | Manual | [ ] | Needs registration |
| JRC Global Surface Water | 03 | [ ] | 1 tile ~200 MB |
| SRTM elevation | 04 | [ ] | Via elevatr |
| WorldPop 2020 (SLE) | 04 | [ ] | ~15 MB |
| Health facilities | 04 | [ ] | Via HDX |

---

## Known Data Limitations

1. **CHIRPS resolution**: ~5.5 km — misses sub-district orographic variation
2. **DFO archive**: Media-based, may miss small events
3. **JRC GSW**: Based on Landsat (30 m), 16-day repeat cycle; misses short floods
4. **WorldPop 2020**: Pre-census estimates; post-2017 displacement not captured

---

## Package Dependencies

See `renv.lock` for exact versions. Key packages:

```
tidyverse  >= 2.0
lubridate  >= 1.9
sf         >= 1.0
terra      >= 1.7
geodata    >= 0.5
elevatr    >= 0.4
osmdata    >= 0.2
tmap       >= 4.0
leaflet    >= 2.2
quarto     >= 1.4
renv       >= 1.0
```

---

## Decisions Log

| Date | Decision | Rationale |
|---|---|---|
| 2026-12 | Use CHIRPS as the primary rainfall dataset | No API key required; daily data; Africa-specific product |
| 2026-12 | Use hydrological year (May–Apr) | Keeps wet season in one "year" for analysis |
| 2026-12 | GeoPackage (.gpkg) for vector files | Single file, supports large datasets, open standard |
| 2026-12 | LZW compression for rasters | ~50% size reduction, lossless, widely supported |
| 2026-12 | Remove settlement-level overlay (08b) | CHIRPS ~5 km resolution cannot support sub-city comparisons; pipeline targets city level and above |
| 2026-12 | Introduce R/config.R + derive_params() | Single config file enables switching study area; bbox, centre, UTM zone derived from GADM |
| 2026-12 | Study extent = bounding box of the district boundary (derived) | Replaces the hand-set Freetown box. The derived box is covered by four 0.05 degree CHIRPS cells, so rainfall is effectively single-cell. Earlier clips are kept in data_processed/handset_backup/ |
| 2026-12 | Remove OSM roads layer | Downloaded and clipped but not used by any analysis script; the only consumer was the archived settlement analysis (08b) |
| 2026-12 | Mask sea from the flood-prone mask | Low elevation over the Atlantic is not flood exposure. Mask restricted to the national boundary; exposure fell from 38.1% to 33.3% |
| 2026-12 | Keep health facilities and map them against flood exposure | Used for display and, through scripts/12, for a count of facilities on flood-prone land |
| 2026-12 | Keep sequential execution as default | Benchmark (docs/benchmarks/): CHIRPS clipping with 2, 4 or 8 workers was no faster than sequential (best 1.09x at 4 workers; 0.63x at 8). Details in docs/benchmarks/README.md |

---

## Future Extensions

- [ ] Add daily CHIRPS data for precise CWD/CDD calculations
- [ ] Add MODIS NDVI to assess vegetation change
- [ ] Link to cholera or malaria incidence data (HDX/WHO)
- [ ] Build a Shiny app for interactive exploration
- [ ] Migrate workflow to WSL2 (see docs/linux_r_geospatial_toolkit.md)
- [ ] Dockerise the environment
- [ ] Submit as a Quarto blog post to Posit Connect Cloud
