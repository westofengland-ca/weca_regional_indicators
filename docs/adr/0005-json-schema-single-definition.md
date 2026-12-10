# JSON Schema is the single definition of a DIM record

`data/dim/schema.yml` is a JSON Schema (authored in YAML). It is the only
definition of DIM fields, types, enumerations, help text and required rules.
Editors use it directly for autocomplete and inline errors, R validates against
it with `jsonvalidate` (ajv engine; added to `renv.lock` with `testthat`), and the field
reference docs are generated from its `description`s and `enum`s. We rejected a
custom schema format plus a generator: it would be one more thing to maintain
and keep in step with the editor schema. Checks that span records or files
(filename = ID, unique ordering, FACT integrity) live in R, not the schema.

## Consequences

- Required fields depend on status via `if/then`. Adopted records have two
  tiers: render-required fields are errors; catalogue-critical fields
  (definition, source name, source geography, frequency, data availability)
  are warnings until backfilled, then promoted to errors by editing the
  schema.
- `units` stays free text (one-off units are genuine); adopted records may not
  use `TBC`, `and` or a comma.
