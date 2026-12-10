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
    valid_record(indicator_id = "RI_1A2_bad_enum", order_within_priority = 2L, frequency = "Weekly"),
    valid_record(indicator_id = "RI_1A3_bad_type", order_within_priority = 3L, polarity = "up"),
    valid_record(indicator_id = "RI_1A4_missing_owner", order_within_priority = 4L) |> without("owner"),
    valid_record(indicator_id = "ri_bad_id", order_within_priority = 5L)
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
  recs <- Map(\(id, u, pos) valid_record(indicator_id = id, units = u, order_within_priority = pos),
    names(c(bad, good)), c(bad, good), seq_along(c(bad, good)))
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

# Cross-record and FACT integrity (#31) ---------------------------------------

finding_for <- function(findings, rule) findings[findings$rule == rule, ]

test_that("a file name that doesn't match its indicator ID is an error", {
  store <- local_dim_store(list(valid_record()), facts = "RI_1A1_employment_rate")
  file.rename(
    file.path(store$dim_dir, "indicators", "RI_1A1_employment_rate.yml"),
    file.path(store$dim_dir, "indicators", "RI_1A1_employment.yml")
  )
  hit <- finding_for(check_dim(store$dim_dir, store$fact_dir), "filename_mismatch")
  expect_equal(hit$severity, "error")
  expect_equal(hit$indicator_id, "RI_1A1_employment_rate")
})

test_that("two records with the same indicator ID are an error", {
  store <- local_dim_store(list(valid_record()), facts = "RI_1A1_employment_rate")
  file.copy(
    file.path(store$dim_dir, "indicators", "RI_1A1_employment_rate.yml"),
    file.path(store$dim_dir, "indicators", "RI_1A1_copy.yml")
  )
  hit <- finding_for(check_dim(store$dim_dir, store$fact_dir), "duplicate_id")
  expect_equal(hit$severity, "error")
  expect_equal(hit$indicator_id, "RI_1A1_employment_rate")
  expect_match(hit$message, "RI_1A1_copy.yml")
})

test_that("an ID whose priority digit differs from priority is an error", {
  findings <- check_store(list(
    valid_record(priority = 2L),
    valid_record(indicator_id = "RI_2_mode_share", priority = 2L)
  ), facts = c("RI_1A1_employment_rate", "RI_2_mode_share"))
  hit <- finding_for(findings, "priority_mismatch")
  expect_equal(hit$severity, "error")
  expect_equal(hit$indicator_id, "RI_1A1_employment_rate")
})

test_that("two adopted indicators sharing a position in a priority is an error", {
  findings <- check_store(list(
    valid_record(),
    valid_record(indicator_id = "RI_1A2_jobs", order_within_priority = 1L),
    valid_record(indicator_id = "RI_1A3_later", order_within_priority = 2L),
    valid_record(indicator_id = "RI_2A1_other_priority", priority = 2L),
    valid_record(indicator_id = "RI_1A4_proposed", status = "proposed")
  ), facts = c("RI_1A1_employment_rate", "RI_1A2_jobs", "RI_1A3_later",
    "RI_2A1_other_priority"))
  hit <- finding_for(findings, "duplicate_order")
  expect_setequal(hit$indicator_id, c("RI_1A1_employment_rate", "RI_1A2_jobs"))
  expect_setequal(hit$severity, "error")
})

test_that("a FACT file with no DIM record is an error", {
  findings <- check_store(list(valid_record()),
    facts = c("RI_1A1_employment_rate", "RI_9Z9_orphan"))
  hit <- finding_for(findings, "fact_without_dim")
  expect_equal(hit$severity, "error")
  expect_equal(hit$indicator_id, "RI_9Z9_orphan")
})

test_that("an adopted indicator with no FACT file is a planned warning", {
  findings <- check_store(list(valid_record()))
  hit <- finding_for(findings, "planned")
  expect_equal(hit$severity, "warning")
  expect_equal(hit$indicator_id, "RI_1A1_employment_rate")
  expect_equal(nrow(findings[findings$severity == "error", ]), 0)
})

test_that("a FACT file for a proposed or retired indicator is a warning", {
  findings <- check_store(list(
    valid_record(indicator_id = "RI_1A2_proposed", status = "proposed"),
    valid_record(indicator_id = "RI_1A3_retired", status = "retired", order_within_priority = 2L)
  ), facts = c("RI_1A2_proposed", "RI_1A3_retired"))
  hit <- finding_for(findings, "fact_not_adopted")
  expect_setequal(hit$indicator_id, c("RI_1A2_proposed", "RI_1A3_retired"))
  expect_setequal(hit$severity, "warning")
})
