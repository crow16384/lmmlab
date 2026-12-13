# Model specification

Builds one explicit, hashable description of a model from a study
(data + roles). Nothing is guessed silently: every default that was
applied is recorded in `$defaults` and printed.

## Usage

``` r
lmm_spec(
  study,
  family = NULL,
  design = NULL,
  resid = NULL,
  ranef = NULL,
  time = NULL,
  interaction = TRUE,
  baseline_by_time = FALSE,
  fixed = NULL,
  estimation = NULL,
  df_method = NULL,
  link = NULL,
  nagq = 1L,
  random_time = NULL,
  correlation_time = NULL,
  variance_by = NULL
)
```

## Arguments

- study:

  An `lmm_study` without blocking errors (see
  [`lmm_roles()`](lmm_roles.md)).

- family:

  Response family, see [`lmm_family_list()`](lmm_family_list.md).
  Default: the first candidate of the response type; an error when the
  type needs a user choice (counts).

- design:

  `"marginal"`, `"ranef"` or `"mixed"`. Default from `resid`/`ranef`; if
  both are `NULL`: Gaussian with a visit factor -\> marginal + `UN`,
  otherwise `ranef` + `RI`.

- resid:

  Residual (R-side) structure id, see
  [`lmm_cov_list()`](lmm_cov_list.md).

- ranef:

  Random-effect (G-side) structure id, see
  [`lmm_ranef_list()`](lmm_ranef_list.md).

- time:

  Time term in the mean model: `"cat"` (visit factor) or `"cont"`
  (numeric). Default: `"cat"` for marginal, else `"cont"` when a
  continuous time exists.

- interaction:

  Include group x time (default) or only the additive terms.

- baseline_by_time:

  Add baseline x time.

- fixed:

  Optional formula overriding the built mean model (response on the left
  or one-sided; no random-effect terms).

- estimation:

  `"REML"` (default for Gaussian) or `"ML"`; non-Gaussian is always
  `"ML"`.

- df_method:

  Degrees of freedom for tests, used by mmrm: `"Satterthwaite"`
  (default), `"Kenward-Roger"`, `"Residual"`, `"Between-Within"`; other
  engines use their own default.

- link:

  Link function; default per family, see
  [`lmm_family_list()`](lmm_family_list.md).

- nagq:

  Adaptive Gauss-Hermite points for lme4 GLMM with a single random
  intercept.

- random_time:

  Optional numeric column for the random slope (defaults to the
  continuous time role). Requires a random slope structure.

- correlation_time:

  Optional numeric column for a spatial residual correlation structure
  (defaults to the continuous time role).

- variance_by:

  Optional factor, character, or logical column for separate residual
  standard deviations in Gaussian models. nlme supports homogeneous
  residual structures such as `"VC"` or `"SP_EXP"`. glmmTMB supports
  `resid = "VC"` with or without random effects, using a log link for
  the residual standard deviation.

  With `time = "cat"`, a visit factor can define the mean while
  `random_time` defines the slope and `correlation_time` defines
  distances in the residual correlation. `variance_by` changes the
  residual scale, not the correlation coordinate. For a fitted model,
  the marginal covariance is `Z G Z' + R`, where `Z` uses the random
  slope time and `R = D C D` combines the within-subject correlation
  matrix `C` and the grouped residual standard deviations in `D`.

## Value

An `lmm_spec`.

## Details

Designs: `"marginal"` (no random effects; residual structure over
visits; Gaussian), `"ranef"` (random effects, independent residuals;
Gaussian or GLMM), `"mixed"` (random effects plus residual structure;
Gaussian, see engine support below).

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
spec <- lmm_spec(study, resid = "SP_EXP")
spec
#> <lmm_spec> 4daf5596  (study: Loblolly)
#>   design:     marginal
#>   response:   height  family: gaussian (identity link)
#>   mean model: height ~ age  [built]
#>   R (resid):  SP_EXP
#>   estimation: REML   df: Satterthwaite (mmrm; other engines use their default)
#>   engines:
#>     mmrm     native      
#>     nlme     native      
#>     lme4     unsupported lme4 has no residual (R-side) covariance structure; G-side only
#>     glmmTMB  native      <times> must be a glmmTMB::numFactor(<time>) column
#>   defaults applied: family = gaussian (response type positive_continuous); design = marginal; time = cont; df_method = Satterthwaite (mmrm only)
lmm_spec_engines(spec)
#> mmrm() registered as emmeans extension
#>    engine      status
#> 1    mmrm      native
#> 2    nlme      native
#> 3    lme4 unsupported
#> 4 glmmTMB      native
#>                                                              note  version
#> 1                                                                   0.3.19
#> 2                                                                  3.1.173
#> 3 lme4 has no residual (R-side) covariance structure; G-side only    2.1.0
#> 4             <times> must be a glmmTMB::numFactor(<time>) column 1.1.15.2
```
