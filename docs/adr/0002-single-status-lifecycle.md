# One editorial status; implemented is derived

The workbook carried three overlapping lifecycle signals: `include`,
`data_readiness_status` and (implicitly) whether a FACT file exists. We replace
`include` with a single `status` of `proposed`, `adopted` or `retired`, and
never store "implemented": it is derived from the presence of a FACT file, so it
cannot drift. Data availability (available / in development / gap) is kept as a
separate optional field because it describes the source, not our decision.

## Consequences

- The loader derives `include = status == "adopted"`, so `core_dim_data_tbl`
  keeps its existing semantics.
- Records are retired, never deleted.
- Required fields depend on status: a proposed record may be sparse; an adopted
  one must be complete. An adopted indicator with no FACT file is reported as
  planned (a warning, not an error).
