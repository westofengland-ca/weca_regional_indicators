# Run the one-off workbook migration from the repo root:
#   Rscript scripts/R/run_dim_migration.R
#
# Writes data/dim/indicators/*.yml and data/dim/lookups/priorities.csv, and
# the data-quality report to docs/dim-migration-report.md. Repeatable: rerun
# after changing the workbook or the schema. Deleted at cutover (ADR-0001).

source(here::here("scripts", "R", "dim_migrate.R"))

out_dir <- here::here("data", "dim")
unlink(file.path(out_dir, "indicators"), recursive = TRUE)

report <- migrate_xlsx_to_dim(
  xlsx = here::here("data", "common_project_data", "indicators-master.xlsx"),
  out_dir = out_dir,
  fact_dir = here::here("data", "fact")
)
report_path <- here::here("docs", "dim-migration-report.md")
write_migration_report(report, report_path)

counts <- table(report$issue)
message("Migrated ", length(list.files(file.path(out_dir, "indicators"))),
  " records. Report: ", report_path)
message(paste0("  ", names(counts), ": ", counts, collapse = "\n"))
