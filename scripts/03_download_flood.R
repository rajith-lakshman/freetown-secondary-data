# =============================================================
# 03_download_flood.R
# Purpose : Download flood event data for the study area.
#
# Data sources used (all free and open):
#
#  1. Dartmouth Flood Observatory (DFO) Global Active Archive
#     URL: https://floodobservatory.colorado.edu/
#     Format: GeoPackage event catalogue (global, 1985–2023)
#
#  2. EM-DAT (CRED) — International Disaster Database
#     URL: https://www.emdat.be/
#     Note: Free for research but requires registration.
#
#  3. JRC Global Surface Water (flood extent proxy)
#     URL: https://global-surface-water.appspot.com/download
#
# Outputs (saved to data_raw/flood/):
#   - Global_Flood_Records.gpkg        : Full DFO global archive
#   - dfo_flood_{iso3_lower}.csv       : Filtered to country
#   - dfo_flood_{iso3_lower}.gpkg      : Spatial version
#   - occurrence_*v1_4_2021.tif        : JRC GSW tile(s)
#   - emdat_instructions.txt           : How to get EM-DAT manually
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(readr)
library(dplyr)
library(lubridate)
library(sf)
library(curl)

iso3_lower <- tolower(config$iso3)

message("--- Downloading flood event data ---")


# ----- 1. Dartmouth Flood Observatory (DFO) Archive ---------
# The DFO has tracked major floods globally since 1985.
# Since 2026 the archive is distributed via Zenodo as a
# GeoPackage (Global_Flood_Records.gpkg, CC0 licence).

dfo_url  <- "https://zenodo.org/api/records/19288171/files/Global_Flood_Records.gpkg/content"
dfo_dest <- file.path(DIR_RAW_FLOOD, "Global_Flood_Records.gpkg")

if (!file_is_valid(dfo_dest)) {
  message("  Downloading DFO global flood archive...")
  safe_download(dfo_url, dfo_dest)
} else {
  message("  DFO archive already downloaded — skipping.")
}

# Read and filter to study country
if (file_is_valid(dfo_dest)) {
  dfo_global <- sf::st_read(dfo_dest, quiet = TRUE)

  message("\n  DFO global archive: ", nrow(dfo_global),
          " events, columns: ", paste(names(dfo_global), collapse = ", "))

  # ----- 2. Filter to country, normalise columns --------
  sle_sf <- dfo_global |>
    dplyr::filter(grepl(params$country_name, Country, ignore.case = TRUE))

  message("  ", params$country_name, " flood events: ", nrow(sle_sf))

  # Centroid of each event footprint
  centroids <- sf::st_centroid(sle_sf)

  sle_events <- sle_sf |>
    sf::st_drop_geometry() |>
    dplyr::mutate(
      lon = sf::st_coordinates(centroids)[, "X"],
      lat = sf::st_coordinates(centroids)[, "Y"]
    ) |>
    dplyr::rename(
      report_number      = ReportNumber,
      glide_number       = GlideNumber,
      country            = Country,
      subdivision_name   = SubdivisionName,
      area_km2           = Area,
      date_start         = BeginDate,
      date_end           = EndDate,
      duration_days      = Duration,
      reporting_source   = Source,
      deaths             = NumberOfFatalities,
      displaced          = NumberOfDisplaced,
      main_cause         = MainCause,
      severity           = Severity,
      flood_impact_index = FloodImpactIndex
    ) |>
    dplyr::select(report_number, glide_number, country, subdivision_name,
                  area_km2, date_start, date_end, duration_days,
                  reporting_source, deaths, displaced, main_cause,
                  severity, flood_impact_index, lon, lat)

  # Save filtered version
  dfo_csv_path <- file.path(DIR_RAW_FLOOD,
                            paste0("dfo_flood_", iso3_lower, ".csv"))
  readr::write_csv(sle_events, dfo_csv_path)
  message("  Saved: ", basename(dfo_csv_path))

  if (nrow(sle_events) > 0) {
    message("\n  ", params$country_name, " flood events preview:")
    print(dplyr::select(sle_events, date_start, deaths, displaced,
                        main_cause, lon, lat))
  }

} else {
  message("  DFO file not found. Check URL or network connection.")
  message("  You can manually download from:")
  message("  https://doi.org/10.5281/zenodo.19288170")
}


# ----- 3. Save country event footprints --------------------
if (exists("sle_sf") && nrow(sle_sf) > 0) {
  sle_sf_out <- sle_sf |>
    dplyr::mutate(lon = sle_events$lon, lat = sle_events$lat)

  sf::st_write(sle_sf_out,
               file.path(DIR_RAW_FLOOD,
                         paste0("dfo_flood_", iso3_lower, ".gpkg")),
               delete_dsn = TRUE, quiet = TRUE)
  message("  Saved spatial flood events: dfo_flood_", iso3_lower, ".gpkg")
}


# ----- 4. EM-DAT — Manual download instructions ------------

emdat_instructions <- glue::glue("
=== EM-DAT Manual Download Instructions ===

EM-DAT (The International Disaster Database) is maintained by CRED
at the University of Louvain. It is free for research use but requires
registration.

Steps:
  1. Register at: https://www.emdat.be/
  2. Log in and navigate to 'Database' -> 'Public EM-DAT'
  3. Filter:
       Disaster Type = Flood
       Country = {params$country_name}
       Date Range = 1980-2023
  4. Click 'Download' -> export as Excel or CSV
  5. Save the file to: data_raw/flood/emdat_{iso3_lower}_floods.xlsx
  6. Script 06_process_flood.R will read and process this file.

Key columns to expect:
  - 'Dis No' : Disaster ID
  - 'Start Year/Month/Day'
  - 'End Year/Month/Day'
  - 'Total Deaths'
  - 'No Affected'
  - 'Total Damage (USD)'
  - 'Disaster Subtype' (flash flood, riverine flood, etc.)
")

writeLines(emdat_instructions,
           file.path(DIR_RAW_FLOOD,
                     paste0("emdat_", iso3_lower, "_instructions.txt")))
message("\n  EM-DAT instructions saved.")


# ----- 5. JRC Global Surface Water tiles -------------------
# The JRC Global Surface Water dataset shows where water has
# been observed by Landsat since 1984. The 'occurrence' layer
# shows % of time a pixel was water-covered.
# Tile(s) are computed automatically from the study-area bbox.

gsw_base_url <- paste0(
  "https://storage.googleapis.com/global-surface-water/",
  "downloads2021/occurrence/"
)

for (gsw_tile in params$gsw_tiles) {
  gsw_dest <- file.path(DIR_RAW_FLOOD, gsw_tile)

  if (!file_is_valid(gsw_dest)) {
    message("\n  Downloading JRC GSW tile: ", gsw_tile, "...")
    tryCatch({
      safe_download(paste0(gsw_base_url, gsw_tile), gsw_dest)
      message("  Saved: ", gsw_tile)
    }, error = function(e) {
      message("  GSW download failed: ", conditionMessage(e))
      message("  Manual download: https://global-surface-water.appspot.com/download")
    })
  } else {
    message("\n  JRC GSW tile already exists: ", gsw_tile, " — skipping.")
  }
}

message("\n--- Flood data download complete ---")
message("Next: Manually download EM-DAT data per instructions above,")
message("then run scripts/06_process_flood.R")
