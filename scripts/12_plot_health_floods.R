# =============================================================
# 12_plot_health_floods.R
# Purpose : Map health facilities against flood exposure.
#
#   Panel A (district): flood-prone land (script 08 mask, land
#             only) and each health facility inside the derived
#             bbox, coloured by whether it lies on flood-prone land.
#   Panel B (national): DFO flood event locations for the country,
#             with the study district and derived box.
#
# Also writes:
#   outputs/tables/health_facilities_flood_status.csv (one row per facility)
#   outputs/tables/health_flood_summary.csv           (counts)
#   docs/figures/health_flood_map.png                 (figure for README/docs)
#
# Requires scripts 01 to 04 and 08 to have been run.
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(sf)
library(terra)
library(ggplot2)
library(patchwork)
library(dplyr)

iso3_lower <- tolower(config$iso3)
place      <- params$place_name
b          <- params$bbox
MAP_PAD    <- 0.1

# Helper: a column as character, or NA if the column is absent
col_or_na <- function(df, nm) {
  if (nm %in% names(df)) as.character(df[[nm]]) else rep(NA_character_, nrow(df))
}

# ----- 1. Boundaries and flood layers -----------------------
adm0 <- sf::st_read(file.path(DIR_RAW_BOUNDARIES,
                              paste0(iso3_lower, "_gadm_adm0.gpkg")), quiet = TRUE)
district <- sf::st_read(file.path(DIR_RAW_BOUNDARIES,
                                  paste0(place, "_district.gpkg")), quiet = TRUE)

mask_file <- file.path(DIR_PROC_FLOOD, "flood_prone_mask.tif")
if (!file.exists(mask_file)) stop("Run scripts/08_analysis_flood_exposure.R first.")
mask <- terra::rast(mask_file)

# Flood-prone land as polygons (value 1 only)
mask1 <- mask
mask1[mask1 != 1] <- NA
flood_poly <- sf::st_as_sf(terra::as.polygons(mask1, dissolve = TRUE))

study_box <- sf::st_as_sf(sf::st_as_sfc(sf::st_bbox(
  c(xmin = unname(b["xmin"]), xmax = unname(b["xmax"]),
    ymin = unname(b["ymin"]), ymax = unname(b["ymax"])), crs = 4326)))
study_box$label <- "Derived study box"

# ----- 2. Health facilities inside the derived bbox ---------
hf_file <- file.path(DIR_RAW_HEALTH, paste0(iso3_lower, "_health_facilities.geojson"))
if (!file.exists(hf_file)) stop("Health facilities file not found: ", hf_file)

hf_all <- sf::st_read(hf_file, quiet = TRUE) |> sf::st_transform(4326)
hf_study <- sf::st_filter(hf_all, study_box)
# Some features are polygons (buildings): use a point inside each
hf_pts <- suppressWarnings(sf::st_point_on_surface(hf_study))

# Exposure: is the facility on a flood-prone land cell?
mask_vals <- terra::extract(mask, terra::vect(hf_pts))[, 2]
hf_pts$on_flood_land <- !is.na(mask_vals) & mask_vals == 1
hf_pts$exposure <- ifelse(hf_pts$on_flood_land,
                          "On flood-prone land", "Not on flood-prone land")

xy <- sf::st_coordinates(hf_pts)
status <- data.frame(
  facility_name = coalesce(col_or_na(hf_pts, "name_en"), col_or_na(hf_pts, "name")),
  healthcare    = col_or_na(hf_pts, "healthcare"),
  on_flood_prone_land = hf_pts$on_flood_land,
  lon = round(xy[, 1], 5),
  lat = round(xy[, 2], 5),
  row.names = NULL
)

n_hf   <- nrow(status)
n_flood <- sum(status$on_flood_prone_land)
summary_tbl <- data.frame(
  area                      = paste0(config$adm_name, " (derived bbox)"),
  health_facilities         = n_hf,
  on_flood_prone_land       = n_flood,
  pct_on_flood_prone_land   = round(100 * n_flood / max(n_hf, 1), 1),
  row.names = NULL
)
message("Health facilities in derived bbox: ", n_hf,
        " | on flood-prone land: ", n_flood,
        " (", summary_tbl$pct_on_flood_prone_land, "%)")

