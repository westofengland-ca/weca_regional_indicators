# Regenerate the DIM field reference from the schema, from the repo root:
#   Rscript scripts/R/build_dim_schema_doc.R
#
# Run after any change to data/dim/schema.yml and commit docs/dim-schema.md.

source(here::here("scripts", "R", "dim_schema_doc.R"))

write_utf8_lf(dim_schema_doc(), dim_schema_doc_path())
message("Wrote ", dim_schema_doc_path())
