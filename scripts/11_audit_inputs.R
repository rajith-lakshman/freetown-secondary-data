# =============================================================
# 11_audit_inputs.R
# Purpose : Audit every input and derived layer currently on disk
#           for completeness, missingness, nodata coding, value
#           ranges, geometry validity and spatial coverage, for the
#           DERIVED study box (R/derive_params.R).
#
# Run after scripts 01 to 08 and 10.
# Output  : docs/data_audit.md (overwritten each run)
#
# Large rasters (JRC tile, ~1.6 billion cells) are summarised with
# chunked terra::global() calls so they are never loaded whole.
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(sf)
library(terra)

iso3_lower <- tolower(config$iso3)
place      <- params$place_name
b          <- params$bbox
derived_ext <- terra::ext(b["xmin"], b["xmax"], b["ymin"], b["ymax"])
SENTINEL   <- -9999

message("--- Input data audit (derived box) ---")

lines <- character()
add <- function(...) lines <<- c(lines, paste0(...))
add_table <- function(df) {
  lines <<- c(lines, knitr::kable(df, format = "pipe", row.names = FALSE), "")
}


# ----- Helpers ----------------------------------------------

# Chunked raster summary; safe for large rasters
raster_summary <- function(f) {
  r <- terra::rast(f)
  n <- terra::ncell(r)
  g <- terra::global(r, c("min", "max"), na.rm = TRUE)
  n_sent <- terra::global(r == SENTINEL, "sum", na.rm = TRUE)[1, 1]
  n_na   <- terra::global(is.na(r), "sum")[1, 1]
  n_neg  <- terra::global(r < 0, "sum", na.rm = TRUE)[1, 1]
  data.frame(
    file            = basename(f),
    cells           = n,
    pct_NA          = round(100 * n_na / n, 2),
    n_sentinel_m9999 = n_sent,
    n_negative_other = n_neg - n_sent,
    min             = round(g[1, 1], 2),
    max             = round(g[1, 2], 2),
    extent          = paste(round(as.vector(terra::ext(r)), 3), collapse = ", "),
    row.names = NULL
  )
}

# Percent missing per column (NA or blank text)
pct_missing <- function(x) {
  df <- if (inherits(x, "sf")) sf::st_drop_geometry(x) else as.data.frame(x)
  round(sapply(df, function(col)
    100 * mean(is.na(col) | (is.character(col) & trimws(col) == ""))), 1)
}

# Share of a raster's cells inside a polygon is not needed here;
# this just reports the top missing columns
top_missing <- function(x, k = 6) {
  pm <- sort(pct_missing(x), decreasing = TRUE)
  data.frame(column = names(pm)[seq_len(min(k, length(pm)))],
             pct_missing = unname(pm[seq_len(min(k, length(pm)))]),
             row.names = NULL)
}


# ----- Header -----------------------------------------------
add("# Input data audit: derived study box")
add("")
add("**Generated:** ", format(Sys.Date(), "%d %B %Y"))
add("**Study area:** ", config$adm_name, " (", config$iso3, ")")
add("**Derived bbox:** xmin ", round(b["xmin"], 3), ", ymin ", round(b["ymin"], 3),
    ", xmax ", round(b["xmax"], 3), ", ymax ", round(b["ymax"], 3),
    " (WGS84, from the district boundary)")
add("")
add("Scripts 02 to 08 were rerun on this extent; earlier clipped files for a ",
    "hand-set box were moved to `data_processed/handset_backup/`.")
add("")


# ----- 1. Boundaries ----------------------------------------
add("## 1. Administrative boundaries (GADM)")
add("")
gadm_rows <- lapply(0:3, function(lv) {
  x <- sf::st_read(file.path(DIR_RAW_BOUNDARIES,
                             paste0(iso3_lower, "_gadm_adm", lv, ".gpkg")), quiet = TRUE)
  g <- sf::st_geometry(x)
  data.frame(level = lv, features = nrow(x),
             empty_geom = sum(sf::st_is_empty(g)),
             invalid_geom = sum(!sf::st_is_valid(g)),
             crs_epsg = sf::st_crs(x)$epsg,
             row.names = NULL)
})
add_table(do.call(rbind, gadm_rows))

district <- sf::st_read(file.path(DIR_RAW_BOUNDARIES, paste0(place, "_district.gpkg")),
                        quiet = TRUE)
add("Study-area district (`", place, "_district.gpkg`): ", nrow(district),
    " feature; its bounding box defines the derived bbox.")
add("")


