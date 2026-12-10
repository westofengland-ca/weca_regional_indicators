# DIM records live as one YAML file per indicator in git

DIM records move out of `indicators-master.xlsx` (committed to git and also on
SharePoint, with no clear master) into one YAML file per indicator under
`data/dim/indicators/`. CI and the render need to read DIM data without
credentials, which rules out SharePoint, and PR review needs readable diffs,
which rules out the workbook, SQLite and DuckDB. One file per indicator rather
than a single CSV avoids merge conflicts between analysts and removes the
temptation to edit in Excel; at about 70 records, a database's query
convenience is worth nothing.

## Consequences

- The xlsx is deleted from the repo after migration (git history keeps it), and
  the SharePoint copy is replaced by a notice pointing at the repo.
- No Excel export is generated. A read-only workbook would be edited and sent
  back, recreating the two-masters problem. Revisit only if a named consumer
  needs one.
- Combined FACT + DIM exports are CSV only, published on GitHub Pages. Parquet
  and the WECA Open Data portal are future work; the portal can harvest the
  stable CSV URL.
- The migration from the xlsx applies only lossless, reported transforms
  (`"Priority 1"` → `1`, Excel date serials → ISO dates, `TBC` → null). Real
  data fixes are made in the new store by PR, never in the workbook.
