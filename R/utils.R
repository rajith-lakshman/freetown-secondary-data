# =============================================================
# R/utils.R
# Purpose : Shared utility functions used across scripts.
#           Sourced by scripts/00_setup.R.
# =============================================================


#' Download a file with retry logic
#'
#' Wraps curl::curl_download() with a retry loop and pause
#' between attempts.  Used by all download scripts.
#'
#' @param url     Character. URL to download.
#' @param dest    Character. Local file path to save to.
#' @param retries Integer. Number of attempts before giving up.
#' @param pause   Numeric. Seconds to wait between retries.
#' @return Invisible dest path on success, NULL on failure.
safe_download <- function(url, dest, retries = 3, pause = 5) {
  if (!requireNamespace("curl", quietly = TRUE)) {
    stop("Package 'curl' is required for downloads.")
  }

  for (attempt in seq_len(retries)) {
    result <- tryCatch({
      curl::curl_download(url, dest, quiet = FALSE)
      TRUE
    }, error = function(e) {
      message("    Attempt ", attempt, " failed: ", conditionMessage(e))
      FALSE
    })
    if (result) return(invisible(dest))
    if (attempt < retries) Sys.sleep(pause)
  }
  warning("Failed to download after ", retries, " attempts: ", url)
  NULL
}


#' Check whether a file exists and is not empty or corrupt
#'
#' A zero-byte or near-empty file left by a failed download
#' will pass file.exists() but break downstream processing.
#' Use this instead of bare file.exists() after downloads.
#'
#' @param path      Character. File path to check.
#' @param min_bytes Integer. Minimum acceptable file size in bytes.
#' @return Logical.
file_is_valid <- function(path, min_bytes = 1024) {
  file.exists(path) && isTRUE(file.info(path)$size >= min_bytes)
}


#' Safely decompress a .gz file
#'
#' Uses R.utils::gunzip() if available, otherwise falls back
#' to system gunzip.  Validates that the result exists and is
#' non-empty.
#'
#' @param path Character. Path to the .gz file.
#' @return Invisible path to the decompressed file, or NULL on failure.
gunzip_safe <- function(path) {
  out_path <- sub("\\.gz$", "", path)

  result <- tryCatch({
    if (requireNamespace("R.utils", quietly = TRUE)) {
      R.utils::gunzip(path, remove = TRUE, overwrite = TRUE)
    } else {
      system2("gunzip", args = c("-f", shQuote(path)))
    }
    TRUE
  }, error = function(e) {
    message("  Decompression failed: ", conditionMessage(e))
    FALSE
  })

  if (result && file_is_valid(out_path, min_bytes = 100)) {
    invisible(out_path)
  } else {
    warning("Decompressed file missing or empty: ", out_path)
    NULL
  }
}
