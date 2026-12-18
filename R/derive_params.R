# =============================================================
# R/derive_params.R
# Purpose : Derive geographic parameters from config + GADM.
#           Called by script 01 after downloading boundaries,
#           then cached as RDS for subsequent scripts.
# =============================================================


#' Derive geographic parameters from config and downloaded GADM
#'
#' Reads the GADM boundary files, filters to the study area,
#' and computes bbox, centre, UTM zone, and JRC GSW tile names.
#'
#' @param config         List. The user config from R/config.R.
#' @param boundaries_dir Character. Path to data_raw/boundaries/.
#' @return Named list of derived parameters.
derive_params <- function(config, boundaries_dir) {

  if (!requireNamespace("sf", quietly = TRUE)) {
    stop("Package 'sf' is required.")
  }

  iso3_lower <- tolower(config$iso3)

  # --- Load GADM boundaries ---
  adm0_file <- file.path(boundaries_dir,
                          paste0(iso3_lower, "_gadm_adm0.gpkg"))
  adm_file  <- file.path(boundaries_dir,
                          paste0(iso3_lower, "_gadm_adm",
                                 config$adm_level, ".gpkg"))

  if (!file.exists(adm0_file)) {
    stop("GADM level 0 not found at: ", adm0_file,
         "\nRun scripts/01_download_boundaries.R first.")
  }
  if (!file.exists(adm_file)) {
    stop("GADM level ", config$adm_level, " not found at: ", adm_file,
         "\nRun scripts/01_download_boundaries.R first.")
  }

  adm0 <- sf::st_read(adm0_file, quiet = TRUE)
  adm  <- sf::st_read(adm_file, quiet = TRUE)

  # --- Filter to study area ---
  name_col <- paste0("NAME_", config$adm_level)
  if (!name_col %in% names(adm)) {
    stop("Column '", name_col, "' not found in GADM level ",
         config$adm_level,
         ". Available columns: ", paste(names(adm), collapse = ", "))
  }

  study_area <- adm[grepl(config$adm_name, adm[[name_col]],
                           ignore.case = TRUE), ]
  if (nrow(study_area) == 0) {
    stop("No match for '", config$adm_name, "' in column ", name_col,
         ".\nUse list_available_districts() to see valid names.")
  }

  # --- Bounding boxes ---
  bbox         <- as.numeric(sf::st_bbox(study_area))
  names(bbox)  <- c("xmin", "ymin", "xmax", "ymax")

  country_bbox        <- as.numeric(sf::st_bbox(adm0))
  names(country_bbox) <- c("xmin", "ymin", "xmax", "ymax")

  # --- Centre point ---
  centroid   <- sf::st_coordinates(
    sf::st_centroid(sf::st_union(study_area))
  )
  centre_lon <- as.numeric(centroid[1, "X"])
  centre_lat <- as.numeric(centroid[1, "Y"])

  # --- Country name (from GADM level 0) ---
  country_name <- if ("COUNTRY" %in% names(adm0)) {
    adm0$COUNTRY[1]
  } else if ("NAME_0" %in% names(adm0)) {
    adm0$NAME_0[1]
  } else {
    config$iso3
  }

  # --- UTM EPSG code ---
  utm_zone <- floor((centre_lon + 180) / 6) + 1
  utm_epsg <- if (centre_lat >= 0) {
    32600 + utm_zone
  } else {
    32700 + utm_zone
  }

  # --- Place name (for filenames and plot titles) ---
  place_name <- if (!is.null(config$place_name)) {
    config$place_name
  } else {
    tolower(gsub("[^a-zA-Z0-9]+", "_", config$adm_name))
  }

  # --- JRC Global Surface Water tile(s) ---
  gsw_tiles <- compute_gsw_tiles(bbox)

  # --- Assemble output ---
  params <- list(
    place_name   = place_name,
    country_name = country_name,
    bbox         = bbox,
    country_bbox = country_bbox,
    centre_lon   = centre_lon,
    centre_lat   = centre_lat,
    utm_epsg     = utm_epsg,
    gsw_tiles    = gsw_tiles
  )

  message("  Derived parameters for '", config$adm_name, "':")
  message("    place_name : ", place_name)
  message("    bbox       : ",
          paste(round(bbox, 3), collapse = ", "))
  message("    centre     : ",
          round(centre_lon, 4), ", ", round(centre_lat, 4))
  message("    UTM EPSG   : ", utm_epsg)
  message("    GSW tiles  : ", paste(gsw_tiles, collapse = ", "))

  params
}


#' Compute JRC Global Surface Water tile name(s) for a bounding box
#'
#' The JRC GSW dataset uses a regular 10-degree tile grid.
#' Tile names follow the pattern:
#'   occurrence_{lon}W/E_{lat}N/Sv1_4_2021.tif
#'
#' @param bbox Numeric vector c(xmin, ymin, xmax, ymax).
#' @return Character vector of tile filenames.
compute_gsw_tiles <- function(bbox) {
  # Western edges of tiles covering the bbox
  lon_starts <- seq(floor(bbox["xmin"] / 10) * 10,
                    floor(bbox["xmax"] / 10) * 10,
                    by = 10)
  # Northern edges of tiles covering the bbox
  lat_starts <- seq(ceiling(bbox["ymin"] / 10) * 10,
                    ceiling(bbox["ymax"] / 10) * 10,
                    by = 10)

  tiles <- character()
  for (lon in lon_starts) {
    for (lat in lat_starts) {
      lon_label <- if (lon < 0) paste0(abs(lon), "W") else paste0(lon, "E")
      lat_label <- if (lat < 0) paste0(abs(lat), "S") else paste0(lat, "N")
      tiles <- c(tiles,
                 paste0("occurrence_", lon_label, "_",
                        lat_label, "v1_4_2021.tif"))
    }
  }
  tiles
}


#' List available district/admin names from downloaded GADM data
#'
#' Useful when switching to a new country — shows what values
#' config$adm_name can take.
#'
#' @param iso3            Character. ISO3 country code.
#' @param level           Integer. GADM admin level.
#' @param boundaries_dir  Character. Path to boundaries directory.
#' @return Invisible character vector of names (also printed).
list_available_districts <- function(iso3, level, boundaries_dir) {
  f <- file.path(boundaries_dir,
                 paste0(tolower(iso3), "_gadm_adm", level, ".gpkg"))
  if (!file.exists(f)) {
    message("GADM level ", level, " not yet downloaded for ", iso3, ".")
    return(invisible(character()))
  }
  adm <- sf::st_read(f, quiet = TRUE)
  name_col <- paste0("NAME_", level)
  nms <- sort(unique(adm[[name_col]]))
  message("Available names at level ", level, " for ", iso3, ":")
  for (nm in nms) message("  - ", nm)
  invisible(nms)
}


#' Load cached derived params or re-derive from GADM
#'
#' Scripts 02+ call this to get params without re-reading GADM
#' every time (unless the cache is missing).
#'
#' @param config          List. User config.
#' @param boundaries_dir  Character. Path to data_raw/boundaries/.
#' @param cache_dir       Character. Path to data_processed/.
#' @return Named list of derived parameters.
load_or_derive_params <- function(config, boundaries_dir, cache_dir) {
  rds_path <- file.path(cache_dir, "derived_params.rds")
  if (file.exists(rds_path)) {
    params <- readRDS(rds_path)
    message("  Loaded cached params for '", params$place_name, "'")
    params
  } else {
    message("  No cached params found — deriving from GADM...")
    params <- derive_params(config, boundaries_dir)
    saveRDS(params, rds_path)
    message("  Cached params saved to: ", rds_path)
    params
  }
}
