# =============================================================
# 08_analysis_flood_exposure.R
# Purpose : Combine rainfall, flood events, elevation,
#           population and health facility data to:
#             - Map flood-prone areas
#             - Estimate population exposed to flooding
#             - Identify health facilities at risk
#             - Compare rainfall peaks with flood event dates
#
# This is the main spatial analysis and mapping script.
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(tidyverse)
library(lubridate)
library(sf)
library(terra)
library(tmap)
library(leaflet)
library(leaflet.extras)
library(scales)

iso3_lower  <- tolower(config$iso3)
place       <- params$place_name
title_place <- tools::toTitleCase(place)

message("--- Flood exposure analysis ---")


# ----- 1. Load all data layers ------------------------------

# Administrative boundary (study-area district)
boundary_file <- file.path(DIR_RAW_BOUNDARIES,
                           paste0(place, "_district.gpkg"))
if (file.exists(boundary_file)) {
  study_boundary <- sf::st_read(boundary_file, quiet = TRUE)
  message("  Study-area boundary loaded.")
} else {
  message("  Boundary file not found — using bbox polygon instead.")
  study_boundary <- sf::st_as_sf(
    sf::st_sfc(sf::st_as_sfc(sf::st_bbox(c(
      xmin = unname(params$bbox["xmin"]),
      xmax = unname(params$bbox["xmax"]),
      ymin = unname(params$bbox["ymin"]),
      ymax = unname(params$bbox["ymax"])
    ), crs = 4326)))
  )
}

# Elevation
elev_file <- file.path(DIR_RAW_ELEVATION,
                       paste0("srtm_", place, "_z10.tif"))
if (file.exists(elev_file)) {
  elevation <- terra::rast(elev_file)
  message("  Elevation loaded. Range: ",
          round(terra::minmax(elevation)[1], 0), "–",
          round(terra::minmax(elevation)[2], 0), " m")
}

# Population
pop_file <- file.path(DIR_PROC_POPULATION,
                      paste0("worldpop_", place, "_2020.tif"))
if (file.exists(pop_file)) {
  population <- terra::rast(pop_file)
  total_pop  <- sum(terra::values(population), na.rm = TRUE)
  message("  Population loaded. Total in bbox: ",
          format(round(total_pop), big.mark = ","))
}

# Global Surface Water (flood-prone areas proxy)
gsw_file <- file.path(DIR_PROC_FLOOD,
                      paste0("gsw_occurrence_", place, ".tif"))
if (file.exists(gsw_file)) {
  gsw <- terra::rast(gsw_file)
  message("  JRC Global Surface Water loaded.")
}

# Flood events
flood_events_file <- file.path(DIR_PROC_FLOOD,
                               paste0("flood_events_", iso3_lower, ".csv"))
if (file.exists(flood_events_file)) {
  flood_events <- readr::read_csv(flood_events_file, show_col_types = FALSE) |>
    dplyr::mutate(date_start = lubridate::ymd(date_start))
}

# Health facilities
health_file <- file.path(DIR_RAW_HEALTH,
                         paste0(iso3_lower, "_health_facilities.geojson"))
if (file_is_valid(health_file)) {
  tryCatch({
    health_sf <- sf::st_read(health_file, quiet = TRUE) |>
      sf::st_transform(crs = 4326)
    bbox_poly <- sf::st_as_sfc(sf::st_bbox(c(
      xmin = unname(params$bbox["xmin"]),
      xmax = unname(params$bbox["xmax"]),
      ymin = unname(params$bbox["ymin"]),
      ymax = unname(params$bbox["ymax"])
    ), crs = 4326))
    health_local <- sf::st_filter(health_sf, bbox_poly)
    message("  Health facilities loaded: ",
            nrow(health_local), " in ", place, " area")
  }, error = function(e) {
    message("  Health facilities skipped (unreadable file): ",
            conditionMessage(e))
  })
}


