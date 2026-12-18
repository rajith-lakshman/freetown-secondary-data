# =============================================================
# _dependencies.R
# Purpose : Declare packages for renv that its code scan cannot
#           detect. scripts/00_setup.R lists these as strings in
#           a vector, which renv does not read.
#
# This file is never sourced. renv reads it when you run
# renv::snapshot() or renv::status(). Keep it in step with the
# required_packages list in scripts/00_setup.R.
# =============================================================

library(viridis)
library(RColorBrewer)
library(gt)
