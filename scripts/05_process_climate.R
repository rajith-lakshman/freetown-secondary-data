# =============================================================
# 05_process_climate.R
# Purpose : Load, clean and summarise the CHIRPS rainfall data.
#           Produces analysis-ready time series and summary stats.
#
# Inputs  : data_processed/climate/chirps_monthly_{place}_point.csv
# Outputs :
#   - data_processed/climate/chirps_annual_summary.csv
#   - data_processed/climate/chirps_seasonal_climatology.csv
#   - outputs/figures/rainfall_timeseries_annual.png
#   - outputs/figures/rainfall_climatology_monthly.png
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(tidyverse)
library(lubridate)
library(scales)

place <- params$place_name

message("--- Processing CHIRPS climate data ---")


# ----- 1. Load monthly time series --------------------------
ts_file <- file.path(DIR_PROC_CLIMATE,
                     paste0("chirps_monthly_", place, "_point.csv"))

if (!file.exists(ts_file)) {
  stop(
    "Monthly time series file not found.\n",
    "Please run scripts/02_download_climate.R first.\n",
    "File expected at: ", ts_file
  )
}

chirps_monthly <- readr::read_csv(ts_file, show_col_types = FALSE) |>
  dplyr::mutate(
    date  = lubridate::ymd(date),
    year  = lubridate::year(date),
    month = lubridate::month(date)
  )

message("  Loaded ", nrow(chirps_monthly),
        " monthly records (",
        min(chirps_monthly$year), "–",
        max(chirps_monthly$year), ")")


# ----- 2. Classify wet and dry seasons ----------------------
chirps_monthly <- chirps_monthly |>
  dplyr::mutate(
    season = dplyr::case_when(
      month %in% config$wet_season_months ~ "Wet",
      TRUE                                ~ "Dry"
    ),
    # Hydrological year: starts at first wet-season month
    hydro_year = dplyr::if_else(
      month >= min(config$wet_season_months),
      year,
      year - 1L
    )
  )


# ----- 3. Annual rainfall totals ----------------------------
chirps_annual <- chirps_monthly |>
  dplyr::group_by(hydro_year) |>
  dplyr::summarise(
    annual_rainfall_mm = sum(rainfall_mm, na.rm = TRUE),
    n_months           = sum(!is.na(rainfall_mm)),
    .groups = "drop"
  ) |>
  dplyr::filter(n_months == 12) |>
  dplyr::mutate(
    lta_mm        = mean(annual_rainfall_mm, na.rm = TRUE),
    anomaly_mm    = annual_rainfall_mm - lta_mm,
    anomaly_pct   = (anomaly_mm / lta_mm) * 100,
    p10 = quantile(annual_rainfall_mm, 0.10, na.rm = TRUE),
    p90 = quantile(annual_rainfall_mm, 0.90, na.rm = TRUE),
    extreme_wet = annual_rainfall_mm >= p90,
    extreme_dry = annual_rainfall_mm <= p10
  )

readr::write_csv(chirps_annual,
                 file.path(DIR_PROC_CLIMATE, "chirps_annual_summary.csv"))
message("  Annual summary saved. Study-period mean rainfall (",
        YEAR_START, "–", YEAR_END, "): ",
        round(unique(chirps_annual$lta_mm), 0), " mm")


# ----- 4. Monthly climatology (average seasonal pattern) ----
chirps_clim <- chirps_monthly |>
  dplyr::group_by(month) |>
  dplyr::summarise(
    mean_mm   = mean(rainfall_mm, na.rm = TRUE),
    median_mm = median(rainfall_mm, na.rm = TRUE),
    sd_mm     = sd(rainfall_mm, na.rm = TRUE),
    p10_mm    = quantile(rainfall_mm, 0.10, na.rm = TRUE),
    p90_mm    = quantile(rainfall_mm, 0.90, na.rm = TRUE),
    .groups   = "drop"
  ) |>
  dplyr::mutate(
    month_label = lubridate::month(month, label = TRUE, abbr = TRUE)
  )

readr::write_csv(chirps_clim,
                 file.path(DIR_PROC_CLIMATE, "chirps_seasonal_climatology.csv"))
message("  Seasonal climatology saved.")
message("  Peak month: ",
        chirps_clim$month_label[which.max(chirps_clim$mean_mm)],
        " (mean ", round(max(chirps_clim$mean_mm), 0), " mm)")


# ----- 5. Extreme rainfall months ---------------------------
p95_threshold <- quantile(chirps_monthly$rainfall_mm, 0.95, na.rm = TRUE)

