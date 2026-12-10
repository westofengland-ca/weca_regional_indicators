# The validation CLI: exit status is what CI acts on.

run_cli <- function(store) {
  processx::run(
    file.path(R.home("bin"), "Rscript"),
    c(here::here("scripts", "R", "validate_dim.R"), store$dim_dir, store$fact_dir),
    wd = here::here(), error_on_status = FALSE
  )
}

test_that("exits 0 when there are only warnings", {
  store <- local_dim_store(list(valid_record() |> without("frequency")),
    facts = "RI_1A1_employment_rate")
  res <- run_cli(store)
  expect_equal(res$status, 0)
  expect_match(res$stdout, "frequency")
})

test_that("exits non-zero when there is any error", {
  store <- local_dim_store(list(valid_record(frequency = "Weekly")),
    facts = "RI_1A1_employment_rate")
  res <- run_cli(store)
  expect_false(res$status == 0)
  expect_match(res$stdout, "RI_1A1_employment_rate")
})
