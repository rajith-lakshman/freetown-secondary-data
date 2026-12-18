# =============================================================
# 10_plot_study_extent.R
# Purpose : Map the derived study-area bounding box over the GADM
#           district boundary, with the CHIRPS 0.05 degree grid
#           (cells coloured by whether they hold -9999 nodata).
#
# Uses the derived bbox from R/derive_params.R (the district
# boundary extent). Output:
#   docs/figures/study_extent_chirps_grid.png
#   (docs/ rather than outputs/figures/, which is git-ignored)
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(ggplot2)

MAP_PAD <- 0.2   # degrees of context around the derived bbox
b <- params$bbox

# ----- Boundaries --------------------------------------------
iso3_lower <- tolower(config$iso3)
adm0 <- sf::st_read(file.path(DIR_RAW_BOUNDARIES,
                              paste0(iso3_lower, "_gadm_adm0.gpkg")),
                    quiet = TRUE)
adm2 <- sf::st_read(file.path(DIR_RAW_BOUNDARIES,
                              paste0(iso3_lower, "_gadm_adm", config$adm_level, ".gpkg")),
                    quiet = TRUE)
study_district <- sf::st_read(file.path(DIR_RAW_BOUNDARIES,
                                        paste0(params$place_name, "_district.gpkg")),
                              quiet = TRUE)

# ----- CHIRPS grid over the mapping window -------------------
win <- terra::ext(b["xmin"] - MAP_PAD, b["xmax"] + MAP_PAD,
                  b["ymin"] - MAP_PAD, b["ymax"] + MAP_PAD)

raw_file <- file.path(DIR_RAW_CLIMATE, "chirps-v2.0.2018.07.tif")
grid_r   <- terra::crop(terra::rast(raw_file), win)

# dissolve = FALSE keeps one polygon per cell (the default merges
# neighbouring cells that share a value, e.g. the sea cells)
grid_sf <- sf::st_as_sf(terra::as.polygons(grid_r, dissolve = FALSE))
names(grid_sf)[1] <- "rain"
grid_sf$status <- ifelse(grid_sf$rain == -9999, "No data (-9999)", "Valid")

# Check whether the -9999 cells are on land
sentinel_centres <- suppressWarnings(sf::st_centroid(grid_sf[grid_sf$rain == -9999, ]))
on_land <- lengths(sf::st_intersects(sentinel_centres, adm0)) > 0
message("CHIRPS -9999 cells in window: ", nrow(sentinel_centres),
        " | centres on Sierra Leone land: ", sum(on_land))

# Cells inside the derived bbox (raw 2018-07 file)
v_in <- terra::values(terra::crop(terra::rast(raw_file),
                                  terra::ext(b["xmin"], b["xmax"], b["ymin"], b["ymax"])))
message("Derived bbox CHIRPS cells (total / -9999): ",
        length(v_in), " / ", sum(v_in == -9999))

# ----- Bounding box -----------------------------------------
boxes <- sf::st_as_sf(sf::st_as_sfc(sf::st_bbox(
  c(xmin = unname(b["xmin"]), ymin = unname(b["ymin"]),
    xmax = unname(b["xmax"]), ymax = unname(b["ymax"])),
  crs = 4326))) |>
  dplyr::mutate(label = "Derived study bbox")

# ----- Map ---------------------------------------------------
p_extent <- ggplot() +
  geom_sf(data = grid_sf, aes(fill = status),
          colour = "grey75", linewidth = 0.15) +
  geom_sf(data = adm2, fill = NA, colour = "grey45", linewidth = 0.2) +
  geom_sf(data = adm0, fill = NA, colour = "black", linewidth = 0.6) +
  geom_sf(data = study_district, fill = NA, colour = "darkred", linewidth = 0.6) +
  geom_sf(data = boxes, fill = NA, colour = "#2166AC",
          linetype = "dashed", linewidth = 0.9) +
  scale_fill_manual(
    values = c("Valid" = "#DEEBF7", "No data (-9999)" = "grey35"),
    name   = "CHIRPS cell (2018-07)"
  ) +
  coord_sf(xlim = as.vector(win)[1:2],
           ylim = as.vector(win)[3:4], expand = FALSE) +
  labs(
    title    = paste("Derived study extent over", config$adm_name),
    subtitle = "Blue dashed: derived bbox. CHIRPS 0.05 degree cells; grey = -9999 nodata",
    x = "Longitude", y = "Latitude",
    caption  = "Boundary: GADM. Rainfall grid: CHIRPS v2.0. Dark red outline: study district."
  ) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "bottom")

dir.create(file.path(PROJECT_ROOT, "docs", "figures"), showWarnings = FALSE, recursive = TRUE)
ggsave(file.path(PROJECT_ROOT, "docs", "figures", "study_extent_chirps_grid.png"),
       plot = p_extent, width = 8, height = 7, dpi = 150)
message("Saved: docs/figures/study_extent_chirps_grid.png")

print(p_extent)
