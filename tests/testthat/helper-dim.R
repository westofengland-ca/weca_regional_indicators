# Fixture builders for DIM tests. testthat sources helper-*.R before tests.

source(here::here("scripts", "R", "dim_store.R"))

# A complete adopted record: passes every schema rule and raises no warnings.
valid_record <- function(...) {
  utils::modifyList(list(
    indicator_id = "RI_1A1_employment_rate",
    status = "adopted",
    priority = 1L,
    owner = "SN",
    indicator_summary = "Employment rate",
    indicator_definition = "Employed residents as a share of working-age residents.",
    polarity = 1L,
    units = "%",
    unit_type = "percent",
    order_within_priority = 1L,
    data_source_name = "ONS Labour Force Survey",
    source_geography = "LA",
    frequency = "Quarterly",
    data_availability = "available"
  ), list(...))
}

# Write records into a fresh temp DIM store and return list(dim_dir, fact_dir).
# `facts` names the indicator IDs that get a (minimal) FACT file.
local_dim_store <- function(records = list(valid_record()), facts = character(),
                            env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  dim_dir <- file.path(root, "dim")
  fact_dir <- file.path(root, "fact")
  dir.create(file.path(dim_dir, "indicators"), recursive = TRUE)
  dir.create(fact_dir)
  for (r in records) write_dim_record(r, file.path(dim_dir, "indicators"))
  dir.create(file.path(dim_dir, "lookups"))
  writeLines(c(
    "priority,priority_description",
    paste0(1:6, ",Priority ", 1:6, " description")
  ), file.path(dim_dir, "lookups", "priorities.csv"))
  for (id in facts) {
    writeLines(c(
      "indicator_id,period_start,period_end,value,last_updated",
      paste0(id, ",2024-01-01,2024-12-31,1,2025-01-01")
    ), file.path(fact_dir, paste0(id, ".csv")))
  }
  list(dim_dir = dim_dir, fact_dir = fact_dir)
}

# Drop named fields from a record.
without <- function(record, ...) record[setdiff(names(record), c(...))]