# ----- 2. Identify low-elevation flood-prone areas ----------
if (exists("elevation") && exists("gsw")) {

  gsw_resampled <- terra::resample(gsw, elevation, method = "bilinear")

  flood_prone_mask <- (elevation < config$flood_elev_m) |
                      (gsw_resampled > config$gsw_pct)

  # Remove sea: keep only cells inside the national boundary.
  # Low elevation over the Atlantic is not flood exposure.
  land_mask <- terra::rasterize(
    terra::vect(file.path(DIR_RAW_BOUNDARIES,
                          paste0(iso3_lower, "_gadm_adm0.gpkg"))),
    elevation, field = 1, background = 0
  )
  flood_prone_mask <- flood_prone_mask * land_mask
  n_land   <- terra::global(land_mask, "sum", na.rm = TRUE)[1, 1]
  n_flood  <- terra::global(flood_prone_mask == 1, "sum", na.rm = TRUE)[1, 1]
  message("  Land cells in extent: ", n_land,
          " | flood-prone land cells: ", n_flood,
          " (", round(100 * n_flood / n_land, 1), "% of land)")

  terra::writeRaster(flood_prone_mask,
                     file.path(DIR_PROC_FLOOD, "flood_prone_mask.tif"),
                     overwrite = TRUE,
                     gdal = c("COMPRESS=LZW"))
  message("  Flood-prone mask created (elev < ", config$flood_elev_m,
          " m OR GSW > ", config$gsw_pct, "%)")

  # ----- 3. Population exposed in flood-prone areas ---------
  if (exists("population")) {
    pop_resampled <- terra::resample(population, elevation, method = "bilinear")
    pop_exposed <- terra::mask(pop_resampled, flood_prone_mask,
                                maskvalues = 0, updatevalue = NA)

    exposed_pop <- sum(terra::values(pop_exposed), na.rm = TRUE)
    pct_exposed <- (exposed_pop / total_pop) * 100

    message("  Population in flood-prone areas: ",
            format(round(exposed_pop), big.mark = ","),
            " (", round(pct_exposed, 1), "% of total)")

    readr::write_csv(
      data.frame(
        total_population    = round(total_pop),
        exposed_population  = round(exposed_pop),
        pct_exposed         = round(pct_exposed, 2)
      ),
      file.path(DIR_TABLES, "population_exposure_summary.csv")
    )
    message("  Population exposure summary saved.")
  }
}


# ----- 4. Rainfall–flood event comparison -------------------
ts_file <- file.path(DIR_PROC_CLIMATE,
                     paste0("chirps_monthly_", place, "_point.csv"))

if (exists("flood_events") && file.exists(ts_file)) {

  chirps_monthly <- readr::read_csv(ts_file, show_col_types = FALSE) |>
    dplyr::mutate(date = lubridate::ymd(date))

  flood_with_rainfall <- flood_events |>
    dplyr::mutate(
      year  = lubridate::year(date_start),
      month = lubridate::month(date_start),
      ym    = paste(year, sprintf("%02d", month), sep = "-")
    ) |>
    dplyr::left_join(
      chirps_monthly |>
        dplyr::mutate(ym = paste(lubridate::year(date),
                                  sprintf("%02d", lubridate::month(date)),
                                  sep = "-")) |>
        dplyr::select(ym, rainfall_mm),
      by = "ym"
    )

  readr::write_csv(flood_with_rainfall,
                   file.path(DIR_PROC_FLOOD,
                             "flood_events_with_rainfall.csv"))
  message("  Flood events linked to CHIRPS rainfall — saved.")

  events_complete <- flood_with_rainfall |>
    dplyr::filter(!is.na(deaths), !is.na(rainfall_mm), deaths > 0)

  if (nrow(events_complete) >= 5) {
    corr <- cor.test(events_complete$rainfall_mm,
                     log1p(events_complete$deaths),
                     method = "spearman")
    message("  Spearman correlation (rainfall vs log deaths): ",
            "rho = ", round(corr$estimate, 3),
            ", p = ", round(corr$p.value, 4))
  }

  if (nrow(events_complete) >= 3) {
    if (!requireNamespace("ggrepel", quietly = TRUE)) {
      install.packages("ggrepel")
    }
    library(ggrepel)

    p_scatter <- ggplot(events_complete,
                        aes(x = rainfall_mm, y = deaths,
                            label = lubridate::year(date_start))) +
      geom_point(aes(size = displaced), colour = "#2171B5",
                 alpha = 0.7, show.legend = TRUE) +
      ggrepel::geom_text_repel(size = 3, colour = "grey40",
                                max.overlaps = 10) +
      scale_y_log10(labels = scales::comma) +
      scale_size_continuous(name = "Displaced", labels = scales::comma) +
      labs(
        title    = paste("Flood Severity vs Monthly Rainfall at",
                         title_place),
        subtitle = "Each point = one DFO flood event (y-axis log scale)",
        x        = "CHIRPS Monthly Rainfall (mm) in flood start month",
        y        = "Deaths (log scale)",
        caption  = "Sources: CHIRPS v2.0; Dartmouth Flood Observatory"
      ) +
      theme_minimal(base_size = 11)

    ggsave(file.path(DIR_FIGURES, "flood_rainfall_scatter.png"),
           plot = p_scatter, width = 8, height = 6, dpi = 150)
    message("  Saved: flood_rainfall_scatter.png")
  }
}


