# =============================================================
# 06_process_flood.R
# Purpose : Clean, geocode and summarise flood event data.
#
# Inputs  :
#   - data_raw/flood/dfo_flood_{iso3}.csv       (DFO events)
#   - data_raw/flood/emdat_{iso3}_floods.xlsx    (EM-DAT — if downloaded)
#   - data_raw/flood/{gsw_tile}                  (JRC GSW)
#   - data_raw/boundaries/{place}_district.gpkg
#
# Outputs :
#   - data_processed/flood/flood_events_{iso3}.csv
#   - data_processed/flood/flood_events_{iso3}.gpkg
#   - data_processed/flood/gsw_occurrence_{place}.tif
#   - outputs/figures/flood_timeline.png
#   - outputs/tables/flood_summary_table.csv
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(tidyverse)
library(lubridate)
library(sf)
library(terra)
library(readxl)

iso3_lower <- tolower(config$iso3)
place      <- params$place_name

message("--- Processing flood event data ---")


# ----- 1. Load and clean DFO data ---------------------------
dfo_path <- file.path(DIR_RAW_FLOOD,
                      paste0("dfo_flood_", iso3_lower, ".csv"))

if (!file.exists(dfo_path)) {
  stop("DFO flood file not found. Run scripts/03_download_flood.R first.")
}

dfo_raw <- readr::read_csv(dfo_path, show_col_types = FALSE)

message("  DFO ", params$country_name, " events loaded: ", nrow(dfo_raw))

dfo_clean <- dfo_raw |>
  dplyr::mutate(
    date_start = lubridate::ymd(date_start),
    date_end   = lubridate::ymd(date_end),
    duration_days = as.integer(date_end - date_start),
    year  = lubridate::year(date_start),
    month = lubridate::month(date_start),
    wet_season = month %in% config$wet_season_months,
    source = "DFO"
  ) |>
  dplyr::arrange(date_start)


# ----- 2. Load EM-DAT data (if available) -------------------
emdat_path <- file.path(DIR_RAW_FLOOD,
                        paste0("emdat_", iso3_lower, "_floods.xlsx"))
emdat_clean <- NULL

if (file.exists(emdat_path)) {
  message("  Loading EM-DAT data...")

  emdat_raw <- readxl::read_excel(emdat_path)

  emdat_clean <- emdat_raw |>
    janitor::clean_names() |>
    dplyr::filter(grepl("flood", disaster_type, ignore.case = TRUE)) |>
    dplyr::mutate(
      date_start = lubridate::make_date(start_year, start_month, start_day),
      date_end   = lubridate::make_date(end_year,   end_month,   end_day),
      year       = start_year,
      month      = start_month,
      wet_season = month %in% config$wet_season_months,
      source     = "EM-DAT"
    ) |>
    dplyr::rename_with(~ dplyr::case_when(
      .x == "total_deaths"        ~ "deaths",
      .x == "no_affected"         ~ "total_affected",
      .x == "total_damage_000_us" ~ "damage_usd_000",
      TRUE                        ~ .x
    ))

  message("  EM-DAT events loaded: ", nrow(emdat_clean))

} else {
  message("  EM-DAT file not found. Proceeding with DFO only.")
  message("  (See data_raw/flood/emdat_", iso3_lower,
          "_instructions.txt to get it.)")
}


# ----- 3. Merge event sources --------------------------------
common_cols <- c("date_start", "date_end", "year", "month",
                 "wet_season", "deaths", "displaced", "source")

flood_events <- dplyr::bind_rows(
  dplyr::select(dfo_clean, dplyr::any_of(common_cols),
                dplyr::everything()),
  if (!is.null(emdat_clean))
    dplyr::select(emdat_clean, dplyr::any_of(common_cols),
                  dplyr::everything())
  else NULL
) |>
  dplyr::arrange(date_start)

readr::write_csv(flood_events,
                 file.path(DIR_PROC_FLOOD,
                           paste0("flood_events_", iso3_lower, ".csv")))