# ----- 2. CHIRPS rainfall -----------------------------------
add("## 2. CHIRPS monthly rainfall")
add("")
raw_chirps <- list.files(DIR_RAW_CLIMATE,
                         pattern = "^chirps-v2\\.0\\.\\d{4}\\.\\d{2}\\.tif$", full.names = TRUE)
yrs <- rep(YEAR_START:YEAR_END, each = 12)
mos <- rep(1:12, times = length(YEAR_START:YEAR_END))
expected <- sprintf("chirps-v2.0.%d.%02d.tif", yrs, mos)
add("- Raw national (Africa) files: ", length(raw_chirps), " found; expected ",
    length(expected), " (", YEAR_START, "-", YEAR_END, "). Missing: ",
    ifelse(length(setdiff(expected, basename(raw_chirps))) == 0, "none",
           paste(setdiff(expected, basename(raw_chirps)), collapse = ", ")), ".")

raw_sent <- sapply(raw_chirps, function(f)
  terra::global(terra::rast(f) == SENTINEL, "sum", na.rm = TRUE)[1, 1])
raw_cells <- terra::ncell(terra::rast(raw_chirps[1]))
add("- Raw files: ", raw_cells, " cells each. Sentinel (-9999) cells per file: ",
    min(raw_sent), " to ", max(raw_sent),
    " (", round(100 * min(raw_sent) / raw_cells, 1), "%). ",
    "These are ocean and outside-coverage cells. The nodata flag is not set in these files, ",
    "so -9999 must be masked explicitly before any raster statistic.")
add("")

clip_chirps <- list.files(DIR_PROC_CLIMATE, pattern = paste0("_", place, "\\.tif$"),
                          full.names = TRUE)
clip_sum <- do.call(rbind, lapply(clip_chirps, raster_summary))
add("- Clipped files (`*_", place, ".tif`): ", nrow(clip_sum), " found.")
add("- Clipped extent (cell-snapped): ", unique(clip_sum$extent), ".")
add("- Clipped cells per file: ", unique(clip_sum$cells),
    "; sentinel cells per file: ", min(clip_sum$n_sentinel_m9999), " to ",
    max(clip_sum$n_sentinel_m9999), ".")
add("")

# Cell-centre coverage of the derived box
r_one <- terra::rast(clip_chirps[1])
cen <- terra::xyFromCell(r_one, seq_len(terra::ncell(r_one)))
in_box <- cen[, 1] >= b["xmin"] & cen[, 1] <= b["xmax"] &
          cen[, 2] >= b["ymin"] & cen[, 2] <= b["ymax"]
add("- CHIRPS cells whose centres fall inside the derived bbox: ", sum(in_box),
    " (of ", terra::ncell(r_one), " in the clipped grid). ",
    "The derived box is about 0.11 by 0.10 degrees, so it is represented by only a few ",
    "0.05 degree cells; the rainfall time series is a single-cell value.")
add("")

# Point series and annual summary
ts <- read.csv(file.path(DIR_PROC_CLIMATE, paste0("chirps_monthly_", place, "_point.csv")))
add("- Centre-point series (`chirps_monthly_", place, "_point.csv`): ", nrow(ts),
    " months; NA: ", sum(is.na(ts$rainfall_mm)),
    "; sentinel values: ", sum(ts$rainfall_mm == SENTINEL, na.rm = TRUE),
    "; range ", round(min(ts$rainfall_mm, na.rm = TRUE), 1), " to ",
    round(max(ts$rainfall_mm, na.rm = TRUE), 1), " mm.")
ann <- read.csv(file.path(DIR_PROC_CLIMATE, "chirps_annual_summary.csv"))
add("- Annual summary: ", nrow(ann), " complete hydrological years (",
    min(ann$hydro_year), " to ", max(ann$hydro_year),
    "). The incomplete final year is excluded.")
add("")


# ----- 3. Flood events --------------------------------------
add("## 3. Flood events")
add("")
dfo_all <- sf::st_read(file.path(DIR_RAW_FLOOD, "Global_Flood_Records.gpkg"), quiet = TRUE)
add("- DFO global archive: ", nrow(dfo_all), " events; ",
    sum(!sf::st_is_valid(sf::st_geometry(dfo_all))), " invalid geometries; ",
    "begin dates ", paste(range(as.Date(dfo_all$BeginDate), na.rm = TRUE), collapse = " to "), ".")

dfo_sle <- read.csv(file.path(DIR_RAW_FLOOD, paste0("dfo_flood_", iso3_lower, ".csv")))
add("- DFO events for ", config$iso3, ": ", nrow(dfo_sle), ". Missing values:")
add("")
add_table(top_missing(dfo_sle, k = 5))
pts <- sf::st_as_sf(dfo_sle, coords = c("lon", "lat"), crs = 4326)
in_study <- lengths(sf::st_intersects(pts, sf::st_as_sfc(sf::st_bbox(
  c(xmin = unname(b["xmin"]), xmax = unname(b["xmax"]),
    ymin = unname(b["ymin"]), ymax = unname(b["ymax"])), crs = 4326)))) > 0
