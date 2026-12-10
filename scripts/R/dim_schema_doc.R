# Field reference generated from the DIM schema ----------------------------------
#
# dim_schema_doc() renders data/dim/schema.yml as markdown for analysts. The
# committed copy lives at docs/dim-schema.md; validate_dim.R fails if it is
# out of date. Regenerate with: Rscript scripts/R/build_dim_schema_doc.R

source(here::here("scripts", "R", "dim_store.R"))

dim_schema_doc_path <- function() here::here("docs", "dim-schema.md")

#' @return Character vector of markdown lines.
dim_schema_doc <- function(schema = read_dim_schema()) {
  always <- unlist(schema$required)
  adopted <- unlist(schema$then$required)
  warn <- unlist(schema$`x-warn-if-missing-when-adopted`)

  rows <- vapply(names(schema$properties), \(f) {
    p <- schema$properties[[f]]
    allowed <- if (!is.null(p$enum)) {
      paste(vapply(unlist(p$enum), \(v) paste0("`", v, "`"), ""), collapse = ", ")
    } else if (!is.null(p$pattern)) {
      paste0("pattern `", p$pattern, "`")
    } else if (!is.null(p$minimum) || !is.null(p$maximum)) {
      paste(c(if (!is.null(p$minimum)) paste(">=", p$minimum),
        if (!is.null(p$maximum)) paste("<=", p$maximum)), collapse = ", ")
    } else {
      ""
    }
    required <- if (f %in% always) {
      "Always"
    } else if (f %in% adopted) {
      "When adopted"
    } else if (f %in% warn) {
      "Warning if missing when adopted"
    } else {
      ""
    }
    desc <- gsub("\\s+", " ", trimws(p$description %||% ""))
    paste0("| `", f, "` | ", p$type, " | ", md_escape(allowed), " | ",
      required, " | ", md_escape(desc), " |")
  }, "")

  units_rule <- schema$then$properties$units$pattern

  c(
    "# DIM field reference",
    "",
    "<!-- Generated from data/dim/schema.yml by scripts/R/build_dim_schema_doc.R.",
    "     Do not edit by hand: change the schema and regenerate. -->",
    "",
    "One YAML file per indicator in `data/dim/indicators/`, named",
    "`{indicator_id}.yml`. Fields appear in the order below; leave a field out",
    "rather than writing an empty value.",
    "",
    "**Required** column:",
    "",
    "- **Always**: every record, whatever its status.",
    "- **When adopted**: required once `status` is `adopted`; the report renders these.",
    "- **Warning if missing when adopted**: catalogue fields. Missing values are",
    "  reported as warnings, not errors, until every adopted record has them.",
    "",
    "| Field | Type | Allowed values | Required | Description |",
    "|---|---|---|---|---|",
    unname(rows),
    "",
    "## Rules beyond single fields",
    "",
    paste0("- Adopted `units` must be a single measure (pattern `",
      md_escape(units_rule), "`): not `TBC`, no \"and\", no comma."),
    "- The file name must match `indicator_id`, and IDs must be unique.",
    "- The digit after `RI_` in the ID must equal `priority`.",
    "- Adopted indicators in the same priority need different `order_within_priority` values.",
    "- Every FACT file in `data/fact/` needs a DIM record.",
    "- Warnings: an adopted indicator with no FACT file (planned); a FACT file for",
    "  a proposed or retired indicator.",
    "",
    "Check everything with `Rscript scripts/R/validate_dim.R`."
  )
}

md_escape <- function(x) gsub("|", "\\|", x, fixed = TRUE)

#' TRUE when the committed reference matches the schema (line endings ignored).
dim_schema_doc_current <- function(path = dim_schema_doc_path()) {
  if (!file.exists(path)) return(FALSE)
  committed <- sub("\r$", "", readLines(path, encoding = "UTF-8", warn = FALSE))
  identical(committed, dim_schema_doc())
}
