# Run the test suite from the repo root:
#   Rscript tests/run_tests.R
testthat::test_dir(here::here("tests", "testthat"), stop_on_failure = TRUE)
