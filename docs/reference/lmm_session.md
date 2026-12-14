# Analysis session, journal and replay

A session holds the data, the journal of actions and the results of
every step. The wizard ([`lmm_wizard()`](lmm_wizard.md)) and a script
use the same actions, so a session built by hand and one built through
the wizard are interchangeable. Actions, in order: `data`, `roles`
(arguments of [`lmm_roles()`](lmm_roles.md)), `model` (arguments of
[`lmm_spec()`](lmm_spec.md) that all candidates share), `structures`
(`space`, `resid`, `ranef`, `include`, `exclude` of
[`lmm_candidates()`](lmm_candidates.md)), `plan` (`engines`, `max_fits`,
`cohort`), `fit`, `compare` (arguments of
[`lmm_compare()`](lmm_compare.md)), `select` (`id`), `diagnose` (`group`
and the arguments of [`lmm_diagnose()`](lmm_diagnose.md)), `plots`
(`which`) and `export` (`dir`, `what`).

## Usage

``` r
lmm_session(data, name = NULL)

lmm_session_do(session, action, ..., .progress = NULL, .checkpoint = NULL)

lmm_session_journal(session)

lmm_session_replay(x, data, upto = NULL, export = FALSE, .checkpoint = NULL)

lmm_session_save(session, file, include_data = FALSE)

lmm_session_load(
  file,
  data = NULL,
  upto = NULL,
  export = FALSE,
  .checkpoint = NULL
)

lmm_session_script(session)
```

## Arguments

- data:

  A data frame.

- name:

  Name recorded for the data (default: the expression passed).

- session:

  An `lmm_session`.

- action:

  One of the action names above.

- ...:

  Arguments of the action, as in the corresponding API function.

- .progress:

  Optional callback for the `fit` action, passed to
  [`lmm_fit_all()`](lmm_fit_all.md).

- .checkpoint:

  Optional local checkpoint directory for fitting. It is transient and
  omitted from the journal and generated session script. It is transient
  and is never stored in the session journal.

- x:

  A session or a journal (list of entries `list(action, args)`).

- upto:

  Replay only up to and including this action.

- export:

  Replay `export` entries too (writes files).

- file:

  File path (`.rds`).

- include_data:

  Store the data frame in the file.

## Value

`lmm_session()`, `lmm_session_do()`, `lmm_session_replay()` and
`lmm_session_load()` return an `lmm_session`; `lmm_session_script()` a
character vector (class `lmm_code`); `lmm_session_journal()` a data
frame; `lmm_session_save()` the file path, invisibly.

## Details

`lmm_session_do()` runs one action. Repeating an action with the same
arguments changes nothing (nothing is refitted); an action with new
arguments replaces its journal entry and discards the results and
entries of every later step. An action whose prerequisite is missing is
refused (`lmmlab_session_order`).

`lmm_session_replay()` rebuilds a session from a journal and the data;
`lmm_session_save()` writes the journal, the data hash and the package
versions (the data only on request, no fitted models),
`lmm_session_load()` reads it back and replays it. The data must have
the saved hash (`lmmlab_hash_mismatch`); a different R or package
version is reported as a warning (`lmmlab_version_drift`).
`lmm_session_script()` returns the whole analysis as an R script that
calls the scripting API; once a model is selected, its standalone code
(no lmmlab needed) follows as comments. `lmm_session_journal()` lists
the journal as a table.

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
s <- lmm_session(trees, name = "Loblolly")
s <- lmm_session_do(s, "roles", response = "height", subject = "Seed", time_cont = "age")
s <- lmm_session_do(s, "model", family = "gaussian")
s <- lmm_session_do(s, "structures", space = "marginal", resid = c("VC", "SP_EXP"))
lmm_session_journal(s)
#>   n     action                                                     args
#> 1 1       data                                        name = "Loblolly"
#> 2 2      roles response = "height", subject = "Seed", time_cont = "age"
#> 3 3      model                                      family = "gaussian"
#> 4 4 structures            space = "marginal", resid = c("VC", "SP_EXP")
lmm_session_script(s)
#> # lmmlab analysis script. Data: Loblolly (hash 3cdad3eb).
#> # Built with R 4.6.2, lmmlab 0.1.0, nlme 3.1.173, mmrm 0.3.19, lme4 2.1.0, glmmTMB 1.1.15.2.
#> # `data` must be that data frame.
#> library(lmmlab)
#> 
#> study <- lmm_data(data, name = "Loblolly")
#> study <- lmm_roles(study, response = "height", subject = "Seed", time_cont = "age")
#> spec <- lmm_spec(study, family = "gaussian")
#> cands <- lmm_candidates(
#>   study,
#>   family = "gaussian",
#>   space = "marginal",
#>   resid = c("VC", "SP_EXP")
#> )
file <- tempfile(fileext = ".rds")
lmm_session_save(s, file)
again <- lmm_session_load(file, data = trees)
identical(again$state$cands$table, s$state$cands$table)
#> [1] TRUE
```
