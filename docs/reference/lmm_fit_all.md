# Fit every job of a plan

Runs [`lmm_fit_ladder()`](lmm_fit_ladder.md) for each planned job in
plan order, one after another, each fit independent of the others. The
result table is sorted by job and contains no timings, so two runs on
the same data give an identical table; elapsed seconds are kept
separately (`$seconds`).

## Usage

``` r
lmm_fit_all(plan, study, progress = NULL, checkpoint = NULL)
```

## Arguments

- plan:

  An `lmm_plan`.

- study:

  The `lmm_study` the candidates were built from.

- progress:

  Optional function called after each fit with the completed job row,
  its fit, the number completed and the total number of planned fits. It
  does not affect the result table or the saved analysis.

- checkpoint:

  Optional directory for completed fits. A subsequent run with matching
  data, plan and R and engine versions reuses completed jobs.

## Value

An `lmm_fit_set`: `$table`, `$fits` (named by job), `$seconds`, `$plan`.

## Examples

``` r
# \donttest{
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
plan <- lmm_plan(lmm_candidates(study, space = "marginal"), engines = "nlme")
set <- lmm_fit_all(plan, study)
lmm_fit_table(set)[, c("job", "resid", "status", "logLik", "BIC")]
#>    job  resid status    logLik      BIC
#> 1 j001     VC     ok -211.4622 427.3310
#> 2 j002 SP_EXP     ok -196.5453 401.9040
#> 3 j003 SP_GAU     ok -178.9318 366.6771
#> 4 j004 SP_SPH     ok -188.0042 384.8219
#> 5 j005 SP_LIN     ok -181.7112 372.2358
cmp <- lmm_compare(set)
cmp
#> <lmm_compare> criterion BIC, corridor 2; 1 group(s)
#> 
#> [g1] gaussian, identity link, REML, engine nlme: 5 fits, 5 ranked
#>   fitted observations: 84
#>   *  1 j003  SP_GAU                 nlme     2    366.677      0.00   0.941 corridor
#>      2 j005  SP_LIN                 nlme     2    372.236      5.56   0.058 
#>      3 j004  SP_SPH                 nlme     2    384.822     18.14   0.000 
#>      4 j002  SP_EXP                 nlme     2    401.904     35.23   0.000 
#>      5 j001  VC                     nlme     1    427.331     60.65   0.000 
sel <- lmm_select(cmp)
sel
#> <lmm_selection>
#>   [g1] chosen j003 (automatic recommendation); recommended j003; BIC = 366.677, delta 0.000
# }
```
