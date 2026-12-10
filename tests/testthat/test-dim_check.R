source(here::here("scripts", "R", "dim_check.R"))

check_store <- function(...) {
  store <- local_dim_store(..., env = parent.frame())
  check_dim(store$dim_dir, store$fact_dir)
}

test_that("a clean store produces no findings", {
  findings <- check_store(list(valid_record()), facts = "RI_1A1_employment_rate")
  expect_equal(nrow(findings), 0)
  expect_named(findings, c("severity", "rule", "indicator_id", "message"))
})

errors_for <- function(findings, id) {
  findings[findings$severity == "error" & findings$indicator_id == id, ]
}

test_that("schema violations are errors naming the indicator", {
  findings <- check_store(list(
    valid_record(indicator_id = "RI_1A2_bad_enum", frequency = "Weekly"),
    valid_record(indicator_id = "RI_1A3_bad_type", polarity = "up"),
    valid_record(indicator_id = "RI_1A4_missing_owner") |> without("owner"),
    valid_record(indicator_id = "ri_bad_id")
  ))
  expect_equal(errors_for(findings, "RI_1A2_bad_enum")$rule, "schema")
  expect_match(errors_for(findings, "RI_1A2_bad_enum")$message, "frequency")
  expect_match(errors_for(findings, "RI_1A3_bad_type")$message, "polarity")
  expect_match(errors_for(findings, "RI_1A4_missing_owner")$message, "owner")
  expect_match(errors_for(findings, "ri_bad_id")$message, "indicator_id")
})

sparse <- list(
  indicator_id = "RI_2A1_bus_patronage", status = "proposed", priority = 2L,
  owner = "HB", indicator_summary = "Bus patronage"
)

test_that("a sparse proposed record has no errors", {
  findings <- check_store(list(sparse))
  expect_equal(nrow(findings[findings$severity == "error", ]), 0)
})

test_that("adopting a sparse record makes each render field an error", {
  findings <- check_store(list(utils::modifyList(sparse, list(status = "adopted"))))
  errs <- errors_for(findings, "RI_2A1_bus_patronage")
  expect_setequal(errs$rule, "required_when_adopted")
  expect_setequal(sub(":.*", "", errs$message),
    c("units", "unit_type", "polarity", "order_within_priority"))
})

test_that("missing catalogue fields on an adopted record are warnings only", {
  findings <- check_store(list(
    valid_record() |> without("indicator_definition", "frequency")
  ), facts = "RI_1A1_employment_rate")
  expect_equal(nrow(findings[findings$severity == "error", ]), 0)
  warns <- findings[findings$severity == "warning", ]
  expect_setequal(warns$rule, "catalogue_field_missing")
  expect_setequal(sub(":.*", "", warns$message), c("indicator_definition", "frequency"))
})

test_that("catalogue fields are not asked of proposed records", {
  findings <- check_store(list(sparse))
  expect_equal(nrow(findings), 0)
})

test_that("adopted units must be a single measure", {
  bad <- c(RI_1A2_a = "TBC", RI_1A3_b = "Number and %", RI_1A4_c = "kt, %")
  good <- c(RI_1A5_d = "Index relative to 2020 baseline.", RI_1A6_e = "Number of dwellings")
  recs <- Map(\(id, u) valid_record(indicator_id = id, units = u),
    names(c(bad, good)), c(bad, good))
  findings <- check_store(unname(recs), facts = names(c(bad, good)))
  errs <- findings[findings$severity == "error", ]
  expect_setequal(errs$indicator_id, names(bad))
  expect_setequal(errs$rule, "units_single_measure")
})

test_that("a file that is not valid YAML is an error, not a crash", {
  store <- local_dim_store(list(valid_record()), facts = "RI_1A1_employment_rate")
  writeLines("indicator_id: [unclosed", file.path(store$dim_dir, "indicators", "RI_1A2_broken.yml"))
  findings <- check_dim(store$dim_dir, store$fact_dir)
  expect_equal(errors_for(findings, "RI_1A2_broken")$rule, "parse")
})