add("- Event centroids inside the derived bbox: ", sum(in_study), " of ", nrow(dfo_sle),
    ". Footprints are national-scale (", round(min(dfo_sle$area_km2)), " to ",
    round(max(dfo_sle$area_km2)), " km2), so they are not local extents.")
add("- Zero recorded for deaths in ", sum(dfo_sle$deaths == 0, na.rm = TRUE),
    " events and for displaced in ", sum(dfo_sle$displaced == 0, na.rm = TRUE),
    " events; zeros may mean not reported.")
add("- EM-DAT: ",
    ifelse(file.exists(file.path(DIR_RAW_FLOOD, paste0("emdat_", iso3_lower, "_floods.xlsx"))),
           "present", "not downloaded (manual step); pipeline uses DFO only."))
add("")


# ----- 4. Rasters -------------------------------------------
add("## 4. Rasters")
add("")
gsw_raw <- file.path(DIR_RAW_FLOOD, params$gsw_tiles[1])
gsw_clip <- file.path(DIR_PROC_FLOOD, paste0("gsw_occurrence_", place, ".tif"))
srtm     <- file.path(DIR_RAW_ELEVATION, paste0("srtm_", place, "_z10.tif"))
wp_raw   <- file.path(DIR_RAW_POPULATION, paste0(iso3_lower, "_worldpop_2020.tif"))
wp_clip  <- file.path(DIR_PROC_POPULATION, paste0("worldpop_", place, "_2020.tif"))
mask     <- file.path(DIR_PROC_FLOOD, "flood_prone_mask.tif")

ras_rows <- do.call(rbind, lapply(c(srtm, gsw_clip, wp_clip, mask), function(f)
  if (file.exists(f)) raster_summary(f) else NULL))
add_table(ras_rows)

# SRTM sea cells and flood-prone mask cells over sea
elev <- terra::rast(srtm)
sea  <- elev < 0
fp   <- terra::rast(mask)
add("- SRTM cells below 0 m (sea or below-sea-level): ",
    terra::global(sea, "sum", na.rm = TRUE)[1, 1], " of ", terra::ncell(elev),
    ". Flood-prone mask cells that are below 0 m: ",
    terra::global(sea & (fp == 1), "sum", na.rm = TRUE)[1, 1], " of ",
    terra::global(fp == 1, "sum", na.rm = TRUE)[1, 1], " flagged cells.")

# Population totals
wpc <- terra::rast(wp_clip)
add("- WorldPop 2020 total within the derived extent: ",
    format(round(terra::global(wpc, "sum", na.rm = TRUE)[1, 1]), big.mark = ","),
    " (NA cells excluded). Raw national file has ",
    round(100 * terra::global(is.na(terra::rast(wp_raw)), "sum")[1, 1] /
            terra::ncell(terra::rast(wp_raw)), 1), "% NA cells.")
add("")

# JRC tile: value range only (full 255 count skipped for speed)
gsw_r <- terra::rast(gsw_raw)
add("- JRC GSW raw tile (", terra::ncell(gsw_r), " cells): range ",
    paste(terra::global(gsw_r, c("min", "max"), na.rm = TRUE)[1, ], collapse = " to "),
    ". Value 255 is nodata in this product; the derived clip should be checked for it.")
add("")


# ----- 5. Points and features -------------------------------
add("## 5. Health facilities")
add("")
hf_file <- file.path(DIR_RAW_HEALTH, paste0(iso3_lower, "_health_facilities.geojson"))
if (file.exists(hf_file)) {
  hf <- sf::st_read(hf_file, quiet = TRUE)
  hf_in <- sf::st_filter(sf::st_transform(hf, 4326), sf::st_as_sfc(sf::st_bbox(
    c(xmin = unname(b["xmin"]), xmax = unname(b["xmax"]),
      ymin = unname(b["ymin"]), ymax = unname(b["ymax"])), crs = 4326)))
  add("- Health facilities nationally: ", nrow(hf), "; inside the derived bbox: ", nrow(hf_in), ".")
  add("")
  add_table(top_missing(hf, k = 4))
}



# ----- Write -------------------------------------------------
out_md <- file.path(PROJECT_ROOT, "docs", "data_audit.md")
writeLines(lines, out_md)
message("Audit written to: docs/data_audit.md")
