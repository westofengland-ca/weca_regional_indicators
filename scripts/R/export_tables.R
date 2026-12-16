# Combined FACT and DIM export tables ------------------------------------------
#
# The full star schema for loading into other tools: fact.csv holds every
# observation, dim.csv every DIM record (all statuses, every schema field).
# They join on indicator_id. Unlike export_views.R, which publishes joined and
# trimmed views, nothing is dropped here: subset downstream.
#
# verify_export_tables() checks the written files against the sources. It reads
# the FACT CSVs, YAML records and schema directly, not through collate_fact()
# or load_dim(), so a fault in those loaders is caught too.

#' @param fact Observations, as returned by `collate_fact()`.
#' @param dim DIM records, as returned by `load_dim()` (all statuses).
#' @return A list of two tibbles, `fact` and `dim`.
build_export_tables <- function(fact, dim) {
  list(
    # observation_id is left out: it is a row number, so it changes when data is
    # added. The stable key is indicator_id + period_end.
    fact = fact |>
      dplyr::select(!dplyr::any_of("observation_id")) |>
      dplyr::arrange(indicator_id, period_end),
    dim = dim |>
      dplyr::mutate(
        priority = priority |> stringr::str_remove("^Priority ") |> as.integer(),
        implemented = indicator_id %in% fact$indicator_id
      ) |>
      dplyr::select(!include) |>
      dplyr::relocate(implemented, .after = status) |>
      dplyr::relocate(priority_description, .after = priority) |>
      dplyr::arrange(indicator_id)
  )
}

#' Write fact.csv and dim.csv to `dir` as UTF-8 CSV (LF line endings, empty
#' cells for missing values, ISO dates).
write_export_tables <- function(tables, dir) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  paths <- file.path(dir, c("fact.csv", "dim.csv"))
  purrr::walk2(tables[c("fact", "dim")], paths, \(tbl, path) {
    readr::write_csv(tbl, path, na = "", eol = "\n")
  })
  invisible(paths)
}

#' Check exported fact.csv and dim.csv against the source files
#'
#' @param dir Directory holding the exported files.
#' @return A tibble with one row per check: `check`, `passed`, and `detail`
#'   (the offending items, empty when passed).
verify_export_tables <- function(dir,
                                 dim_dir = here::here("data", "dim"),
                                 fact_dir = here::here("data", "fact")) {
  fact <- read_csv_text(file.path(dir, "fact.csv"))
  dim <- read_csv_text(file.path(dir, "dim.csv"))

  dplyr::bind_rows(
    verify_fact(fact, fact_dir),
    verify_dim(dim, dim_dir, fact_dir),
    export_check("every FACT indicator has a DIM row",
      setdiff(fact$indicator_id, dim$indicator_id))
  )
}

verify_fact <- function(fact, fact_dir) {
  source <- list.files(fact_dir, "\\.csv$", full.names = TRUE) |>
    purrr::map(\(path) read_csv_text(path, na = c("", "NA"))) |>
    purrr::list_rbind()

  columns <- export_check("FACT columns match the source files",
    differing_names(names(source), names(fact)))
  if (!columns$passed) return(columns)

  # Pair rows on every column but value, which must match exactly as text.
  # Values are compared as numbers with a tiny relative tolerance: readr parses
  # some 17-digit decimals one floating-point step (about 2e-16) off.
  paired <- dplyr::full_join(
    dplyr::mutate(source, in_source = TRUE),
    dplyr::mutate(fact, in_export = TRUE),
    by = setdiff(names(source), "value"),
    suffix = c("_source", "_export"),
    relationship = "many-to-many"
  )
  key <- \(tbl) paste(tbl$indicator_id, tbl$period_end)

  dplyr::bind_rows(
    columns,
    export_check("FACT row count matches the source files",
      if (nrow(fact) != nrow(source)) paste(nrow(fact), "exported,", nrow(source), "in source")),
    export_check("FACT key (indicator_id, period_end) is unique",
      key(fact)[duplicated(key(fact))]),
    export_check("every source observation is exported, dates unchanged",
      key(dplyr::filter(paired, is.na(in_export)))),
    export_check("no exported observation is absent from the source",
      key(dplyr::filter(paired, is.na(in_source)))),
    export_check("every FACT value matches its source (relative tolerance 1e-12)",
      paired |>
        dplyr::filter(in_source, in_export, !same_value(value_source, value_export)) |>
        key())
  )
}

