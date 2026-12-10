# Write the combined FACT + DIM export views from the repo root:
#   Rscript scripts/R/run_export_views.R [out_dir]
#
# Writes indicators_long.csv and indicators_latest.csv to out_dir (default
# _output/data, which the publish workflow serves on GitHub Pages). Stops if
# the DIM data has errors.

source(here::here("scripts", "R", "dim_load.R"))
source(here::here("scripts", "R", "collate_fact.R"))
source(here::here("scripts", "R", "export_views.R"))

args <- commandArgs(trailingOnly = TRUE)
out_dir <- if (length(args) >= 1) args[[1]] else here::here("_output", "data")

views <- build_export_views(collate_fact(), load_dim())
paths <- write_export_views(views, out_dir)
message("Wrote ", nrow(views$long), " observations and ", nrow(views$latest),
  " adopted indicators:\n  ", paste(paths, collapse = "\n  "))
