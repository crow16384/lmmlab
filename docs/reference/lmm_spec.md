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
  nagq = 1L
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

## Value

An `lmm_spec`.

## Details

Designs: `"marginal"` (no random effects; residual structure over
visits; Gaussian), `"ranef"` (random effects, independent residuals;
Gaussian or GLMM), `"mixed"` (random effects plus residual structure;
Gaussian, nlme).

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
spec <- lmm_spec(study, resid = "SP_EXP")
spec
#> <lmm_spec> 24edd8aa  (study: Loblolly)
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
#> 2                                                                  3.1.172
#> 3 lme4 has no residual (R-side) covariance structure; G-side only    2.1.0
#> 4             <times> must be a glmmTMB::numFactor(<time>) column 1.1.15.2
```
