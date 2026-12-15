# R package management

The project uses `renv` so that everyone, and CI, runs the same package versions.

| File | Role |
|---|---|
| `DESCRIPTION` | The packages the project needs. Edited by hand. |
| `renv.lock` | Exact versions of those packages and their dependencies. Written by `renv`. |
| `.Rprofile` | Sets the package repository to a dated Posit snapshot. |

`renv` is in `explicit` mode: it locks what `DESCRIPTION` lists under `Imports`, plus dependencies, and ignores anything else in your library.

## Analysts

Use R 4.5.x and run:

```r
renv::restore()
```

Run it again whenever `renv.lock` changes. Don't run `renv::init()` or `renv::snapshot()`. If you need a new package, ask the project lead.

### Editor and AI tools

VS Code needs `languageserver` and `httpgd`; the `btw` MCP server in `.mcp.json` needs `btw`. They are listed under `Suggests`, so they are never locked. Install them yourself:

```r
renv::install(c("languageserver", "httpgd", "btw"))
```

`renv::restore(clean = TRUE)` removes them again; plain `renv::restore()` does not.

## Project lead

### Add a package

1. Add it to `Imports` in `DESCRIPTION`.
2. Run `renv::install("pkg")`, then `renv::snapshot()`.
3. Check `git diff renv.lock` shows only that package and its dependencies.
4. Commit `DESCRIPTION` and `renv.lock` together.

To remove one, delete it from `Imports` and run `renv::snapshot()`.

### Update everything

Do this deliberately, once or twice a year, on its own branch.

1. Change the date in the repository URL in `.Rprofile`, and restart R.
2. Run `renv::update()`, then `renv::snapshot()`. Check that the URL in `renv.lock` has the new date.
3. Run `Rscript tests/run_tests.R`.
4. Render the book with the freeze cache cleared, then the deck. A normal render can pass on cached results without running any chart code.

Everything moves to one date together because Posit builds Windows binaries for the versions current on that date. Mixing dates can mean compiling from source, which needs Rtools.

Treat a new R minor version (4.6, say) the same way, and change `r-version` in both GitHub workflows and the setup guides too.

## Packages to know about

- **`plotly`** is declared but not yet used. It keeps interactive charts possible. Two things to handle when that starts: `ggplotly()` ignores the line widths set in `theme_weca()`, so they need setting explicitly; and the presentation deck needs a static PNG for every chart with `fig-alt`.
- **`fingertipsR`** is pinned to a GitHub commit, the only package not from the Posit repository. Restoring it needs access to GitHub. It also brings in `shiny`.
