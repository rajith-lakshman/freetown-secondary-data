# =============================================================
# 04_download_supporting.R
# Purpose : Download supporting spatial layers:
#             - SRTM elevation (30 m)
#             - WorldPop population grid (100 m, 2020)
#             - Health facilities (HOT OpenStreetMap export via HDX)
#
# All spatial extents and country codes are read from config
# and derived params — no hard-coded coordinates.
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(elevatr)   # SRTM/AWS Terrain Tiles download
library(sf)
library(terra)
library(dplyr)
library(curl)

iso3_lower <- tolower(config$iso3)
iso3_upper <- toupper(config$iso3)
place      <- params$place_name

message("--- Downloading supporting spatial layers ---")


# ----- 1. Elevation — SRTM 30 m via elevatr -----------------
# z = 10 → ~38 m resolution (good balance for urban flood work)

elev_file <- file.path(DIR_RAW_ELEVATION,
                       paste0("srtm_", place, "_z10.tif"))

if (!file.exists(elev_file)) {
  message("  Downloading SRTM elevation (z=10)...")

  centre_pt <- sf::st_sf(
    geometry = sf::st_sfc(
      sf::st_point(c(params$centre_lon, params$centre_lat)),
      crs = 4326
    )
  )

  elev_rast <- elevatr::get_elev_raster(
    locations = centre_pt,
    z         = 10,
    clip      = "bbox",
    expand    = 0.25
  )

  elev_terra <- terra::rast(elev_rast)

  study_ext <- terra::ext(
    params$bbox["xmin"], params$bbox["xmax"],
    params$bbox["ymin"], params$bbox["ymax"]
  )
  elev_clipped <- terra::crop(elev_terra, study_ext)

  terra::writeRaster(elev_clipped, elev_file, overwrite = TRUE,
                     gdal = c("COMPRESS=LZW"))
  message("  Saved: ", basename(elev_file))
  message("  Elevation range: ", round(terra::minmax(elev_clipped)[1], 1),
          " to ", round(terra::minmax(elev_clipped)[2], 1), " m")

} else {
  message("  Elevation file already exists — skipping.")
}


# ----- 2. WorldPop Population Grid --------------------------
# WorldPop provides gridded population estimates at 100 m.
# UN-adjusted constrained version for 2020.

worldpop_url <- paste0(
  "https://data.worldpop.org/GIS/Population/",
  "Global_2000_2020_Constrained/2020/BSGM/", iso3_upper, "/",
  iso3_lower, "_ppp_2020_UNadj_constrained.tif"
)
worldpop_dest <- file.path(DIR_RAW_POPULATION,
                           paste0(iso3_lower, "_worldpop_2020.tif"))

if (!file_is_valid(worldpop_dest)) {
  message("\n  Downloading WorldPop 2020 (", iso3_upper, ")...")
  tryCatch({
    safe_download(worldpop_url, worldpop_dest)
    message("  Saved: ", basename(worldpop_dest))
  }, error = function(e) {
    # Try the unconstrained version as fallback
    alt_url <- paste0(
      "https://data.worldpop.org/GIS/Population/",
      "Global_2000_2020/2020/", iso3_upper, "/",
      iso3_lower, "_ppp_2020_UNadj.tif"
    )
    message("  Primary URL failed, trying alternative...")
    tryCatch({
      safe_download(alt_url, worldpop_dest)
      message("  Saved (alternative): ", basename(worldpop_dest))
    }, error = function(e2) {
      message("  WorldPop download failed: ", conditionMessage(e2))
      message("  Manual download: https://hub.worldpop.org/geodata/listing?id=29")
    })
  })
} else {
  message("\n  WorldPop file already exists — skipping.")
}

# Clip WorldPop to study-area bbox
worldpop_clipped_path <- file.path(DIR_PROC_POPULATION,
                                   paste0("worldpop_", place, "_2020.tif"))

if (file_is_valid(worldpop_dest) && !file.exists(worldpop_clipped_path)) {
  message("  Clipping WorldPop to ", place, " extent...")
  wp <- terra::rast(worldpop_dest)
  study_ext <- terra::ext(
    params$bbox["xmin"], params$bbox["xmax"],
    params$bbox["ymin"], params$bbox["ymax"]
  )
  wp_clip <- terra::crop(wp, study_ext)
  terra::writeRaster(wp_clip, worldpop_clipped_path, overwrite = TRUE,
                     gdal = c("COMPRESS=LZW"))

  total_pop <- sum(terra::values(wp_clip), na.rm = TRUE)
  message("  Estimated population (WorldPop 2020): ",
          format(round(total_pop), big.mark = ","))
  message("  Saved: ", basename(worldpop_clipped_path))
}


# ----- 3. Health Facilities ---------------------------------
# HOT OpenStreetMap health facilities for the country, via HDX S3.

health_zip_url <- paste0(
  "https://production-raw-data-api.s3.amazonaws.com/ISO3/",
  iso3_upper, "/health_facilities/hotosm_", iso3_lower,
  "_health_facilities_osm_geojson.zip"
)
health_zip  <- file.path(DIR_RAW_HEALTH,
                         paste0("hotosm_", iso3_lower,
                                "_health_facilities_geojson.zip"))
health_dest <- file.path(DIR_RAW_HEALTH,
                         paste0(iso3_lower, "_health_facilities.geojson"))

health_missing <- !file_is_valid(health_dest)

if (health_missing) {
  message("\n  Downloading health facilities from HDX/HOT OSM...")
  tryCatch({
    curl::curl_download(health_zip_url, health_zip, quiet = FALSE)
    utils::unzip(health_zip, files = "health_facilities.geojson",
                 exdir = DIR_RAW_HEALTH, overwrite = TRUE)
    file.rename(file.path(DIR_RAW_HEALTH, "health_facilities.geojson"),
                health_dest)
    health_sf <- sf::st_read(health_dest, quiet = TRUE)
    message("  Saved: ", basename(health_dest),
            " (", nrow(health_sf), " facilities)")
  }, error = function(e) {
    message("  Health facility download failed: ", conditionMessage(e))
    message("  Alternative: https://healthsites.io/api/v2/facilities/?country=",
            iso3_upper)
    if (file.exists(health_dest)) file.remove(health_dest)
  })
} else {
  message("\n  Health facilities already downloaded — skipping.")
}

message("\n--- Supporting data download complete ---")
