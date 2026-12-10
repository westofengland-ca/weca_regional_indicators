source(here::here("scripts", "R", "dim_load.R"))
source(here::here("scripts", "R", "collate_fact.R"))
source(here::here("scripts", "R", "export_views.R"))

fixture_dim <- function(env = parent.frame()) {
  store <- local_dim_store(list(
    valid_record(),
    valid_record(indicator_id = "RI_1A2_planned", indicator_summary = "Planned one",
      order_within_priority = 2L, units = "Number", unit_type = "count"),
    valid_record(indicator_id = "RI_1A3_idea", status = "proposed", order_within_priority = 3L)
  ), facts = "RI_1A1_employment_rate", env = env)
  suppressMessages(load_dim(store$dim_dir, store$fact_dir))
}

fixture_fact <- tibble::tibble(
  observation_id = 1:3,
  indicator_id = "RI_1A1_employment_rate",
  period_start = as.Date(c("2022-01-01", "2023-01-01", "2024-01-01")),
  period_end = as.Date(c("2022-12-31", "2023-12-31", "2024-12-31")),
  value = c(70, 72, 75),
  last_updated = as.Date("2025-01-15")
)

test_that("long view has one row per observation with indicator metadata", {
  long <- build_export_views(fixture_fact, fixture_dim())$long
  expect_named(long, c("indicator_id", "period_start", "period_end", "value",
    "last_updated", "indicator_summary", "priority", "priority_description",
    "units", "unit_type", "polarity", "status", "owner", "indicator_definition",
    "data_source_name", "data_source_link", "frequency"))
  expect_equal(nrow(long), 3)
  expect_equal(long$value, c(70, 72, 75))
  expect_equal(unique(long$indicator_summary), "Employment rate")
  expect_equal(unique(long$priority), 1L)
  expect_equal(unique(long$priority_description), "Priority 1 description")
  expect_equal(unique(long$units), "%")
})

test_that("latest view has one row per adopted indicator, planned ones empty", {
  latest <- build_export_views(fixture_fact, fixture_dim())$latest
  latest <- latest[order(latest$indicator_id), ]

  expect_equal(latest$indicator_id, c("RI_1A1_employment_rate", "RI_1A2_planned"))
  expect_equal(latest$implemented, c(TRUE, FALSE))
  expect_equal(latest$latest_value, c(75, NA))
  expect_equal(latest$previous_value, c(72, NA))
  expect_equal(latest$latest_period_end, as.Date(c("2024-12-31", NA)))
  expect_equal(latest$pct_change[1], 4.1667, tolerance = 1e-4)
  expect_equal(latest$units, c("%", "Number"))
  expect_equal(latest$unit_type, c("percent", "count"))
  expect_true(all(c("data_source_name", "known_limitations", "frequency") %in% names(latest)))
  expect_false("sparkline" %in% names(latest))
})

test_that("on the real data, latest values are each FACT file's most recent value", {
  fact <- collate_fact()
  views <- build_export_views(fact, suppressMessages(load_dim()))

  expect_equal(nrow(views$long), nrow(fact))
  implemented <- views$latest[views$latest$implemented, ]
  for (i in seq_len(nrow(implemented))) {
    obs <- fact[fact$indicator_id == implemented$indicator_id[i], ]
    expect_equal(implemented$latest_value[i], obs$value[which.max(obs$period_end)],
      label = implemented$indicator_id[i])
  }
  expect_equal(sum(!views$latest$implemented), 6)
})

test_that("writes both views as UTF-8 CSV with LF line endings", {
  dim <- fixture_dim()
  dim$units[dim$indicator_id == "RI_1A2_planned"] <- "£m"
  views <- build_export_views(fixture_fact, dim)
  out <- withr::local_tempdir()
  write_export_views(views, out)

  paths <- file.path(out, c("indicators_long.csv", "indicators_latest.csv"))
  expect_true(all(file.exists(paths)))
  for (p in paths) {
    expect_false(as.raw(13) %in% readBin(p, "raw", file.size(p)), label = basename(p))
  }
  latest <- read.csv(paths[2], encoding = "UTF-8")
  expect_equal(nrow(latest), 2)
  expect_true("£m" %in% latest$units)
  expect_equal(nrow(read.csv(paths[1], encoding = "UTF-8")), 3)
})

test_that("latest view carries absolute change alongside percentage change", {
  latest <- build_export_views(fixture_fact, fixture_dim())$latest
  latest <- latest[order(latest$indicator_id), ]
  expect_equal(latest$change, c(3, NA))
  expect_equal(match("change", names(latest)), match("pct_change", names(latest)) - 1L)
})
