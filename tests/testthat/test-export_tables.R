source(here::here("scripts", "R", "dim_load.R"))
source(here::here("scripts", "R", "collate_fact.R"))
source(here::here("scripts", "R", "export_tables.R"))

# A store with one implemented, one proposed and one retired indicator,
# exported to a temp dir.
local_export <- function(env = parent.frame()) {
  store <- local_dim_store(list(
    valid_record(notes = "Quoted \"text\", commas\nand a second line", units = "£m",
      unit_type = "currency"),
    valid_record(indicator_id = "RI_1A2_idea", status = "proposed", order_within_priority = 2L),
    valid_record(indicator_id = "RI_1A3_old", status = "retired", order_within_priority = 3L)
  ), facts = "RI_1A1_employment_rate", env = env)
  file.copy(dim_schema_path(), store$dim_dir)
  store$out <- withr::local_tempdir(.local_envir = env)
  store$tables <- build_export_tables(
    collate_fact(store$fact_dir),
    suppressMessages(load_dim(store$dim_dir, store$fact_dir))
  )
  write_export_tables(store$tables, store$out)
  store
}

failed_checks <- function(store) {
  checks <- verify_export_tables(store$out, store$dim_dir, store$fact_dir)
  checks$check[!checks$passed]
}

edit_export <- function(store, file, edit) {
  path <- file.path(store$out, file)
  read_csv_text(path) |> edit() |> readr::write_csv(path, na = "")
}

test_that("build_export_tables keeps all statuses and every schema field", {
  tables <- local_export()$tables
  expect_equal(tables$dim$status, c("adopted", "proposed", "retired"))
  expect_equal(tables$dim$implemented, c(TRUE, FALSE, FALSE))
  expect_equal(tables$dim$priority, c(1L, 1L, 1L))
  expect_setequal(names(tables$dim),
    c(names(read_dim_schema()$properties), "implemented", "priority_description"))
  expect_named(tables$fact,
    c("indicator_id", "period_start", "period_end", "value", "last_updated"))
})

test_that("verify_export_tables passes a faithful export", {
  expect_equal(failed_checks(local_export()), character())
})

test_that("verify_export_tables catches a changed FACT value", {
  store <- local_export()
  edit_export(store, "fact.csv", \(x) dplyr::mutate(x, value = "1.0000000001"))
  expect_equal(failed_checks(store),
    "every FACT value matches its source (relative tolerance 1e-12)")
})

test_that("verify_export_tables catches a changed FACT date", {
  store <- local_export()
  edit_export(store, "fact.csv", \(x) dplyr::mutate(x, period_start = "2023-01-01"))
  expect_true("every source observation is exported, dates unchanged" %in% failed_checks(store))
})

test_that("same_value tolerates float noise only, and treats NA as a value", {
  expect_equal(
    same_value(c("1731.9265264069065", "1", "0", NA, "1", NA),
      c("1731.9265264069063", "1.00000001", "0", NA, NA, "1")),
    c(TRUE, FALSE, TRUE, TRUE, FALSE, FALSE)
  )
})

test_that("verify_export_tables catches a missing FACT row", {
  store <- local_export()
  edit_export(store, "fact.csv", \(x) dplyr::slice(x, 0))
  expect_true("FACT row count matches the source files" %in% failed_checks(store))
})

test_that("verify_export_tables catches changed and blanked DIM values", {
  store <- local_export()
  edit_export(store, "dim.csv", \(x) dplyr::mutate(x, notes = NA, owner = "ZZ"))
  checks <- verify_export_tables(store$out, store$dim_dir, store$fact_dir)
  expect_equal(checks$check[!checks$passed], "every DIM value matches its YAML record")
  expect_match(checks$detail[!checks$passed], "RI_1A1_employment_rate notes")
})

test_that("verify_export_tables catches values the schema does not allow", {
  store <- local_export()
  edit_export(store, "dim.csv", \(x) dplyr::mutate(x, unit_type = "nonsense"))
  expect_true("every exported DIM row is valid against schema.yml" %in% failed_checks(store))
})

test_that("verify_export_tables catches missing DIM rows and columns", {
  store <- local_export()
  edit_export(store, "dim.csv", \(x) dplyr::slice(x, -1))
  expect_true(all(c("DIM has exactly one row per YAML record",
    "every FACT indicator has a DIM row") %in% failed_checks(store)))

  store <- local_export()
  edit_export(store, "dim.csv", \(x) dplyr::select(x, !frequency))
  expect_equal(failed_checks(store), "DIM columns are the schema fields plus derived ones")
})

test_that("the real data exports faithfully", {
  out <- withr::local_tempdir()
  tables <- build_export_tables(collate_fact(), suppressMessages(load_dim()))
  write_export_tables(tables, out)
  checks <- verify_export_tables(out)
  expect_equal(checks$detail[!checks$passed], character())
})
