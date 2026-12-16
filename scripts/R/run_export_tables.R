# Export the combined FACT and DIM tables from the repo root:
#   Rscript scripts/R/run_export_tables.R [out_dir]
#
# Writes fact.csv and dim.csv to out_dir (default data/export, gitignored),
# then verifies them against the FACT files, DIM records and schema. Exits 1
# if any check fails.

source(here::here("scripts", "R", "dim_load.R"))
source(here::here("scripts", "R", "collate_fact.R"))
source(here::here("scripts", "R", "export_tables.R"))

args <- commandArgs(trailingOnly = TRUE)
out_dir <- if (length(args) >= 1) args[[1]] else here::here("data", "export")

tables <- build_export_tables(collate_fact(), load_dim())
paths <- write_export_tables(tables, out_dir)
message("Wrote ", nrow(tables$fact), " observations and ", nrow(tables$dim),
  " DIM records:\n  ", paste(paths, collapse = "\n  "))

checks <- verify_export_tables(out_dir)
message(paste0(ifelse(checks$passed, "PASS  ", "FAIL  "), checks$check,
  ifelse(checks$passed, "", paste0(": ", checks$detail)), collapse = "\n"))
if (!all(checks$passed)) {
  stop("Export verification failed; do not use these files.", call. = FALSE)
}