# TRUE where two text numbers agree, counting two missing values as agreeing.
same_value <- function(x, y, tolerance = 1e-12) {
  x <- as.double(x)
  y <- as.double(y)
  dplyr::coalesce(abs(x - y) <= tolerance * abs(x), is.na(x) & is.na(y))
}

verify_dim <- function(dim, dim_dir, fact_dir) {
  schema <- read_dim_schema(file.path(dim_dir, "schema.yml"))
  fields <- names(schema$properties)
  derived <- c("implemented", "priority_description")

  columns <- export_check("DIM columns are the schema fields plus derived ones",
    differing_names(c(fields, derived), names(dim)))
  if (!columns$passed) return(columns)

  paths <- list.files(file.path(dim_dir, "indicators"), "\\.yml$", full.names = TRUE)
  records <- paths |>
    purrr::map(read_dim_yaml) |>
    purrr::set_names(fs::path_ext_remove(basename(paths)))
  ids <- names(records)

  # One row per record and field, so each mismatch can be named.
  source_cells <- records |>
    purrr::imap(\(record, id) tibble::tibble(
      indicator_id = id,
      field = names(record),
      source = purrr::map_chr(record, as.character)
    )) |>
    purrr::list_rbind()
  mismatches <- dim |>
    dplyr::mutate(id = indicator_id) |>
    dplyr::select(id, dplyr::all_of(fields)) |>
    tidyr::pivot_longer(!id, names_to = "field", values_to = "exported",
      values_drop_na = TRUE) |>
    dplyr::full_join(source_cells, by = dplyr::join_by(id == indicator_id, field)) |>
    dplyr::filter(!purrr::map2_lgl(exported, source, identical))

  # Rebuild each record from the CSV and validate it as if it were YAML.
  validate <- dim_record_validator(file.path(dim_dir, "schema.yml"))
  is_integer <- purrr::map_lgl(schema$properties, \(p) identical(p$type, "integer"))
  invalid <- dim |>
    dplyr::select(dplyr::all_of(fields)) |>
    dplyr::mutate(dplyr::across(dplyr::all_of(fields[is_integer]), as.integer)) |>
    purrr::transpose() |>
    purrr::map(\(record) purrr::discard(record, is.na)) |>
    purrr::keep(\(record) nrow(validate(record)) > 0) |>
    purrr::map_chr("indicator_id")

  lookup <- read_csv_text(file.path(dim_dir, "lookups", "priorities.csv"))
  wrong_description <- dim |>
    dplyr::anti_join(lookup, by = dplyr::join_by(priority, priority_description))
  has_fact <- fs::path_ext_remove(list.files(fact_dir, "\\.csv$"))

  dplyr::bind_rows(
    columns,
    export_check("DIM has exactly one row per YAML record",
      c(differing_names(ids, dim$indicator_id),
        dim$indicator_id[duplicated(dim$indicator_id)])),
    export_check("every DIM value matches its YAML record",
      paste(mismatches$id, mismatches$field)),
    export_check("every exported DIM row is valid against schema.yml", invalid),
    export_check("priority descriptions match the lookup", wrong_description$indicator_id),
    export_check("implemented is TRUE exactly where a FACT file exists",
      differing_names(has_fact, dim$indicator_id[dim$implemented == "TRUE"]))
  )
}

# Everything as text, untrimmed, so comparison sees what is in the file.
read_csv_text <- function(path, na = "") {
  readr::read_csv(path, na = na, trim_ws = FALSE, progress = FALSE,
    col_types = readr::cols(.default = readr::col_character()))
}

differing_names <- function(x, y) union(setdiff(x, y), setdiff(y, x))

export_check <- function(check, problems = character()) {
  problems <- unique(problems)
  tibble::tibble(
    check = check,
    passed = length(problems) == 0,
    detail = stringr::str_flatten_comma(problems)
  )
}
