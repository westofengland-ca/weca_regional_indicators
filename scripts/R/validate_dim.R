# Validate the DIM store from the repo root:
#   Rscript scripts/R/validate_dim.R [dim_dir] [fact_dir] [docs_path]
#
# Prints every finding, errors first, and exits 1 if there is any error or
# the field reference (docs/dim-schema.md) is out of date with the schema.
# Warnings alone exit 0. Defaults to data/dim, data/fact and
# docs/dim-schema.md. CI runs this.

source(here::here("scripts", "R", "dim_check.R"))
source(here::here("scripts", "R", "dim_schema_doc.R"))

args <- commandArgs(trailingOnly = TRUE)
dim_dir <- if (length(args) >= 1) args[[1]] else here::here("data", "dim")
fact_dir <- if (length(args) >= 2) args[[2]] else here::here("data", "fact")
docs_path <- if (length(args) >= 3) args[[3]] else dim_schema_doc_path()

result <- check_dim(dim_dir, fact_dir)
if (!dim_schema_doc_current(docs_path)) {
  result <- rbind(result, findings("error", "schema_doc_stale", "-",
    "the field reference is out of date; run Rscript scripts/R/build_dim_schema_doc.R and commit docs/dim-schema.md"))
}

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