# ----- 5. Static map — flood-prone areas + population -------
if (exists("flood_prone_mask") && exists("elevation")) {

  tmap::tmap_mode("plot")

  flood_poly <- terra::as.polygons(flood_prone_mask, dissolve = TRUE) |>
    sf::st_as_sf()
  flood_poly <- flood_poly[flood_poly[[1]] == 1, ]

  tmap_obj <- tmap::tm_shape(elevation) +
    tmap::tm_raster(
      col.scale = tmap::tm_scale_continuous(
        values = "brewer.greys",
        limits = c(0, 500),
        ticks  = seq(0, 500, 50)
      ),
      col.legend = tmap::tm_legend(title = "Elevation (m)")
    ) +
    tmap::tm_shape(flood_poly) +
    tmap::tm_fill(fill = "#4292C6", alpha = 0.4) +
    tmap::tm_shape(study_boundary) +
    tmap::tm_borders(col = "red", lwd = 1.5)

  if (exists("health_local") && nrow(health_local) > 0) {
    tmap_obj <- tmap_obj +
      tmap::tm_shape(health_local) +
      tmap::tm_dots(size = 0.3, fill = "darkgreen",
                    fill.legend = tmap::tm_legend("Health facilities"))
  }

  tmap_obj <- tmap_obj +
    tmap::tm_title(paste("Flood-Prone Areas —", title_place)) +
    tmap::tm_compass(position = c("right", "top")) +
    tmap::tm_scalebar(position = c("left", "bottom"))

  tmap::tmap_save(tmap_obj,
                  filename = file.path(DIR_MAPS,
                                       paste0(place, "_flood_prone_static.png")),
                  width = 20, height = 20, units = "cm", dpi = 150)
  message("  Static flood map saved.")
}


# ----- 6. Interactive Leaflet map ---------------------------
message("  Creating interactive Leaflet map...")

m <- leaflet::leaflet() |>
  leaflet::addProviderTiles("OpenStreetMap.Mapnik",
                             group = "Streets") |>
  leaflet::addProviderTiles("Esri.WorldImagery",
                             group = "Satellite") |>
  leaflet::setView(lng = params$centre_lon,
                   lat = params$centre_lat,
                   zoom = 12)

if (exists("study_boundary")) {
  m <- m |>
    leaflet::addPolygons(
      data        = sf::st_transform(study_boundary, 4326),
      color       = "red",
      weight      = 2,
      fill        = FALSE,
      group       = "District boundary",
      label       = config$adm_name
    )
}

if (exists("health_local") && nrow(health_local) > 0) {
  health_wgs84 <- sf::st_transform(health_local, 4326)
  health_coords <- sf::st_coordinates(sf::st_point_on_surface(health_wgs84))
  m <- m |>
    leaflet::addCircleMarkers(
      lng    = health_coords[, 1],
      lat    = health_coords[, 2],
      radius = 4,
      color  = "darkgreen",
      fill   = TRUE,
      label  = health_wgs84$name,
      group  = "Health facilities"
    )
}

if (exists("flood_events")) {
  flood_geo <- flood_events |>
    dplyr::filter(!is.na(lon), !is.na(lat))
  if (nrow(flood_geo) > 0) {
    m <- m |>
      leaflet::addCircleMarkers(
        data   = flood_geo,
        lng    = ~lon,
        lat    = ~lat,
        radius = ~pmin(pmax(log1p(deaths) * 2, 3), 15),
        color  = "orange",
        fill   = TRUE,
        popup  = ~paste0(
          "<b>Date:</b> ", date_start, "<br>",
          "<b>Deaths:</b> ", deaths, "<br>",
          "<b>Displaced:</b> ", displaced, "<br>",
          "<b>Cause:</b> ", main_cause
        ),
        group  = "DFO flood events"
      )
  }
}

m <- m |>
  leaflet::addLayersControl(
    baseGroups    = c("Streets", "Satellite"),
    overlayGroups = c("District boundary", "Health facilities",
                      "DFO flood events"),
    options       = leaflet::layersControlOptions(collapsed = FALSE)
  )

htmlwidgets::saveWidget(m,
                        file = file.path(DIR_MAPS,
                                         paste0(place, "_interactive.html")),
                        selfcontained = TRUE)
message("  Interactive map saved: ", place, "_interactive.html")

message("\n--- Flood exposure analysis complete ---")
