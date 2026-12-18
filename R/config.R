# =============================================================
# R/config.R
# Purpose : Define the study area and analysis parameters.
#           This is the ONLY file you need to edit to switch
#           to a different city or region.
#
# After editing, re-run scripts/01_download_boundaries.R to
# download boundaries and regenerate derived parameters,
# then re-run subsequent scripts in order.
#
# Geographic parameters (bbox, centre, UTM zone, JRC tiles)
# are derived automatically from the GADM boundary — see
# R/derive_params.R.  You do not need to look them up.
# =============================================================

config <- list(

  # --- Study area identity -----------------------------------

  # ISO 3166-1 alpha-3 country code (e.g. "SLE", "GIN", "LBR")
  iso3 = "SLE",

  # Administrative level to extract (GADM levels:
  #   0 = country, 1 = province, 2 = district, 3 = chiefdom)
  adm_level = 2,

  # Name of the administrative unit at the chosen level.
  # Must match a value in GADM's NAME_{level} column.
  # After running script 01, call list_available_districts()
  # to see valid names for a new country.
  adm_name = "Western Urban",

  # Short name used in filenames and plot titles.
  # Set to NULL to derive automatically from adm_name.
  # Kept as "freetown" here for backward compatibility with
  # existing processed files (chirps_monthly_freetown_point.csv,
  # srtm_freetown_z10.tif, etc.).
  place_name = "freetown",

  # --- Time period -------------------------------------------

  year_start = 2015,
  year_end   = 2025,

  # --- Domain knowledge (not derivable from geometry) --------

  # Months considered "wet season" (used for seasonal flags).
  # For West Africa / Freetown: May–October.
  wet_season_months = 5:10,

  # Elevation threshold (m) for the flood-prone proxy mask.
  # 20 m is appropriate for Freetown's coastal setting;
  # adjust for other cities.
  flood_elev_m = 20,

  # JRC Global Surface Water occurrence threshold (%).
  # Pixels with water detected in > this % of observations
  # are flagged as flood-prone.
  gsw_pct = 25
)
