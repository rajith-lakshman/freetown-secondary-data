# =============================================================
# 07_analysis_rainfall.R
# Purpose : Deeper analysis of rainfall:
#             - Trend analysis (is rainfall changing over time?)
#             - Wet season metrics
#             - Extreme event return periods
#
# This script is ANALYSIS only — all outputs are plots and tables.
# It reads from data_processed/ and writes to outputs/.
#
# Statistical methods:
#   - Mann-Kendall trend test (non-parametric, robust)
#   - Sen's slope estimator (robust trend magnitude)
#   - Block maxima for return period estimation
# =============================================================

source(here::here("scripts", "00_setup.R"))
source(here::here("R", "derive_params.R"))
params <- load_or_derive_params(config, DIR_RAW_BOUNDARIES, DIR_PROCESSED)

library(tidyverse)
library(lubridate)
library(scales)
library(patchwork)

if (!requireNamespace("Kendall", quietly = TRUE)) install.packages("Kendall")
library(Kendall)

place       <- params$place_name
title_place <- tools::toTitleCase(place)

message("--- Rainfall analysis ---")


# ----- 1. Load processed data --------------------------------
annual_file  <- file.path(DIR_PROC_CLIMATE, "chirps_annual_summary.csv")
monthly_file <- file.path(DIR_PROC_CLIMATE,
                          paste0("chirps_monthly_", place, "_point.csv"))
clim_file    <- file.path(DIR_PROC_CLIMATE, "chirps_seasonal_climatology.csv")

if (!file.exists(annual_file)) {
  stop("Annual summary not found. Run scripts/05_process_climate.R first.")
}

chirps_annual  <- readr::read_csv(annual_file, show_col_types = FALSE)
chirps_monthly <- readr::read_csv(monthly_file, show_col_types = FALSE) |>
  dplyr::mutate(date = lubridate::ymd(date))
chirps_clim    <- readr::read_csv(clim_file, show_col_types = FALSE)

message("  Annual data: ", nrow(chirps_annual), " years")
message("  Monthly data: ", nrow(chirps_monthly), " months")


# ----- 2. Trend analysis — annual rainfall ------------------
mk_result <- Kendall::MannKendall(chirps_annual$annual_rainfall_mm)

message("\n  Mann-Kendall trend test (annual rainfall):")
message("  Tau = ", round(mk_result$tau, 3),
        "  p-value = ", round(mk_result$sl, 4))
message("  Interpretation: ",
        ifelse(mk_result$sl < 0.05,
               ifelse(mk_result$tau > 0,
                      "Significant INCREASING trend",
                      "Significant DECREASING trend"),
               "No statistically significant trend detected"))

# Sen's slope
sens_slope_val <- median(
  outer(chirps_annual$annual_rainfall_mm,
        chirps_annual$annual_rainfall_mm, "-") /
  outer(chirps_annual$hydro_year,
        chirps_annual$hydro_year, "-"),
  na.rm = TRUE
)
message("  Sen's slope: ", round(sens_slope_val, 1), " mm/year")


# ----- 3. Rainfall anomaly plot with trend line -------------
p_anomaly <- ggplot(chirps_annual,
                    aes(x = hydro_year, y = anomaly_mm)) +
  geom_col(aes(fill = anomaly_mm > 0), width = 0.8, show.legend = FALSE) +
  scale_fill_manual(values = c("TRUE" = "#2166AC", "FALSE" = "#D73027")) +
  geom_smooth(method = "lm", se = TRUE, colour = "black",
              linewidth = 0.8, linetype = "dashed") +
  geom_hline(yintercept = 0, colour = "grey30", linewidth = 0.5) +
  scale_x_continuous(breaks = seq(min(chirps_annual$hydro_year),
                                  max(chirps_annual$hydro_year), by = 2)) +
  scale_y_continuous(labels = scales::comma_format(suffix = " mm")) +
  labs(
    title    = paste("Annual Rainfall Anomaly at", title_place),
    subtitle = paste0("Relative to ", YEAR_START, "–", YEAR_END,
                      " study-period mean (blue = above average)"),
    x        = "Hydrological Year",
    y        = "Anomaly (mm)",
    caption  = "Source: CHIRPS v2.0"
  ) +
  theme_minimal(base_size = 11)

ggsave(file.path(DIR_FIGURES, "rainfall_anomaly.png"),
       plot = p_anomaly, width = 10, height = 5, dpi = 150)
message("\n  Saved: rainfall_anomaly.png")


