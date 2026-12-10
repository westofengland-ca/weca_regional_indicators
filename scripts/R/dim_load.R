# DIM loader -----------------------------------------------------------------
#
# load_dim() reads the DIM store into one tibble in the shape the report
# has always used (formerly read from indicators-master.xlsx): one row per
# record, every schema field as a column, plus
#   include              = status == "adopted"
#   priority             = "Priority n"
#   priority_description   joined from lookups/priorities.csv
# It refuses to load a store with errors, so a broken record can never
# produce a misleading report.

source(here::here("scripts", "R", "dim_check.R"))

load_dim <- function(dim_dir = here::here("data", "dim"),
                     fact_dir = here::here("data", "fact")) {
  report_dim_findings(check_dim(dim_dir, fact_dir))

  schema <- read_dim_schema()
  paths <- list.files(file.path(dim_dir, "indicators"), "\\.yml$", full.names = TRUE)
  records <- lapply(paths, read_dim_yaml)

  cols <- lapply(names(schema$properties), \(field) {
    type <- schema$properties[[field]]$type
    na <- if (identical(type, "integer")) NA_integer_ else NA_character_
    vapply(records, \(r) if (is.null(r[[field]])) na else r[[field]], na)
  })
  names(cols) <- names(schema$properties)
  dim <- tibble::as_tibble(cols)

  lookup <- utils::read.csv(file.path(dim_dir, "lookups", "priorities.csv"),
    encoding = "UTF-8", colClasses = c("integer", "character"))
  dim$priority_description <- lookup$priority_description[
    match(dim$priority, lookup$priority)
  ]
  dim$priority <- paste("Priority", dim$priority)
  dim$include <- dim$status == "adopted"
  dim
}

# Stop on errors, listing them; print warnings and carry on.
report_dim_findings <- function(findings) {
  fmt <- \(rows) paste0("  ", rows$indicator_id, " [", rows$rule, "] ", rows$message,
    collapse = "\n")
  warns <- findings[findings$severity == "warning", ]
  if (nrow(warns) > 0) {
    message("DIM data: ", nrow(warns), " warning(s). Run scripts/R/validate_dim.R for detail.")
  }
  errs <- findings[findings$severity == "error", ]
  if (nrow(errs) > 0) {
    stop("DIM data has ", nrow(errs), " error(s); fix the record(s) in data/dim/indicators/:\n",
      fmt(errs), call. = FALSE)
  }
  invisible(findings)
}
