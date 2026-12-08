# Candidate model grid

Builds the grid of covariance structures to compare for one study, with
the mean model, family and estimation fixed by `...` (the arguments of
[`lmm_spec()`](lmm_spec.md) other than `design`, `resid`, `ranef`).
Every grid cell is built with [`lmm_spec()`](lmm_spec.md) itself, so a
cell the validator rejects (for example a structure that needs a visit
factor, or more visits than the data has) is listed as excluded with the
validator's own message; nothing is dropped silently.

## Usage

``` r
lmm_candidates(
  study,
  ...,
  space = NULL,
  resid = NULL,
  ranef = NULL,
  include = NULL,
  exclude = NULL
)
```

## Arguments

- study:

  An `lmm_study`.

- ...:

  Further arguments of [`lmm_spec()`](lmm_spec.md) (not `design`,
  `resid`, `ranef`). A named character vector in `correlation_time` maps
  spatial residual IDs to numeric columns (for example
  `c(SP_EXP = "ADY")`). Unlisted candidates use the regular defaults. An
  unnamed argument follows [`lmm_spec()`](lmm_spec.md) and applies to
  every candidate. Use a common analysis cohort for comparisons when the
  mapped time columns have missing values.

- space:

  Which designs to build: any of `"marginal"` (residual structures),
  `"ranef"` (random-effect structures), `"mixed"` (both). Default:
  `c("marginal", "ranef")` for Gaussian responses, `"ranef"` otherwise.

- resid, ranef:

  Structure ids to use (default: every id of the registry).

- include:

  Structure ids to keep although the data is unequally spaced.

- exclude:

  Named character vector, `c(AR1 = "reason")`: structures to leave out.

## Value

An `lmm_candidates` (`$table`, `$specs`).

## Details

Structures that assume equally spaced visits are excluded when the
observed times are unequally spaced; `include` puts them back. `exclude`
removes structures by the user's choice and needs a reason for each.

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
cands <- lmm_candidates(study, space = "marginal")
cands
#> <lmm_candidates> gaussian, REML: 5 kept, 11 excluded
#>   c001  marginal  VC                     nlme,glmmTMB
#>   c013  marginal  SP_EXP                 mmrm,nlme,glmmTMB
#>   c014  marginal  SP_GAU                 mmrm,nlme,glmmTMB
#>   c015  marginal  SP_SPH                 nlme
#>   c016  marginal  SP_LIN                 nlme
#> excluded:
#>   c002  marginal  DIAG_HET               DIAG_HET works on the visit index and needs a time_cat role.
#>   c003  marginal  CS                     CS works on the visit index and needs a time_cat role.
#>   c004  marginal  CSH                    CSH works on the visit index and needs a time_cat role.
#>   c005  marginal  AR1                    AR1 works on the visit index and needs a time_cat role.
#>   c006  marginal  ARH1                   ARH1 works on the visit index and needs a time_cat role.
#>   c007  marginal  TOEP                   TOEP works on the visit index and needs a time_cat role.
#>   c008  marginal  TOEPH                  TOEPH works on the visit index and needs a time_cat role.
#>   c009  marginal  ARMA11                 ARMA11 works on the visit index and needs a time_cat role.
#>   c010  marginal  ANTE1                  ANTE1 works on the visit index and needs a time_cat role.
#>   c011  marginal  ANTE1H                 ANTE1H works on the visit index and needs a time_cat role.
#>   c012  marginal  UN                     UN works on the visit index and needs a time_cat role.
plan <- lmm_plan(cands, engines = "nlme")
plan
#> <lmm_plan> 5 fits (0 skipped); up to 10 optimizer attempts in total; cap 200
#>   by engine: nlme = 5
#>   elapsed time per fit is recorded by lmm_fit_all()
```
