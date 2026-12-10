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

  parsed <- list()
  out <- lapply(paths, \(path) {
    id <- sub("\\.yml$", "", basename(path))
    record <- tryCatch(read_dim_yaml(path), error = \(e) e)
    if (inherits(record, "error")) {
      return(findings("error", "parse", id,
        paste("Not valid YAML:", conditionMessage(record))))
    }
    parsed[[basename(path)]] <<- record
    stem <- id
    if (is.character(record$indicator_id) && length(record$indicator_id) == 1L) {
      id <- record$indicator_id
    }
    mismatch <- if (!identical(stem, id)) {
      findings("error", "filename_mismatch", id, paste0(
        "file is named ", stem, ".yml; rename it to ", id, ".yml"))
    }
    rbind(
      schema_findings(validate(record), id, schema),
      catalogue_findings(record, id, schema),
      mismatch
    )
  })
  do.call(rbind, c(list(findings()), out, list(store_findings(parsed, fact_dir))))
}

# Rules that need every record at once, or the FACT files.
# `records` is a list of parsed records named by file name.
store_findings <- function(records, fact_dir) {
  field <- \(f, na) vapply(unname(records), \(r) {
    v <- r[[f]]
    # Wrong types are reported by the schema; treat them as absent here.
    if (length(v) == 1L && is.atomic(v) && typeof(v) == typeof(na)) v else na
  }, na)
  ids <- field("indicator_id", NA_character_)
  files <- names(records)

  priority <- field("priority", NA_integer_)
  id_digit <- suppressWarnings(as.integer(sub("^RI_([0-9]).*", "\\1", ids)))
  bad_prio <- !is.na(id_digit) & !is.na(priority) & id_digit != priority

  # Summary tables sort adopted indicators by position within priority.
  order <- field("order_within_priority", NA_integer_)
  adopted <- field("status", NA_character_) %in% "adopted" & !is.na(order)
  slot <- paste(priority, order)
  clash <- adopted & slot %in% slot[adopted][duplicated(slot[adopted])]

  fact_ids <- sub("\\.csv$", "", list.files(fact_dir, "\\.csv$"))
  orphan <- setdiff(fact_ids, ids)
  status <- field("status", NA_character_)
  has_fact <- ids %in% fact_ids
  planned <- status %in% "adopted" & !has_fact
  unadopted <- status %in% c("proposed", "retired") & has_fact

  dup <- ids[!is.na(ids) & duplicated(ids)]
  rbind(
    findings(),
    do.call(rbind, lapply(unique(dup), \(id) {
      findings("error", "duplicate_id", id, paste0(
        "indicator_id appears in more than one file: ",
        paste(files[ids %in% id], collapse = ", ")))
    })),
    findings("error", rep("priority_mismatch", sum(bad_prio)), ids[bad_prio], paste0(
      "priority is ", priority[bad_prio], " but the ID says priority ", id_digit[bad_prio])),
    findings("error", rep("duplicate_order", sum(clash)), ids[clash], vapply(which(clash), \(i) {
      paste0("order_within_priority ", order[i], " in priority ", priority[i],
        " is shared with ", paste(setdiff(ids[clash & slot == slot[i]], ids[i]), collapse = ", "))
    }, "")),
    findings("error", rep("fact_without_dim", length(orphan)), orphan,
      paste0("FACT file has no DIM record; add data/dim/indicators/", orphan, ".yml")),
    findings("warning", rep("planned", sum(planned)), ids[planned],
      rep("adopted but not yet implemented (no FACT file)", sum(planned))),
    findings("warning", rep("fact_not_adopted", sum(unadopted)), ids[unadopted],
      paste0("has a FACT file but status is ", status[unadopted]))
  )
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
