# Kickoff prompt: controlled management of DIM and FACT data

Paste everything below the line into a fresh Claude Code session at the repo root.

---

We're going to plan and build a better way to manage this repo's indicator
**dimension (DIM)** data, and to export views that combine it with the **FACT**
data. Use the Matt Pocock skills workflow for the whole job. Don't write any
code until the spec and tickets exist.

## Workflow

Run these stages in order. Each one produces something the next one uses.

1. **`/grill-with-docs`**: interview me about the requirements and open
   decisions below. Record the vocabulary in `CONTEXT.md` and each decision as
   an ADR in `docs/adr/` as we settle it. Neither exists yet, so create them.
   Read `docs/agents/domain.md` first.
2. **`/prototype`** (optional): if the editing UI or the storage model is still
   unclear after grilling, build a throwaway prototype to settle it. Delete it
   afterwards.
3. **`/to-spec`**: write up the agreed design as a spec in GitHub Issues
   (`westofengland-ca/weca_regional_indicators`, see
   `docs/agents/issue-tracker.md`).
4. **`/to-tickets`**: split the spec into tracer-bullet tickets with their
   blocking edges. Apply the labels in `docs/agents/triage-labels.md`.
5. **`/implement`**: work through the tickets one branch at a time. Use `/tdd`
   for validation and export logic, and `/code-review` before each PR.

## Current state (verified 2026-12-10)

### FACT data: works, leave it alone

- Each indicator script calls `build_fact()` then `save_fact()`
  (`scripts/R/fact_helpers.R`), which writes
  `data/fact/{indicator_id}.csv` with the columns `indicator_id, period_start,
  period_end, value, last_updated`.
- `collate_fact()` and `build_reporting_view()` (`scripts/R/collate_fact.R`,
  `scripts/R/reporting_table.R`) bind and summarise these files at render time.
- There are 48 FACT files at the moment.

### DIM data: the problem

- All DIM data lives in `data/common_project_data/indicators-master.xlsx`,
  which is committed to git. A copy also lives on SharePoint
  (`indicators-master.url`), so it isn't clear which copy is the master.
- `scripts/R/dim_data.R` reads the `indicators` sheet with
  `read_excel(range = "A2:AP100")`. Row 1 holds display names and row 2 holds
  snake_case names. It filters to `include == TRUE` and exposes the result as
  `core_dim_data_tbl`. The report's summary tables (`summary_tables.R`) and
  `format_indicator_summary()` depend on it.
- There are 67 indicator rows and 42 columns. 53 of the rows have
  `include = TRUE`.
- Validation is weak. Excel dropdowns cover some fields. `valid_unit_types` is
  hard-coded in `dim_data.R` and duplicated by hand in the `Reference` sheet.
  The only check run at load time is `unit_type %in% valid_unit_types`.
- The **`Schema` sheet is stale.** It documents `dim_indicator` and
  `fact_indicator_observation` tables that no longer match reality. Don't
  treat it as a source of truth.
- Data problems found in the current workbook (the import must report these,
  not hide them):
  - Six indicators have `include = TRUE` but no FACT file:
    `RI_3D1_planning_on_time`, `RI_3E1_area_satisfaction_xref`,
    `RI_4B1_employment_rate_16_64`, `RI_4B4_neet_18_24`,
    `RI_6D2_life_expectancy_gap`, `RI_6D3_healthy_life_expectancy`.
  - 9 rows have no `unit_type`.
  - `priority` is stored as `"Priority 1"` and parsed with a regex.
    `expected_next_release` holds Excel date serials (`"46133"`). Several
    picklist fields (`source_geography`, `frequency`,
    `geographic_aggregation_method`, and others) are mostly blank or contain
    `TBC`.
- An indicator counts as **implemented** if it has a FACT file in `data/fact/`.
  Rows without one are planned indicators, not errors. The design has to
  represent both states.

## Requirements

### Must have

1. **One source of truth for DIM data.** It must live somewhere that version
   control can track and the CI render (`.github/workflows/publish.yml`) can
   read without credentials. It replaces the xlsx as the master copy.
2. **Controlled editing by analysts.** A simple CRUD process that analysts can use
   to create, read, update and retire indicator records without touching the
   storage format directly. "Controlled" means at least:
   - a schema enforced on every write: types, enumerations, required fields,
     and ID format/uniqueness
   - a record of who changed what and when
   - edits that can't silently break the report render
3. **A single schema definition.** This one definition drives app validation,
   R-side load checks and generated documentation. It replaces the stale
   `Schema` sheet and the hand-maintained `valid_unit_types`/`Reference`
   lists.
4. **One-off migration from the xlsx.** A repeatable import script that loads
   the current workbook into the new store and outputs a data-quality report
   covering the issues above. It must not fix data silently.
5. **Combined FACT + DIM export views.** At minimum, a CSV export of
   observations joined to indicator metadata, plus a "latest value per
   indicator" view. Exports must be reproducible from the repo, from the
   command line and/or the app.
6. **Referential integrity checks.** These cover FACT files with no DIM row,
   included DIM rows with no FACT file (as a warning, given the
   implemented/planned distinction), and duplicate IDs. They run in CI or at
   render time.
7. **Minimal change to the analysis workflow.** `build_fact()`, `save_fact()`
   and the FACT CSV format stay as they are. `core_dim_data_tbl` keeps its
   column names and semantics, so chapters and `summary_tables.R` need no
   changes. Only the loader inside `dim_data.R` should change.

### Should have

- Field-level guidance in the app: definitions, and allowed values for each
  field.
- Required-ness that depends on status. For example, the fields the
  `Reference` sheet marks "Critical" become mandatory once an indicator moves
  past a given readiness/pipeline status.
