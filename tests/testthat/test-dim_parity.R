# One-off cutover check: the YAML store reproduces what the report read from
# indicators-master.xlsx. Deleted with the workbook (#36).

source(here::here("scripts", "R", "dim_load.R"))

render_cols <- c("indicator_id", "indicator_summary", "units", "unit_type",
  "polarity", "priority", "priority_description", "order_within_priority")

test_that("new loader matches the workbook loader for included indicators", {
  old <- readxl::read_excel(
    here::here("data", "common_project_data", "indicators-master.xlsx"),
    sheet = "indicators", range = "A2:AP100"
  )
  old <- old[!is.na(old$indicator_id) & old$include, render_cols]
  old <- old[order(old$indicator_id), ]

  new <- suppressMessages(load_dim())
  new <- new[new$include, render_cols]
  new <- new[order(new$indicator_id), ]

  expect_equal(nrow(new), 53)
  for (col in render_cols) {
    expect_equal(new[[col]], old[[col]], label = col, ignore_attr = TRUE)
  }
})
