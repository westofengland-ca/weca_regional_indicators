# Validate the DIM store from the repo root:
#   Rscript scripts/R/validate_dim.R [dim_dir] [fact_dir]
#
# Prints every finding, errors first, and exits 1 if there is any error.
# Warnings alone exit 0. Defaults to data/dim and data/fact. CI runs this.

source(here::here("scripts", "R", "dim_check.R"))

args <- commandArgs(trailingOnly = TRUE)
dim_dir <- if (length(args) >= 1) args[[1]] else here::here("data", "dim")
fact_dir <- if (length(args) >= 2) args[[2]] else here::here("data", "fact")

result <- check_dim(dim_dir, fact_dir)

for (sev in c("error", "warning")) {
  rows <- result[result$severity == sev, ]
  cat(sprintf("\n%s (%d)\n", toupper(paste0(sev, "s")), nrow(rows)))
  if (nrow(rows) > 0) {
    cat(sprintf("  %s [%s] %s\n", rows$indicator_id, rows$rule, rows$message), sep = "")
  }
}

n_err <- sum(result$severity == "error")
cat(if (n_err > 0) "\nDIM check failed.\n" else "\nDIM check passed.\n")
quit(status = if (n_err > 0) 1L else 0L, save = "no")
