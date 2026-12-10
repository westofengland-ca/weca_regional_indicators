# Combined FACT + DIM export views ---------------------------------------------
#
# build_export_views() joins observations (FACT) to indicator metadata (DIM)
# for consumers outside the report. write_export_views() saves them as CSV.
# The publish workflow writes them to _output/data/ (ADR-0001: CSV only).

long_cols <- c("indicator_id", "period_start", "period_end", "value",
  "last_updated", "indicator_summary", "priority", "priority_description",
  "units", "unit_type", "polarity", "status", "owner", "indicator_definition",
  "data_source_name", "data_source_link", "frequency")

#' @param fact Observations, as returned by `collate_fact()`.
#' @param dim DIM records, as returned by `load_dim()` (all statuses).
#' @return A list of two tibbles: `long` (one row per observation) and
#'   `latest` (one row per adopted indicator).
build_export_views <- function(fact, dim) {
  dim$priority <- as.integer(sub("^Priority ", "", dim$priority))

  long <- dplyr::inner_join(
    fact[c("indicator_id", "period_start", "period_end", "value", "last_updated")],
    dim, by = "indicator_id"
  )
  long <- long[order(long$indicator_id, long$period_end), long_cols]

  # Values come from build_reporting_view() so they match the report's
  # summary tables. Planned indicators (adopted, no FACT) keep empty values.
  rv <- build_reporting_view(fact)
  rv$sparkline <- NULL
  # pct_change is relative; for percentage indicators the report shows the
  # absolute (percentage-point) change, so export both.
  rv$change <- rv$latest_value - rv$previous_value
  rv <- dplyr::relocate(rv, change, .before = pct_change)
  adopted <- dim[dim$status %in% "adopted", setdiff(names(dim), "include")]
  latest <- dplyr::left_join(adopted, rv, by = "indicator_id")
  latest$implemented <- latest$indicator_id %in% fact$indicator_id
  lead <- c("indicator_id", "indicator_summary", "priority",
    "priority_description", "units", "unit_type", "polarity", "implemented",
    setdiff(names(rv), "indicator_id"))
  latest <- latest[order(latest$priority, latest$order_within_priority),
    c(lead, setdiff(names(latest), lead))]

  list(long = long, latest = latest)
}

#' Write the export views to `dir` as UTF-8 CSV (LF line endings, empty
#' cells for missing values, ISO dates).
write_export_views <- function(views, dir) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  paths <- file.path(dir, c("indicators_long.csv", "indicators_latest.csv"))
  readr::write_csv(views$long, paths[1], na = "", eol = "\n")
  readr::write_csv(views$latest, paths[2], na = "", eol = "\n")
  invisible(paths)
}
