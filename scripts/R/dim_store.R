# DIM store I/O --------------------------------------------------------------
#
# Reads and writes DIM records: one YAML file per indicator under
# data/dim/indicators/. Shared by the migration, the checker and the loader.

#' Read a YAML file, keeping every sequence as a list
#'
#' yaml's default turns `[a]` into a length-1 vector, which jsonlite then
#' unboxes to a scalar. Keeping sequences as lists means they always
#' round-trip to JSON arrays, so records and the schema validate correctly.
read_dim_yaml <- function(path) {
  yaml::read_yaml(
    path,
    fileEncoding = "UTF-8",
    handlers = list(seq = function(x) as.list(x))
  )
}

dim_schema_path <- function() here::here("data", "dim", "schema.yml")

read_dim_schema <- function(path = dim_schema_path()) read_dim_yaml(path)

#' Build a validator for single DIM records from the JSON Schema
#'
#' @return A function taking a record (named list) and returning a data frame
#'   of schema errors (zero rows when valid), with at least `instancePath`,
#'   `schemaPath`, `keyword` and `message` columns.
dim_record_validator <- function(schema_path = dim_schema_path()) {
  schema_json <- jsonlite::toJSON(
    read_dim_schema(schema_path), auto_unbox = TRUE, null = "null"
  )
  v <- jsonvalidate::json_validator(schema_json, engine = "ajv", strict = FALSE)
  empty <- data.frame(
    instancePath = character(), schemaPath = character(),
    keyword = character(), message = character()
  )
  function(record) {
    ok <- v(jsonlite::toJSON(record, auto_unbox = TRUE, digits = NA),
      verbose = TRUE, greedy = TRUE)
    if (ok) empty else attr(ok, "errors")
  }
}

#' Write one DIM record as UTF-8 YAML, named by its indicator ID
write_dim_record <- function(record, dir) {
  path <- file.path(dir, paste0(record$indicator_id, ".yml"))
  # The first line points editors (Red Hat YAML extension) at the schema,
  # giving autocomplete and inline errors. Copying a record keeps it.
  write_utf8_lf(c(
    "# yaml-language-server: $schema=../schema.yml",
    yaml::as.yaml(record, line.sep = "\n")
  ), path)
}

#' Write text as UTF-8 with LF line endings, whatever the platform
#'
#' Text-mode connections on Windows turn \n into \r\n; writing bytes
#' keeps files identical across machines and diffs clean.
write_utf8_lf <- function(text, path) {
  text <- paste(text, collapse = "\n")
  if (!endsWith(text, "\n")) text <- paste0(text, "\n")
  writeBin(charToRaw(enc2utf8(text)), path)
  invisible(path)
}
