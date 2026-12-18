# =============================================================
# 02_download_climate.R
# Purpose : Download historical monthly rainfall data using
#           CHIRPS (Climate Hazards Group InfraRed Precipitation
#           with Station data).
#
# Why CHIRPS?
#   - Free, no API key needed
#   - Daily data from 1981 to near-present (~6-month lag)
#   - ~5.5 km spatial resolution
#   - Peer-reviewed and widely used in Africa / humanitarian work
#
#
# CHIRPS data source:
#   https://data.chc.ucsb.edu/products/CHIRPS-2.0/
#
# Outputs (saved to data_raw/climate/ and data_processed/climate/):
#   - chirps-v2.0.YYYY.MM.tif         : Africa monthly rasters
#   - chirps-v2.0.YYYY.MM_{place}.tif : Clipped to study bbox
#   - chirps_monthly_{place}_point.csv : Point time series
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(terra)
library(sf)
library(dplyr)
library(lubridate)
library(glue)
library(curl)
library(fs)

message("--- Downloading CHIRPS daily rainfall data ---")


# ----- 1. CHIRPS Monthly — Africa tiles at 0.05 degrees -------
# Monthly CHIRPS (one raster per month, value = monthly total mm):
CHIRPS_MONTHLY_BASE <- "https://data.chc.ucsb.edu/products/CHIRPS/v2.0/africa_monthly/tifs"

message(glue("  Downloading CHIRPS monthly totals ({YEAR_START}–{YEAR_END})..."))
message("  This may take several minutes on first run.")

years  <- YEAR_START:YEAR_END
months <- sprintf("%02d", 1:12)

# Track files downloaded / skipped
downloaded <- 0L
skipped    <- 0L
failed     <- 0L

for (yr in years) {
  for (mo in months) {

    fname <- glue("chirps-v2.0.{yr}.{mo}.tif.gz")
    url   <- glue("{CHIRPS_MONTHLY_BASE}/{fname}")
    dest  <- file.path(DIR_RAW_CLIMATE, fname)

    # Skip if already downloaded (compressed or decompressed)
    if (file.exists(dest) || file.exists(gsub("\\.gz$", "", dest))) {
      skipped <- skipped + 1L
      next
    }

    result <- safe_download(url, dest)

    if (!is.null(result)) {
      downloaded <- downloaded + 1L
      gunzip_safe(dest)
    } else {
      failed <- failed + 1L
    }
  }
}

message(glue("  Monthly CHIRPS: {downloaded} downloaded, {skipped} skipped, {failed} failed"))


# ----- 2. Clip CHIRPS to study-area bounding box ---------------
# Clipping reduces file sizes dramatically and speeds up all
# subsequent processing steps.

message("\n  Clipping CHIRPS monthly rasters to ",
        params$place_name, " bbox...")

study_ext <- terra::ext(
  params$bbox["xmin"], params$bbox["xmax"],
  params$bbox["ymin"], params$bbox["ymax"]
)

# Find all decompressed monthly CHIRPS tifs
monthly_files <- fs::dir_ls(DIR_RAW_CLIMATE, glob = "*.tif")
# Exclude any already-clipped files
place_suffix <- paste0("_", params$place_name)
monthly_files <- monthly_files[!grepl(place_suffix, monthly_files, fixed = TRUE)]
# Keep only files inside the chosen study period
file_years <- as.integer(sub(".*chirps-v2\\.0\\.(\\d{4})\\..*", "\\1",
                             basename(monthly_files)))
monthly_files <- monthly_files[file_years %in% (YEAR_START:YEAR_END)]

if (length(monthly_files) == 0) {
  message("  No .tif files found yet — run download section first.")
} else {
  message("  Found ", length(monthly_files), " monthly rasters to clip.")

  for (tif in monthly_files) {

    out_name <- gsub("\\.tif$",
                     paste0(place_suffix, ".tif"),
                     basename(tif))
    out_path <- file.path(DIR_PROC_CLIMATE, out_name)

    if (file.exists(out_path)) next

    r <- terra::rast(tif)
    r_clipped <- terra::crop(r, study_ext)

    terra::writeRaster(r_clipped, out_path,
                       overwrite = TRUE,
                       gdal = c("COMPRESS=LZW"))
  }

  message("  Clipping complete. Files saved to: ", DIR_PROC_CLIMATE)
}


# ----- 3. Build a pixel-level time series -------------------
# Extract the CHIRPS value at the study-area centre point
centre_point <- data.frame(lon = params$centre_lon,
                           lat = params$centre_lat)
centre_pt_sf <- sf::st_as_sf(centre_point,
                              coords = c("lon", "lat"),
                              crs = 4326)

clipped_glob <- paste0("*", place_suffix, ".tif")
clipped_files <- fs::dir_ls(DIR_PROC_CLIMATE, glob = clipped_glob)

if (length(clipped_files) > 0) {

  message("\n  Extracting point time series at ",
          params$place_name, " centre...")

  clipped_files <- sort(clipped_files)

  ts_records <- purrr::map_dfr(clipped_files, function(f) {

    matches <- regmatches(basename(f),
                          regexpr("\\d{4}\\.\\d{2}", basename(f)))
    if (length(matches) == 0) return(NULL)

    yr_mo <- strsplit(matches, "\\.")[[1]]
    date  <- lubridate::make_date(as.integer(yr_mo[1]),
                                  as.integer(yr_mo[2]), 1L)

    if (!file.exists(f)) {
      stop("Clipped raster not found (check DIR_PROC_CLIMATE is absolute): ", f)
    }
    r   <- terra::rast(f)
    val <- terra::extract(r, terra::vect(centre_pt_sf))

    data.frame(
      date        = date,
      year        = lubridate::year(date),
      month       = lubridate::month(date),
      month_label = lubridate::month(date, label = TRUE, abbr = TRUE),
      rainfall_mm = as.numeric(val[1, 2])
    )
  })

  ts_out <- file.path(DIR_PROC_CLIMATE,
                      paste0("chirps_monthly_", params$place_name, "_point.csv"))
  readr::write_csv(ts_records, ts_out)
  message("  Time series saved: ", basename(ts_out),
          " (", nrow(ts_records), " months)")

} else {
  message("  No clipped files found — skipping time series extraction.")
}



message("\n--- Climate download script complete ---")
message("Next step: run scripts/05_process_climate.R")
