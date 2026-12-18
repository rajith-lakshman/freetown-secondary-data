# =============================================================
# 01_download_boundaries.R
# Purpose : Download administrative boundary data via GADM
#           and extract the study-area district.
#
# Data source : GADM (gadm.org) via the {geodata} package.
#
# Outputs (saved to data_raw/boundaries/):
#   - {iso3}_gadm_adm0.gpkg  : Country outline
#   - {iso3}_gadm_adm1.gpkg  : Provinces
#   - {iso3}_gadm_adm2.gpkg  : Districts
#   - {iso3}_gadm_adm3.gpkg  : Chiefdoms / communes
#   - {place_name}_district.gpkg : Study-area polygon
#   - data_processed/derived_params.rds : Cached derived params
# =============================================================

# Load shared setup (paths, config, utils)
source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))

library(geodata)   # GADM download
library(sf)        # Read/write spatial vector data
library(dplyr)     # Data manipulation

iso3_lower <- tolower(config$iso3)

message("--- Downloading administrative boundaries for ",
        config$iso3, " ---")


# ----- 1. GADM boundaries via geodata -----------------------
# geodata::gadm() returns a SpatVector (terra format).
# We convert to sf for easier manipulation with tidyverse tools.
# level 0 = country, 1 = province, 2 = district, 3 = chiefdom

for (level in 0:3) {

  out_file <- file.path(DIR_RAW_BOUNDARIES,
                        paste0(iso3_lower, "_gadm_adm", level, ".gpkg"))

  # Skip download if file already exists (saves bandwidth on re-runs)
  if (file.exists(out_file)) {
    message("  Level ", level, " already exists — skipping download.")
    next
  }

  message("  Downloading GADM level ", level, " ...")

  # geodata downloads and caches internally; we re-save to our folder
  gadm_spatvect <- geodata::gadm(
    country = config$iso3,
    level   = level,
    path    = DIR_RAW_BOUNDARIES
  )

  # Convert from terra SpatVector to sf object
  gadm_sf <- sf::st_as_sf(gadm_spatvect)

  # Save as GeoPackage
  sf::st_write(gadm_sf, out_file, delete_dsn = TRUE, quiet = TRUE)
  message("  Saved: ", basename(out_file),
          " (", nrow(gadm_sf), " features)")
}


# ----- 2. Derive geographic parameters ---------------------
# Now that GADM is on disk, derive bbox, centre, UTM zone, etc.
# and cache as RDS for subsequent scripts.

params <- derive_params(config, DIR_RAW_BOUNDARIES)
saveRDS(params, file.path(DIR_PROCESSED, "derived_params.rds"))
message("  Cached derived params to: data_processed/derived_params.rds")


# ----- 3. List available district names ---------------------
# Useful when switching to a new country
list_available_districts(config$iso3, config$adm_level, DIR_RAW_BOUNDARIES)


# ----- 4. Extract study-area district -----------------------
# Filter the GADM level to the configured admin name and save
# as a standalone file for use in cropping rasters later.

name_col <- paste0("NAME_", config$adm_level)
adm_file <- file.path(DIR_RAW_BOUNDARIES,
                      paste0(iso3_lower, "_gadm_adm",
                             config$adm_level, ".gpkg"))

if (file.exists(adm_file)) {

  adm_sf <- sf::st_read(adm_file, quiet = TRUE)

  # Filter to configured study area
  study_district <- adm_sf |>
    dplyr::filter(grepl(config$adm_name, .data[[name_col]],
                        ignore.case = TRUE))

  if (nrow(study_district) == 0) {
    warning("No match for '", config$adm_name,
            "' in column ", name_col, ". Check config$adm_name.")
  } else {
    out_district <- file.path(DIR_RAW_BOUNDARIES,
                              paste0(params$place_name, "_district.gpkg"))
    sf::st_write(study_district, out_district,
                 delete_dsn = TRUE, quiet = TRUE)
    message("  Saved study-area boundary: ", basename(out_district))
  }

} else {
  message("  GADM level ", config$adm_level,
          " file not found — skipping district extraction.")
}


# ----- 5. Quick visual check --------------------------------
# Plot the country with the study area highlighted

adm0_file <- file.path(DIR_RAW_BOUNDARIES,
                       paste0(iso3_lower, "_gadm_adm0.gpkg"))
adm2_file <- file.path(DIR_RAW_BOUNDARIES,
                       paste0(iso3_lower, "_gadm_adm2.gpkg"))

if (file.exists(adm0_file) && file.exists(adm2_file)) {

  country_sf   <- sf::st_read(adm0_file, quiet = TRUE)
  districts_sf <- sf::st_read(adm2_file, quiet = TRUE)

  plot(sf::st_geometry(districts_sf),
       main = paste(params$country_name, "— boundary check"),
       col  = "lightyellow",
       border = "grey50")

  if (exists("study_district") && nrow(study_district) > 0) {
    plot(sf::st_geometry(study_district),
         col = "tomato", border = "darkred", add = TRUE)
    legend("bottomleft", legend = config$adm_name,
           fill = "tomato", border = "darkred", bty = "n")
  }
}

message("\n--- Boundary download complete ---")
