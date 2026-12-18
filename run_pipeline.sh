#!/usr/bin/env bash
# =============================================================
# run_pipeline.sh
#
# Optional one-command runner for the whole pipeline (Linux,
# WSL2 or Git Bash). It does three things, in this order:
#
#   1. Download stage: runs scripts 01-04 only for the stages
#      whose files are missing from data_raw/.
#   2. Analysis stage: runs scripts 05-08 and 10-12.
#   3. Report: renders the Quarto report (script 09).
#
# It does NOT install R, restore packages or install Quarto.
# Do those first (see "How to Reproduce" in README.md).
#
# Usage, from the project folder:
#   bash run_pipeline.sh
#
# To download a stage again, delete its files from data_raw/.
#
# The study settings below must match R/config.R.
# =============================================================

set -e                      # stop at the first failing script
cd "$(dirname "$0")"        # run from the project folder

# Study settings (from R/config.R)
ISO3=sle                    # config$iso3
PLACE=freetown              # config$place_name
YEAR_START=2015             # config$year_start
YEAR_END=2025               # config$year_end

# Succeeds if any of the given files is missing or empty
any_missing() {
  for f in "$@"; do
    [ -s "$f" ] || return 0
  done
  return 1
}

echo "--- Download stage (only missing files are fetched) ---"

# 01: GADM boundaries (levels 0-3) and the study district
if any_missing data_raw/boundaries/${ISO3}_gadm_adm{0,1,2,3}.gpkg \
              data_raw/boundaries/${PLACE}_district.gpkg; then
  Rscript scripts/01_download_boundaries.R
else
  echo "01 boundaries: present, skipped"
fi

# 02: CHIRPS monthly rainfall, 12 files per year
expected=$(( (YEAR_END - YEAR_START + 1) * 12 ))
have=$(ls data_raw/climate/chirps-v2.0.*.tif 2>/dev/null | wc -l)
if [ "$have" -lt "$expected" ]; then
  Rscript scripts/02_download_climate.R
else
  echo "02 CHIRPS: $have of $expected files present, skipped"
fi

# 03: flood records (DFO archive and country extract).
# The JRC occurrence tile is not checked: its name depends on
# the study bounding box.
if any_missing data_raw/flood/Global_Flood_Records.gpkg \
              data_raw/flood/dfo_flood_${ISO3}.csv; then
  Rscript scripts/03_download_flood.R
else
  echo "03 flood: present, skipped"
fi

# 04: elevation, WorldPop population and health facilities
if any_missing data_raw/elevation/srtm_${PLACE}_z10.tif \
              data_raw/population/${ISO3}_worldpop_2020.tif \
              data_raw/health/${ISO3}_health_facilities.geojson; then
  Rscript scripts/04_download_supporting.R
else
  echo "04 supporting data: present, skipped"
fi

echo "--- Analysis stage ---"
for s in 05_process_climate 06_process_flood 07_analysis_rainfall \
         08_analysis_flood_exposure 10_plot_study_extent \
         11_audit_inputs 12_plot_health_floods; do
  Rscript "scripts/$s.R"
done

echo "--- Report ---"
Rscript scripts/09_render_report.R
echo "--- Pipeline complete ---"
