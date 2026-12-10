# Analysts edit YAML directly; no editing app at first

The editors are the chapter analysts, who already commit R code and edit a few
records a quarter. Rather than build a Shiny editor, they edit the YAML in
Positron/VS Code with a JSON Schema giving inline validation and autocomplete,
and a CI check enforces the same rules on every PR. A form only pays for itself
if people who never use git need to edit; that is not the case now. Because no
app is built, the question of adding a Python app toolchain does not arise; the
repo stays R-only for DIM tooling.

## Considered options

- **Local Shiny editor** (the original leading option): rejected for now. It
  duplicates what schema-aware editors already give git-capable users, and a
  guided-commit flow would need `gert` authentication on Windows.
- **Hosted app**: rejected. It needs hosting, login and its own audit trail,
  all of which git already provides.

Revisit if non-git colleagues need to propose edits.