dir.create(file.path(PROJECT_ROOT, "outputs", "tables"), showWarnings = FALSE, recursive = TRUE)
write.csv(status, file.path(DIR_TABLES, "health_facilities_flood_status.csv"), row.names = FALSE)
write.csv(summary_tbl, file.path(DIR_TABLES, "health_flood_summary.csv"), row.names = FALSE)

# ----- 3. DFO flood events (national) -----------------------
dfo_file <- file.path(DIR_RAW_FLOOD, paste0("dfo_flood_", iso3_lower, ".csv"))
dfo <- read.csv(dfo_file)

# ----- 4. Panel A: district --------------------------------
p_a <- ggplot() +
  geom_sf(data = flood_poly, fill = "#4292C6", alpha = 0.5, colour = NA) +
  geom_sf(data = district, fill = NA, colour = "darkred", linewidth = 0.6) +
  geom_sf(data = hf_pts, aes(colour = exposure), size = 1.8) +
  scale_colour_manual(
    values = c("On flood-prone land" = "#D73027",
               "Not on flood-prone land" = "#1A9850"),
    name = "Health facility"
  ) +
  coord_sf(xlim = c(b["xmin"] - MAP_PAD, b["xmax"] + MAP_PAD),
           ylim = c(b["ymin"] - MAP_PAD, b["ymax"] + MAP_PAD), expand = FALSE) +
  labs(
    title    = "Health facilities, district",
    subtitle = paste0(n_flood, " of ", n_hf, " on flood-prone land"),
    x = NULL, y = NULL,
    caption  = paste0("Flood-prone: elevation < ", config$flood_elev_m,
                      " m or JRC occurrence > ", config$gsw_pct, "%")
  ) +
  theme_minimal(base_size = 10) +
  theme(legend.position = "bottom",
        axis.text.x = element_text(angle = 45, hjust = 1, size = 7))

# ----- 5. Panel B: national DFO events ----------------------
p_b <- ggplot() +
  geom_sf(data = adm0, fill = "grey96", colour = "grey40", linewidth = 0.4) +
  geom_sf(data = district, fill = NA, colour = "darkred", linewidth = 0.4) +
  geom_sf(data = study_box, fill = NA, colour = "#2166AC",
          linetype = "dashed", linewidth = 0.6) +
  geom_point(data = dfo, aes(x = lon, y = lat, size = pmax(deaths, 1)),
             colour = "#2171B5", alpha = 0.7) +
  scale_size_continuous(name = "Deaths (DFO)", range = c(2, 8),
                        breaks = c(1, 10, 100, 400)) +
  coord_sf(expand = FALSE) +
  labs(
    title    = paste("DFO flood events,", params$country_name),
    subtitle = paste0(nrow(dfo), " events; none inside the study box"),
    x = NULL, y = NULL,
    caption  = "Source: Dartmouth Flood Observatory (footprint centroids)"
  ) +
  theme_minimal(base_size = 10) +
  theme(legend.position = "bottom",
        axis.text.x = element_text(angle = 45, hjust = 1, size = 7))

p_map <- (p_a + p_b) +
  plot_layout(widths = c(1, 1), guides = "collect") +
  plot_annotation(
    title = "Health facilities and flood exposure",
    theme = theme(plot.title = element_text(size = 13, face = "bold"))
  ) &
  theme(legend.position = "bottom", legend.box = "horizontal")

dir.create(file.path(PROJECT_ROOT, "docs", "figures"), showWarnings = FALSE, recursive = TRUE)
ggsave(file.path(PROJECT_ROOT, "docs", "figures", "health_flood_map.png"),
       plot = p_map, width = 12, height = 6.5, dpi = 150)
message("Saved: docs/figures/health_flood_map.png")

print(p_map)
