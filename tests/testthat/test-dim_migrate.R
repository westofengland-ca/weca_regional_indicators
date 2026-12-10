# One-off migration of indicators-master.xlsx into the DIM store.
# Runs against the real workbook; deleted with the workbook at cutover.

source(here::here("scripts", "R", "dim_migrate.R"))

xlsx <- here::here("data", "common_project_data", "indicators-master.xlsx")
out_dir <- withr::local_tempdir(.local_envir = teardown_env())
report <- migrate_xlsx_to_dim(xlsx, out_dir, fact_dir = here::here("data", "fact"))

record_files <- list.files(file.path(out_dir, "indicators"), "\\.yml$")
records <- lapply(
  file.path(out_dir, "indicators", record_files),
  read_dim_yaml
)
names(records) <- sub("\\.yml$", "", record_files)

test_that("writes one YAML record per indicator, named by its ID", {
  expect_length(records, 67)
  expect_equal(names(records), unname(vapply(records, \(r) r$indicator_id, "")))
})

test_that("include becomes status: TRUE -> adopted, FALSE -> proposed", {
  status <- vapply(records, \(r) r$status, "")
  expect_equal(sum(status == "adopted"), 53)
  expect_equal(sum(status == "proposed"), 14)
  expect_false(any(vapply(records, \(r) "include" %in% names(r), NA)))
})

test_that("priority is an integer 1-6 and descriptions move to the lookup", {
  prio <- vapply(records, \(r) r$priority, 0L)
  expect_true(all(prio %in% 1:6))
  expect_equal(records$RI_1A1_employment_rate$priority, 1L)
  expect_false(any(vapply(records, \(r) "priority_description" %in% names(r), NA)))

  lookup <- read.csv(file.path(out_dir, "lookups", "priorities.csv"), encoding = "UTF-8")
  expect_equal(names(lookup), c("priority", "priority_description"))
  expect_equal(lookup$priority, 1:6)
  expect_match(lookup$priority_description[1], "^Contributing to national economic growth")
})

schema <- read_dim_yaml(here::here("data", "dim", "schema.yml"))
schema_fields <- names(schema$properties)

test_that("records use only schema fields, in schema order", {
  for (r in records) {
    expect_equal(names(r), intersect(schema_fields, names(r)), label = r$indicator_id)
  }
})

test_that("tracking columns and sub_id are dropped; analyst and readiness are renamed", {
  all_fields <- unique(unlist(lapply(records, names)))
  dropped <- c("pipeline_status", "code_script_reference",
    "output_table_chart_reference", "last_updated_register", "sub_id",
    "analyst", "data_readiness_status")
  expect_length(intersect(all_fields, dropped), 0)
  expect_equal(records$RI_1A1_employment_rate$owner, "SN")
  expect_equal(records$RI_1A1_employment_rate$data_availability, "available")
})

field_values <- function(field) {
  unlist(lapply(records, \(r) r[[field]]))
}

test_that("TBC placeholders are removed, not kept as values", {
  all_values <- unlist(records)
  expect_false(any(toupper(trimws(all_values)) == "TBC"))
})

test_that("Excel date serials become ISO dates", {
  for (f in c("latest_available_period", "expected_next_release")) {
    expect_false(any(grepl("^[0-9]{5}$", field_values(f))), label = f)
  }
  expect_true("2026-04-21" %in% field_values("expected_next_release"))
  expect_true("2026-02-01" %in% field_values("latest_available_period"))
})

test_that("every record passes the schema apart from status-dependent gaps", {
  validate <- dim_record_validator()
  for (r in records) {
    errs <- validate(r)
    # Missing adopted-only fields are data gaps for the report, not
    # migration faults. Anything else is.
    conditional <- startsWith(errs$schemaPath, "#/then/") | errs$schemaPath == "#/if"
    other <- errs[!conditional, ]
    expect_equal(nrow(other), 0, label = paste(r$indicator_id, toString(other$message)))
  }
})

issue_ids <- function(issue) sort(report$indicator_id[report$issue == issue])

test_that("report lists adopted indicators with no FACT file as planned", {
  expect_equal(issue_ids("planned"), sort(c(
    "RI_3D1_planning_on_time", "RI_3E1_area_satisfaction_xref",
    "RI_4B1_employment_rate_16_64", "RI_4B4_neet_18_24",
    "RI_6D2_life_expectancy_gap", "RI_6D3_healthy_life_expectancy"
  )))
})

test_that("report lists every record missing unit_type", {
  missing <- report[report$issue == "missing_field" & report$field == "unit_type", ]
  expect_equal(nrow(missing), 9)
})

test_that("report logs every transform it applied", {
  tbc <- report[report$issue == "tbc_removed", ]
  expect_equal(nrow(tbc[tbc$field == "units", ]), 5)
  expect_equal(nrow(tbc[tbc$field == "geographic_aggregation_method", ]), 3)
  expect_equal(nrow(report[report$issue == "serial_converted", ]), 3)
  expect_length(issue_ids("set_proposed"), 14)
})

test_that("report lists the seeded values of every enumerated field", {
  enum_fields <- report$field[report$issue == "enum_values"]
  expect_setequal(enum_fields, c("status", "polarity", "unit_type",
    "source_geography", "geographic_aggregation_method", "frequency",
    "data_availability", "confidence_quality_rating"))
})

test_that("report is written as markdown with a section per issue", {
  path <- withr::local_tempfile(fileext = ".md")
  write_migration_report(report, path)
  md <- readLines(path, encoding = "UTF-8")
  expect_true("## planned (6)" %in% md)
  expect_true(any(grepl("^\\| RI_4B4_neet_18_24 \\|", md)))
})

test_that("written files use LF line endings and end with a single newline", {
  paths <- c(
    list.files(file.path(out_dir, "indicators"), full.names = TRUE),
    file.path(out_dir, "lookups", "priorities.csv")
  )
  for (p in paths) {
    bytes <- readBin(p, "raw", file.size(p))
    expect_false(as.raw(13) %in% bytes, label = basename(p))
    n <- length(bytes)
    expect_false(identical(bytes[(n - 1):n], as.raw(c(10, 10))), label = basename(p))
  }
})
