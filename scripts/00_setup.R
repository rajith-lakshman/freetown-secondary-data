# =============================================================
# 00_setup.R
# Purpose : Bootstrap the R environment for this project.
#           - Install renv if missing
#           - Load study-area config (R/config.R)
#           - Load shared utilities (R/utils.R)
#           - Define shared path constants used by all scripts
#           - Install required packages (renv manages versions)
#           - Run this FIRST before any other script
#
# Linux equivalent (future WSL2):
#   mkdir -p data_raw data_processed outputs maps
#   apt-get install r-base       # install R on Ubuntu
#   Rscript -e "renv::restore()" # restore package env from lockfile
# =============================================================

# ----- 1. renv setup ----------------------------------------
# renv creates a project-local package library so your package
# versions are recorded and can be restored exactly on any machine.

if (!requireNamespace("renv", quietly = TRUE)) {
  install.packages("renv")
}

# Initialise renv for this project (only needed once; skip if
# renv.lock already exists and you just want to restore).
# renv::init()     # <-- uncomment and run once to initialise
# renv::restore()  # <-- run this on a fresh clone to restore packages


# ----- 2. Project paths -------------------------------------
# Using here::here() means paths work regardless of where R's
# working directory happens to be set. All other scripts will
# source() this file first to get these constants.

if (!requireNamespace("here", quietly = TRUE)) install.packages("here")
library(here)

# Load study-area configuration and shared utilities
source(here("R", "config.R"))
source(here("R", "utils.R"))

# Anchor every directory to one normalised absolute project root.
# Paths must be absolute: a relative path (e.g. "mnt/c/...") makes GDAL
# look in the wrong place and fail with "No such file or directory".
PROJECT_ROOT <- normalizePath(here::here(), winslash = "/", mustWork = TRUE)
if (!dir.exists(file.path(PROJECT_ROOT, "data_raw"))) {
  stop("PROJECT_ROOT does not look like the project folder: ", PROJECT_ROOT)
}

# Top-level data directories
DIR_RAW        <- file.path(PROJECT_ROOT, "data_raw")
DIR_PROCESSED  <- file.path(PROJECT_ROOT, "data_processed")
DIR_OUTPUTS    <- file.path(PROJECT_ROOT, "outputs")
DIR_MAPS       <- file.path(PROJECT_ROOT, "maps")
DIR_REPORTS    <- file.path(PROJECT_ROOT, "reports")

# Sub-directories for raw data
DIR_RAW_CLIMATE    <- file.path(DIR_RAW, "climate")
DIR_RAW_FLOOD      <- file.path(DIR_RAW, "flood")
DIR_RAW_BOUNDARIES <- file.path(DIR_RAW, "boundaries")
DIR_RAW_ELEVATION  <- file.path(DIR_RAW, "elevation")
DIR_RAW_POPULATION <- file.path(DIR_RAW, "population")
DIR_RAW_HEALTH     <- file.path(DIR_RAW, "health")

# Sub-directories for processed data
DIR_PROC_CLIMATE    <- file.path(DIR_PROCESSED, "climate")
DIR_PROC_FLOOD      <- file.path(DIR_PROCESSED, "flood")
DIR_PROC_BOUNDARIES <- file.path(DIR_PROCESSED, "boundaries")
DIR_PROC_POPULATION <- file.path(DIR_PROCESSED, "population")

# Output sub-directories
DIR_FIGURES <- file.path(DIR_OUTPUTS, "figures")
DIR_TABLES  <- file.path(DIR_OUTPUTS, "tables")

# Create all directories (safe to re-run; won't overwrite existing ones)
dirs_to_create <- c(
  DIR_RAW_CLIMATE, DIR_RAW_FLOOD, DIR_RAW_BOUNDARIES,
  DIR_RAW_ELEVATION, DIR_RAW_POPULATION, DIR_RAW_HEALTH,
  DIR_PROC_CLIMATE, DIR_PROC_FLOOD, DIR_PROC_BOUNDARIES, DIR_PROC_POPULATION,
  DIR_FIGURES, DIR_TABLES, DIR_MAPS
)
lapply(dirs_to_create, dir.create, showWarnings = FALSE, recursive = TRUE)
message("All project directories confirmed.")


# ----- 3. Study period (from config) ------------------------
# All study-area parameters (country, admin name, thresholds)
# are defined in R/config.R.  Geographic parameters (bbox,
# centre point, UTM zone, JRC tiles) are derived automatically
# from the GADM boundary after script 01 runs — see
# R/derive_params.R.
#
# The aliases below are kept for backward compatibility with
# scripts that reference YEAR_START / YEAR_END directly.
YEAR_START <- config$year_start
YEAR_END   <- config$year_end


# ----- 4. Required packages ---------------------------------
# These will be tracked by renv once you run renv::snapshot().
# Install any that are missing before running subsequent scripts.

required_packages <- c(
  # Core data manipulation
  "tidyverse",    # dplyr, ggplot2, tidyr, readr, etc.
  "lubridate",    # date handling (wet season calculations, event dating)
  "here",         # project-relative file paths

  # Spatial data — vectors
  "sf",           # simple features: read/write/manipulate shapefiles, GeoJSON

  # Spatial data — rasters
  "terra",        # modern raster package (replacement for raster pkg)

  # Data download helpers
  "geodata",      # GADM boundaries, elevation, WorldClim (wraps terra)
  "elevatr",      # SRTM/AWS Terrain Tiles elevation download

  # Mapping
  "tmap",         # static and interactive thematic maps
  "leaflet",      # interactive web maps
  "leaflet.extras", # extra leaflet plugins

  # Visualisation extras
  "patchwork",    # combine multiple ggplot panels
  "scales",       # axis formatting helpers
  "viridis",      # colour-blind-safe palettes
  "RColorBrewer", # classic map colour palettes

  # Tables and reporting
  "knitr",        # knitting Quarto/RMarkdown
  "gt",           # publication-ready tables

  # Utility
  "fs",           # file system operations (cross-platform)
  "R.utils",      # gunzip decompression for CHIRPS .tif.gz files
  "glue",         # string interpolation (readable URL construction)
  "janitor",      # data cleaning helpers
  "curl"          # file download with progress bars
)

# Check which packages are not yet installed
missing_pkgs <- required_packages[
  !sapply(required_packages, requireNamespace, quietly = TRUE)
]

if (length(missing_pkgs) > 0) {
  message("Installing missing packages: ", paste(missing_pkgs, collapse = ", "))
  install.packages(missing_pkgs)
} else {
  message("All required packages are already installed.")
}


# ----- 5. Record the package snapshot -----------------------
# After installing packages, run this once to lock versions:
# renv::snapshot()


# ----- 6. Confirm setup -------------------------------------
message("\n--- Setup complete ---")
message("Working directory : ", getwd())
message("Study area        : ", config$adm_name, " (", config$iso3, ")")
message("Study period      : ", YEAR_START, " to ", YEAR_END)
message("Place name        : ", config$place_name)
