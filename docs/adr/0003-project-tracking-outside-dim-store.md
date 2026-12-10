# Project tracking stays out of the DIM store

The workbook mixed indicator metadata with project tracking. `pipeline_status`
was "Not started" on every row, and `code_script_reference`,
`output_table_chart_reference` and `last_updated_register` were empty. These are
dropped rather than migrated: work status belongs in GitHub Issues, and git
history records when a DIM record last changed. `analyst` is kept, renamed
`owner`, because who is responsible for an indicator is a fact about the
indicator, not a task.