message("  Combined flood events saved: ", nrow(flood_events), " records")


# ----- 4. Convert to spatial (sf) ---------------------------
events_with_coords <- flood_events |>
  dplyr::filter(!is.na(lon), !is.na(lat))

if (nrow(events_with_coords) > 0) {
  events_sf <- sf::st_as_sf(events_with_coords,
                             coords = c("lon", "lat"),
                             crs = 4326,
                             remove = FALSE)
  sf::st_write(events_sf,
               file.path(DIR_PROC_FLOOD,
                         paste0("flood_events_", iso3_lower, ".gpkg")),
               delete_dsn = TRUE, quiet = TRUE)
  message("  Spatial flood events saved: ",
          nrow(events_sf), " geocoded events")
}


# ----- 5. Summary statistics --------------------------------
flood_summary <- flood_events |>
  dplyr::group_by(year, source) |>
  dplyr::summarise(
    n_events       = dplyr::n(),
    total_deaths   = sum(deaths, na.rm = TRUE),
    total_displaced = sum(displaced, na.rm = TRUE),
    .groups = "drop"
  )

readr::write_csv(flood_summary,
                 file.path(DIR_TABLES, "flood_summary_table.csv"))
message("  Summary table saved.")

message("\n  Top 10 deadliest flood events in ", params$country_name, ":")
print(
  flood_events |>
    dplyr::arrange(dplyr::desc(deaths)) |>
    dplyr::select(date_start, deaths, displaced, main_cause, source) |>
    head(10)
)


# ----- 6. JRC Global Surface Water — clip to study area ------
gsw_out <- file.path(DIR_PROC_FLOOD,
                     paste0("gsw_occurrence_", place, ".tif"))

if (!file.exists(gsw_out)) {
  # Try each GSW tile (usually just one)
  gsw_loaded <- FALSE
  for (tile in params$gsw_tiles) {
    gsw_path <- file.path(DIR_RAW_FLOOD, tile)
    if (file_is_valid(gsw_path)) {
      message("\n  Clipping JRC GSW to ", place, "...")
      gsw <- terra::rast(gsw_path)
      study_ext <- terra::ext(
        params$bbox["xmin"], params$bbox["xmax"],
        params$bbox["ymin"], params$bbox["ymax"]
      )
      gsw_clip <- terra::crop(gsw, study_ext)
      terra::writeRaster(gsw_clip, gsw_out, overwrite = TRUE,
                         gdal = c("COMPRESS=LZW"))
      message("  Saved: ", basename(gsw_out))
      gsw_loaded <- TRUE
      break
    }
  }
  if (!gsw_loaded) {
    message("\n  JRC GSW tile not found — skipping clip.")
  }
}


# ----- 7. Plot — Flood event timeline -----------------------
p_timeline <- ggplot(flood_events,
                     aes(x = date_start, y = deaths, colour = source)) +
  geom_segment(aes(xend = date_end, yend = deaths),
               linewidth = 0.5) +
  geom_point(aes(size = pmax(deaths, 1))) +
  scale_size_continuous(
    name   = "Deaths",
    range  = c(1, 8),
    breaks = c(1, 10, 100, 500, 1000)
  ) +
  scale_colour_manual(
    values = c("DFO" = "#1F78B4", "EM-DAT" = "#E31A1C"),
    name   = "Source"
  ) +
  scale_x_date(date_breaks = "5 years", date_labels = "%Y") +
  labs(
    title    = paste("Flood Events in", params$country_name),
    subtitle = "Point size proportional to deaths; horizontal bars show event duration",
    x        = NULL,
    y        = "Deaths",
    caption  = "Sources: Dartmouth Flood Observatory; EM-DAT (CRED)"
  ) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "right")

ggsave(file.path(DIR_FIGURES, "flood_timeline.png"),
       plot = p_timeline, width = 10, height = 5, dpi = 150)
message("\n  Saved: flood_timeline.png")

message("\n--- Flood processing complete ---")
