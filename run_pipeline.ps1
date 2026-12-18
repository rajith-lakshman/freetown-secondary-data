# =============================================================
# run_pipeline.ps1
#
# Optional one-command runner for the whole pipeline, for
# Windows PowerShell. It does the same three things, in the same
# order, as run_pipeline.sh:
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
#   powershell -ExecutionPolicy Bypass -File run_pipeline.ps1
#
# To download a stage again, delete its files from data_raw/.
#
# The study settings below must match R/config.R.
# =============================================================

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot      # run from the project folder

# Study settings (from R/config.R)
$Iso3      = "sle"              # config$iso3
$Place     = "freetown"         # config$place_name
$YearStart = 2015               # config$year_start
$YearEnd   = 2025               # config$year_end

# Runs one R script and stops the pipeline if it fails
function Invoke-RScript {
    param([string]$Script)
    Rscript "scripts/$Script"
    if ($LASTEXITCODE -ne 0) {
        throw "$Script failed with exit code $LASTEXITCODE"
    }
}

# True if any of the given files is missing or empty
function Test-AnyMissing {
    param([string[]]$Files)
    foreach ($f in $Files) {
        if (-not (Test-Path $f -PathType Leaf)) { return $true }
        if ((Get-Item $f).Length -eq 0) { return $true }
    }
    return $false
}

Write-Host "--- Download stage (only missing files are fetched) ---"

# 01: GADM boundaries (levels 0-3) and the study district
$boundaryFiles = @(
    "data_raw/boundaries/${Iso3}_gadm_adm0.gpkg"
    "data_raw/boundaries/${Iso3}_gadm_adm1.gpkg"
    "data_raw/boundaries/${Iso3}_gadm_adm2.gpkg"
    "data_raw/boundaries/${Iso3}_gadm_adm3.gpkg"
    "data_raw/boundaries/${Place}_district.gpkg"
)
if (Test-AnyMissing -Files $boundaryFiles) {
    Invoke-RScript "01_download_boundaries.R"
} else {
    Write-Host "01 boundaries: present, skipped"
}

# 02: CHIRPS monthly rainfall, 12 files per year
$expected = ($YearEnd - $YearStart + 1) * 12
$have = @(Get-ChildItem "data_raw/climate" -Filter "chirps-v2.0.*.tif" -ErrorAction SilentlyContinue).Count
if ($have -lt $expected) {
    Invoke-RScript "02_download_climate.R"
} else {
    Write-Host "02 CHIRPS: $have of $expected files present, skipped"
}

# 03: flood records (DFO archive and country extract).
# The JRC occurrence tile is not checked: its name depends on
# the study bounding box.
$floodFiles = @(
    "data_raw/flood/Global_Flood_Records.gpkg"
    "data_raw/flood/dfo_flood_${Iso3}.csv"
)
if (Test-AnyMissing -Files $floodFiles) {
    Invoke-RScript "03_download_flood.R"
} else {
    Write-Host "03 flood: present, skipped"
}

# 04: elevation, WorldPop population and health facilities
$supportFiles = @(
    "data_raw/elevation/srtm_${Place}_z10.tif"
    "data_raw/population/${Iso3}_worldpop_2020.tif"
    "data_raw/health/${Iso3}_health_facilities.geojson"
)
if (Test-AnyMissing -Files $supportFiles) {
    Invoke-RScript "04_download_supporting.R"
} else {
    Write-Host "04 supporting data: present, skipped"
}

Write-Host "--- Analysis stage ---"
$analysisScripts = @(
    "05_process_climate.R"
    "06_process_flood.R"
    "07_analysis_rainfall.R"
    "08_analysis_flood_exposure.R"
    "10_plot_study_extent.R"
    "11_audit_inputs.R"
    "12_plot_health_floods.R"
)
foreach ($s in $analysisScripts) {
    Invoke-RScript $s
}

Write-Host "--- Report ---"
Invoke-RScript "09_render_report.R"
Write-Host "--- Pipeline complete ---"
