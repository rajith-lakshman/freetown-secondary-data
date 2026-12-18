# =============================================================
# 09_render_report.R
# Purpose : Render the Quarto report to GitHub-flavoured Markdown
#           (reports/freetown_rainfall_floods.md), which can be read
#           directly on GitHub without R or Quarto. Figures are
#           written to reports/freetown_rainfall_floods_files/.
#
# Run this LAST, after the analysis scripts (01 to 08, 10 to 12).
#
# Requires: Quarto CLI installed (https://quarto.org/docs/get-started/)
#
# Linux equivalent:
#   quarto render reports/freetown_rainfall_floods.qmd --to gfm
# =============================================================

source(here::here("scripts", "00_setup.R"))

library(quarto)

message("--- Rendering Quarto report (Markdown) ---")

report_path <- here::here("reports", "freetown_rainfall_floods.qmd")

if (!file.exists(report_path)) {
  stop("Report file not found: ", report_path)
}

if (!quarto::quarto_available()) {
  stop(
    "Quarto CLI not found.\n",
    "Install from: https://quarto.org/docs/get-started/\n",
    "On Ubuntu: sudo apt-get install quarto"
  )
}

message("  Quarto version: ", quarto::quarto_version())

quarto::quarto_render(
  input         = report_path,
  output_format = "gfm",
  quiet         = FALSE
)

message("\n--- Report rendered ---")
message("Open: reports/freetown_rainfall_floods.md")
