# Common packages are loaded in scripts/R/_common.R, which sources this file.

source(here("scripts", "R", "dim_load.R"))

# DIM records live in data/dim/indicators/, one YAML file per indicator
# (ADR-0001). load_dim() validates them against data/dim/schema.yml and stops
# on errors. core_dim_data_tbl keeps its long-standing meaning: adopted
# indicators only.
core_dim_data_tbl <- load_dim() |>
  filter(include)

get_dim_priority <- function(dim_data_tbl, priority) {
  p_str <- as.character(priority)
  dim_data_tbl |>
    filter(priority |> str_extract("\\d") == p_str) |>
    mutate(priority = str_extract(priority, "\\d")) |>
    select(
      indicator_id,
      indicator_summary,
      units,
      priority,
      polarity,
      priority_description,
      order_within_priority,
      unit_type
    )
}

#' Return DIM rows for all priorities with the priority column as a single digit
#'
#' @param dim_data_tbl The core DIM tibble (e.g. `core_dim_data_tbl`).
#' @return A tibble with columns: indicator_id, indicator_summary, units, priority, polarity, order_within_priority.
get_dim_all <- function(dim_data_tbl) {
  dim_data_tbl |>
    mutate(priority = str_extract(priority, "\\d")) |>
    select(
      indicator_id,
      indicator_summary,
      units,
      priority,
      polarity,
      priority_description,
      order_within_priority,
      unit_type
    )
}

#' Return the DIM row for a single indicator
#'
#' @param dim_data_tbl The core DIM tibble (e.g. `core_dim_data_tbl`).
#' @param indicator_id Character scalar identifying the row to return.
#' @return A one-row tibble with `units`, `unit_type`, `polarity`, etc.
get_dim_indicator <- function(dim_data_tbl, indicator_id) {
  row <- dim_data_tbl |> filter(indicator_id == .env$indicator_id)
  if (nrow(row) == 0L) {
    stop("No DIM row for indicator_id '", indicator_id,
      "'. Check data/dim/indicators/", indicator_id, ".yml exists and its status is adopted.",
      call. = FALSE)
  }
  if (nrow(row) > 1L) {
    stop("Multiple DIM rows for indicator_id '", indicator_id,
      "'. Each indicator should have exactly one DIM record.",
      call. = FALSE)
  }
  row
}

#' Stop if any row is missing `order_within_priority`
#'
#' Called after joining DIM data to FACT-backed indicators, so it only fires
#' for indicators actually appearing in a summary table (not every DIM record,
#' some of which may legitimately lack FACT data yet).
#'
#' @param tbl A tibble with `indicator_id` and `order_within_priority` columns.
#' @keywords internal
check_order_within_priority <- function(tbl) {
  missing_order <- tbl |>
    filter(is.na(order_within_priority)) |>
    pull(indicator_id)

  if (length(missing_order) > 0L) {
    stop(
      "`order_within_priority` is missing for indicator(s): ",
      paste(missing_order, collapse = ", "),
      ". Set it in each record under data/dim/indicators/ before rendering.",
      call. = FALSE
    )
  }
  invisible(tbl)
}
