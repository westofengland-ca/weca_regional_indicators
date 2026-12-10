source(here::here("scripts", "R", "dim_load.R"))

test_that("returns every record with include, Priority n and its description", {
  store <- local_dim_store(list(
    valid_record(),
    list(indicator_id = "RI_2A1_bus_patronage", status = "proposed",
      priority = 2L, owner = "HB", indicator_summary = "Bus patronage")
  ), facts = "RI_1A1_employment_rate")
  dim <- load_dim(store$dim_dir, store$fact_dir)
  dim <- dim[order(dim$indicator_id), ]

  expect_equal(dim$indicator_id, c("RI_1A1_employment_rate", "RI_2A1_bus_patronage"))
  expect_equal(dim$include, c(TRUE, FALSE))
  expect_equal(dim$status, c("adopted", "proposed"))
  expect_equal(dim$priority, c("Priority 1", "Priority 2"))
  expect_equal(dim$priority_description, c("Priority 1 description", "Priority 2 description"))
  expect_equal(dim$units, c("%", NA))
  expect_equal(dim$polarity, c(1, NA))
  expect_equal(dim$order_within_priority, c(1, NA))
})

test_that("refuses to load a store with errors, naming the indicator", {
  store <- local_dim_store(list(valid_record(unit_type = "percentage")),
    facts = "RI_1A1_employment_rate")
  expect_error(load_dim(store$dim_dir, store$fact_dir),
    "RI_1A1_employment_rate.*unit_type")
})

test_that("loads with warnings only", {
  store <- local_dim_store(list(valid_record() |> without("frequency")),
    facts = "RI_1A1_employment_rate")
  expect_message(dim <- load_dim(store$dim_dir, store$fact_dir), "1 warning")
  expect_equal(nrow(dim), 1)
})
