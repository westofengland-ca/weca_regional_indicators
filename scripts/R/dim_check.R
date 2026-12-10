# DIM checker ----------------------------------------------------------------
#
# check_dim() is the one place DIM rules are applied. The loader, the
# validation CLI and CI all call it. It returns findings rather than
# stopping, so callers decide what an error means for them.

source(here::here("scripts", "R", "dim_store.R"))

#' Check the DIM store against the schema
#'
#' @param dim_dir DIM store directory (holding `indicators/`).
#' @param fact_dir Directory of FACT files.
#' @return A tibble with one row per finding: `severity` ("error" or
#'   "warning"), `rule`, `indicator_id` and `message`. Zero rows when clean.
check_dim <- function(dim_dir, fact_dir) {
  schema <- read_dim_schema()
  validate <- dim_record_validator()
  paths <- list.files(file.path(dim_dir, "indicators"), "\\.yml$", full.names = TRUE)

  out <- lapply(paths, \(path) {
    id <- sub("\\.yml$", "", basename(path))
    record <- tryCatch(read_dim_yaml(path), error = \(e) e)
    if (inherits(record, "error")) {
      return(findings("error", "parse", id,
        paste("Not valid YAML:", conditionMessage(record))))
    }
    if (is.character(record$indicator_id) && length(record$indicator_id) == 1L) {
      id <- record$indicator_id
    }
    rbind(
      schema_findings(validate(record), id, schema),
      catalogue_findings(record, id, schema)
    )
  })
  do.call(rbind, c(list(findings()), out))
}

# JSON Schema has no warning severity, so the catalogue-critical fields are
# listed in a schema annotation and checked here (ADR-0005).
catalogue_findings <- function(record, id, schema) {
  if (!identical(record$status, "adopted")) return(findings())
  wanted <- unlist(schema$`x-warn-if-missing-when-adopted`)
  missing <- wanted[!wanted %in% names(record)]
  if (length(missing) == 0L) return(findings())
  findings("warning", "catalogue_field_missing", id,
    paste0(missing, ": missing (needed for the indicator catalogue)"))
}

# Turn ajv errors for one record into findings with analyst-readable messages.
schema_findings <- function(errs, id, schema) {
  errs <- errs[errs$keyword != "if", , drop = FALSE]
  if (nrow(errs) == 0L) return(findings())
  field <- sub("^/", "", errs$instancePath)
  missing <- errs$keyword == "required"
  field[missing] <- errs$params$missingProperty[missing]
  message <- paste0(field, ": ", errs$message)
  enum <- errs$keyword == "enum"
  message[enum] <- vapply(field[enum], \(f) paste0(
    f, ": must be one of ",
    paste(unlist(schema$properties[[f]]$enum), collapse = ", ")
  ), "")
  units <- errs$schemaPath == "#/then/properties/units/pattern"
  message[units] <- "units: must be a single measure (not TBC, no 'and', no comma)"
  rule <- ifelse(errs$schemaPath == "#/then/required", "required_when_adopted",
    ifelse(units, "units_single_measure", "schema"))
  findings("error", rule, id, message)
}

findings <- function(severity = character(), rule = character(),
                     indicator_id = character(), message = character()) {
  tibble::tibble(
    severity = severity, rule = rule,
    indicator_id = indicator_id, message = message
  )
}
