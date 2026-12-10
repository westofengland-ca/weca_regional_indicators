# One-off cutover check: the YAML store reproduces what the report read from
# indicators-master.xlsx. Deleted with the workbook (#36).

source(here::here("scripts", "R", "dim_load.R"))

# order_within_priority is compared as row sequence, not raw numbers: #31
# renumbered priority 2 to break a tie (two indicators at position 3) without
# changing the order the table shows.
render_cols <- c("indicator_id", "indicator_summary", "units", "unit_type",
  "polarity", "priority", "priority_description")

test_that("new loader matches the workbook loader for included indicators", {
  old <- readxl::read_excel(
    here::here("data", "common_project_data", "indicators-master.xlsx"),
    sheet = "indicators", range = "A2:AP100"
  )
  old <- old[!is.na(old$indicator_id) & old$include, ]

  new <- suppressMessages(load_dim())
  new <- new[new$include, ]

  # Summary tables sort by position within priority; ties fell back to
  # workbook row order (a stable sort).
  table_sequence <- function(tbl) {
    tbl$indicator_id[order(tbl$priority, tbl$order_within_priority)]
  }
  expect_equal(table_sequence(new), table_sequence(old))

  old <- old[order(old$indicator_id), render_cols]
  new <- new[order(new$indicator_id), render_cols]
  expect_equal(nrow(new), 53)
  for (col in render_cols) {
    expect_equal(new[[col]], old[[col]], label = col, ignore_attr = TRUE)
  }
})