extreme_months <- chirps_monthly |>
  dplyr::filter(rainfall_mm >= p95_threshold) |>
  dplyr::arrange(dplyr::desc(rainfall_mm))

readr::write_csv(extreme_months,
                 file.path(DIR_PROC_CLIMATE, "chirps_extreme_months.csv"))
message("  Extreme rainfall months (>= 95th percentile, ", round(p95_threshold, 0),
        " mm): ", nrow(extreme_months), " months identified")


# ----- 6. Plot — Annual rainfall time series ----------------
title_place <- tools::toTitleCase(place)

p_annual <- ggplot(chirps_annual,
                   aes(x = hydro_year, y = annual_rainfall_mm)) +
  geom_col(aes(fill = dplyr::case_when(
    extreme_wet ~ "Above 90th pct",
    extreme_dry ~ "Below 10th pct",
    TRUE        ~ "Normal"
  )), width = 0.8) +
  scale_fill_manual(
    values = c(
      "Above 90th pct" = "#2166AC",
      "Below 10th pct" = "#D73027",
      "Normal"         = "grey70"
    ),
    name = NULL
  ) +
  geom_hline(aes(yintercept = lta_mm),
             linetype = "dashed", colour = "black", linewidth = 0.6) +
  annotate("text",
           x    = min(chirps_annual$hydro_year) + 1,
           y    = unique(chirps_annual$lta_mm) + 50,
           label = paste0("Study-period mean: ",
                          round(unique(chirps_annual$lta_mm), 0), " mm"),
           hjust = 0, size = 3.2, colour = "black") +
  scale_x_continuous(breaks = seq(min(chirps_annual$hydro_year),
                                  max(chirps_annual$hydro_year), by = 2)) +
  scale_y_continuous(labels = scales::comma_format(suffix = " mm")) +
  labs(
    title    = paste0("Annual Rainfall at ", title_place, " (CHIRPS, ~5 km)"),
    subtitle = paste0("Hydrological years ",
                      min(chirps_annual$hydro_year), "–",
                      max(chirps_annual$hydro_year)),
    x        = "Hydrological Year",
    y        = "Total Rainfall (mm)",
    caption  = "Source: CHIRPS v2.0 (Funk et al. 2015)"
  ) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "bottom")

ggsave(file.path(DIR_FIGURES, "rainfall_timeseries_annual.png"),
       plot = p_annual, width = 10, height = 5, dpi = 150)
message("  Saved: rainfall_timeseries_annual.png")


# ----- 7. Plot — Monthly climatology (seasonal cycle) -------
wet_start <- min(config$wet_season_months)
wet_end   <- max(config$wet_season_months)

p_clim <- ggplot(chirps_clim, aes(x = month, y = mean_mm)) +
  geom_ribbon(aes(ymin = p10_mm, ymax = p90_mm),
              fill = "#4292C6", alpha = 0.25) +
  geom_line(linewidth = 1, colour = "#08519C") +
  geom_point(size = 2.5, colour = "#08519C") +
  annotate("rect",
           xmin = wet_start - 0.5, xmax = wet_end + 0.5,
           ymin = -Inf, ymax = Inf,
           fill = "#C6DBEF", alpha = 0.3) +
  annotate("text", x = mean(config$wet_season_months),
           y = max(chirps_clim$p90_mm) * 0.95,
           label = paste0("Wet season\n(",
                          month.abb[wet_start], "–",
                          month.abb[wet_end], ")"),
           colour = "#08519C", size = 3.2) +
  scale_x_continuous(breaks = 1:12,
                     labels = month.abb) +
  scale_y_continuous(labels = scales::comma_format(suffix = " mm")) +
  labs(
    title    = paste0("Mean Monthly Rainfall at ", title_place,
                      " (Climatology)"),
    subtitle = paste0(YEAR_START, "–", YEAR_END,
                      " mean ± 10th–90th percentile (CHIRPS)"),
    x        = NULL,
    y        = "Rainfall (mm)",
    caption  = "Source: CHIRPS v2.0 (Funk et al. 2015)"
  ) +
  theme_minimal(base_size = 11)

ggsave(file.path(DIR_FIGURES, "rainfall_climatology_monthly.png"),
       plot = p_clim, width = 8, height = 5, dpi = 150)
message("  Saved: rainfall_climatology_monthly.png")


message("\n--- Climate processing complete ---")
message("Outputs in: ", DIR_PROC_CLIMATE)
message("Figures in: ", DIR_FIGURES)
