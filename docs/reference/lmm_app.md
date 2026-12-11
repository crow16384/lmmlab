# Interactive application

A Shiny application for the whole analysis: data, roles, model,
covariance structures, plan and fit, comparison and selection,
diagnostics, and the script of the analysis. It calls the same functions
as the scripting API through [`lmm_session_do()`](lmm_session.md), so
the analysis built in the app is a session journal: the last tab shows
it as an R script and offers it for download, with optional data. The
analysis starts with the required Analysis goal. After diagnostics, the
Script and export tab offers an HTML decision report. Restore a saved
journal with data from Analysis goal or restore it from Data. Journals
without data need the original data source. Restoration replays the
analysis through the saved step. Every covariance structure has an
explanation (formula, number of parameters, when to use it, what to
watch for), and the atlas tab draws the matrix a structure implies for
parameters you choose.

## Usage

``` r
lmm_app(data = NULL, name = NULL, start = c("data", "atlas"))

lmm_run(..., viewer = c("pane", "window"))

lmm_addin()

lmm_addin_atlas()
```

## Arguments

- data:

  Optional data frame to start with. Without it the Data tab offers the
  data frames of the R session, a file or an example.

- name:

  Name recorded for `data`.

- start:

  Open the analysis at Analysis goal (`"data"`, the default) or open the
  atlas (`"atlas"`).

- ...:

  Passed to `lmm_app()`.

- viewer:

  `"pane"` (the Viewer pane of RStudio) or `"window"` (default; the
  RStudio viewer window or the browser).

## Value

`lmm_app()` returns a Shiny app object. `lmm_run()` runs it.
`lmm_addin()` and `lmm_addin_atlas()` are the RStudio addins (menu
Addins).

## Details

The packages shiny and bslib are needed; they are suggested, not
required.

## Examples

``` r
if (interactive()) lmm_run()
```