- A way for non-developer analysts to propose edits that someone reviews
  before they land.

### Out of scope

- Changing how FACT data is produced, or moving it into a database.
- Rewriting chapters or the GT summary-table renderers.
- Multi-geography or breakdown dimensions. These are worth noting in an ADR
  as future work, but don't build them now.

## Leading option: YAML files in git, plus a local Shiny editor

This is the starting position for grilling. It isn't a decision. Test it
against the open decisions below, and replace any part that doesn't hold up.

**Why files in git:** the current workflow means editing the xlsx on
SharePoint and copying it back by hand, because R can't read SharePoint. CI
can't read it either. Files in the repo remove that round trip, and git
provides history, review and an audit trail for free.

### Layout

```
data/dim/
  schema.yml                      # fields, types, enums, required rules, help text
  lookups/priorities.csv          # priority, priority_description
  indicators/{indicator_id}.yml   # one file per indicator, like data/fact/
```

- **One YAML file per indicator:** this gives small diffs and no merge
  conflicts between analysts editing different indicators. YAML handles the
  long free-text fields better than CSV cells, and nobody will be tempted to
  open it in Excel.
- **`priority`:** an integer that refers to `lookups/priorities.csv`, so the
  regex parsing goes.

### Components

1. **`schema.yml`:** the only definition of the fields. The `validate_dim()`
   function reads it and is called by the loader, the app and CI. A generated
   `docs/dim-schema.md` replaces the stale `Schema` sheet and the hard-coded
   `valid_unit_types`.
2. **Loader:** `dim_data.R` reads `data/dim/indicators/*.yml` and joins the
   priority lookup. It returns `core_dim_data_tbl` with the same columns as
   today. Nothing else in the analysis workflow changes.
3. **Shiny editor (`apps/dim_editor/`), run locally:**
   - a reactable list with filters and an implemented/planned flag, taken from
     whether a FACT file exists
   - an edit form built from `schema.yml`: dropdowns for enumerations, text
     areas for free text, help text inline
   - on save, it validates, writes the YAML file and shows the diff
   - committing starts simple (the analyst commits in Positron or GitHub
     Desktop). A later option is guided: the app branches, commits and pushes
     using `gert` under the analyst's git identity.
   - No hosting and no login. Git identity is the "who", and git history is
     the audit trail.
4. **Control:** a PR check runs `scripts/R/validate_dim.R` (schema rules and
   referential integrity) on changes under `data/dim/` or `data/fact/`. Branch
   protection requires that check to pass, plus review, and `CODEOWNERS` sets
   the approvers for `data/dim/`. That gives three gates: the form, CI, and a
   human reviewer.
5. **Exports:** `scripts/R/export_views.R` writes `indicators_long.csv` (FACT
   joined to DIM) and `indicators_latest.csv`. The publish workflow copies them
   into `_output/data/`, which gives other applications a stable GitHub Pages
   URL that refreshes on every merge to `main`. An Excel workbook, if anyone
   still wants one, is generated here as a read-only export.
6. **Migration:** a one-off `migrate_xlsx_to_dim.R` writes the YAML files and
   a data-quality report. After that, the SharePoint xlsx is archived.

### Dependencies

`shiny`, `bslib`, `reactable`, `DT` and `yaml` are already in `renv.lock`.
The only new package would be `gert`, and only if the guided-commit option is
built.

### Weak points to probe

- **Is a form needed at all?** A JSON Schema version of `schema.yml` would
  give in-editor validation and autocomplete for YAML in Positron/VS Code,
  with CI still enforcing the rules. Establish who the editors are and how
  comfortable they are with editing text, then decide whether Shiny is worth
  building.
- **Required fields must depend on status** (readiness/pipeline), or a new
  planned indicator can't be saved.
- **Project-tracking columns** (`pipeline_status`, `analyst`,
  `last_updated_register`) may belong in GitHub Issues, not in the DIM store.
- **Guided commits** mean `gert` has to authenticate on Windows (through Git
  Credential Manager) and the app has to handle a failed push.

## Open decisions to grill

Challenge my assumptions on each of these. Don't default.

- **Storage:** a CSV/YAML file per indicator in git, a single CSV, SQLite, or
  DuckDB. Weigh git diffability and PR review against query convenience, and
  consider what CI can read.
- **App stack:** the book is R-only (see `CLAUDE.md`), which points to Shiny.
  But `pyproject.toml`/`uv` already exist. Decide whether a second toolchain
  is justified, and record that as an ADR either way.
- **Hosting and access:** whether the app runs locally from the repo or is
  hosted, and if hosted, where. Cover how authentication and the audit trail
  work in each case.
- **How edits reach `main`:** direct commits, the app opening a PR, or a
  review step.
- **What happens to the xlsx and the SharePoint copy:** delete, archive, or
  regenerate as a read-only export for colleagues who want Excel.
- **DIM normalisation:** whether `priority` and `priority_description`
  should become their own lookup table, and whether every enumeration should.
- **Which of the 42 columns are still in use.** Several look like project
  tracking (`pipeline_status`, `analyst`, `last_updated_register`) rather than
  indicator metadata. Decide whether they belong in this store.
- **Export formats and destinations** beyond CSV, for example Parquet or the
  WECA Open Data portal.
- **How to handle the data problems listed above:** fix them in the xlsx
  before migrating, or fix them in the new store afterwards.

## Constraints

- Windows dev machines: always specify UTF-8 explicitly, and use `here::here()`
  for paths in R.
- `renv` is surgical: add packages with `renv::record()`, never take a full
  snapshot.
- Don't commit `data/raw/` or the `~$` Excel lock files.
- British English throughout.
- Read `CLAUDE.md` and `docs/agents/*.md` before starting.