# ----- 4. Wet season metrics --------------------------------
wet_season_monthly <- chirps_monthly |>
  dplyr::filter(lubridate::month(date) %in% config$wet_season_months) |>
  dplyr::mutate(year = lubridate::year(date))

wet_season_annual <- wet_season_monthly |>
  dplyr::group_by(year) |>
  dplyr::summarise(
    wet_season_total_mm = sum(rainfall_mm, na.rm = TRUE),
    peak_month_mm       = max(rainfall_mm, na.rm = TRUE),
    peak_month          = lubridate::month(
      date[which.max(rainfall_mm)], label = TRUE, abbr = TRUE
    ),
    .groups = "drop"
  )

readr::write_csv(wet_season_annual,
                 file.path(DIR_PROC_CLIMATE, "chirps_wet_season_annual.csv"))
message("  Wet season annual summary saved.")


# ----- 5. Consecutive wet days (CWD) proxy -----------------
p95 <- quantile(chirps_monthly$rainfall_mm, 0.95, na.rm = TRUE)
message("  95th percentile monthly rainfall: ", round(p95, 0), " mm")

extreme_months_flagged <- chirps_monthly |>
  dplyr::arrange(date) |>
  dplyr::mutate(
    is_extreme = rainfall_mm >= p95,
    year       = lubridate::year(date),
    month_num  = lubridate::month(date)
  )


# ----- 6. Heatmap of monthly rainfall by year ---------------
p_heatmap <- chirps_monthly |>
  dplyr::mutate(
    year       = lubridate::year(date),
    month_num  = lubridate::month(date),
    month_label = lubridate::month(date, label = TRUE, abbr = TRUE)
  ) |>
  ggplot(aes(x = factor(month_label, levels = month.abb),
             y = year,
             fill = rainfall_mm)) +
  geom_tile(colour = "white", linewidth = 0.3) +
  scale_fill_distiller(
    palette  = "Blues",
    direction = 1,
    name     = "Rainfall\n(mm)",
    na.value = "grey90"
  ) +
  scale_y_reverse(breaks = seq(lubridate::year(min(chirps_monthly$date)),
                               lubridate::year(max(chirps_monthly$date)), by = 1)) +
  labs(
    title    = paste("Monthly Rainfall at", title_place, "— Calendar Heatmap"),
    subtitle = "Darker blue = higher rainfall",
    x        = NULL,
    y        = "Year",
    caption  = "Source: CHIRPS v2.0"
  ) +
  theme_minimal(base_size = 11) +
  theme(axis.text.x = element_text(size = 9),
        panel.grid  = element_blank())

ggsave(file.path(DIR_FIGURES, "rainfall_heatmap_calendar.png"),
       plot = p_heatmap, width = 9, height = 10, dpi = 150)
message("  Saved: rainfall_heatmap_calendar.png")


# ----- 7. Return periods for extreme annual rainfall --------
n_years <- nrow(chirps_annual)

return_period_df <- chirps_annual |>
  dplyr::arrange(annual_rainfall_mm) |>
  dplyr::mutate(
    rank           = dplyr::row_number(),
    prob_non_exceed = (rank - 0.44) / (n_years + 0.12),
    return_period  = 1 / (1 - prob_non_exceed)
  )

p_return <- ggplot(return_period_df,
                   aes(x = return_period, y = annual_rainfall_mm)) +
  geom_point(colour = "#2171B5", size = 2) +
  geom_smooth(method = "lm", formula = y ~ log(x),
              se = TRUE, colour = "darkred", linewidth = 0.8) +
  geom_vline(xintercept = c(2, 5, 10, 20),
             linetype = "dotted", colour = "grey50") +
  annotate("text",
           x = c(2, 5, 10, 20),
           y = min(return_period_df$annual_rainfall_mm),
           label = c("2yr", "5yr", "10yr", "20yr"),
           hjust = -0.1, vjust = 0, size = 3, colour = "grey40") +
  scale_x_log10() +
  scale_y_continuous(labels = scales::comma_format(suffix = " mm")) +
  labs(
    title    = paste("Empirical Return Periods — Annual Rainfall at",
                     title_place),
    subtitle = "Gringorten plotting position; log-linear fit shown",
    x        = "Return Period (years, log scale)",
    y        = "Annual Rainfall (mm)",
    caption  = "Source: CHIRPS v2.0"
  ) +
  theme_minimal(base_size = 11)

ggsave(file.path(DIR_FIGURES, "rainfall_return_periods.png"),
       plot = p_return, width = 8, height = 5, dpi = 150)
message("  Saved: rainfall_return_periods.png")


message("\n--- Rainfall analysis complete ---")
message("Figures saved in: ", DIR_FIGURES)
