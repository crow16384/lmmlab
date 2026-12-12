# Fit a specification with one engine

Runs the code of [`lmm_code()`](lmm_code.md) on the study data and
returns a unified record. Engine errors, non-convergence and boundary
fits do not raise R errors; they set `status` and `reasons`. Only the
study that produced the spec can be used (data hash is checked).
Gaussian random-effect fits require repeated observations for at least
one subject among the retained observations.

## Usage

``` r
lmm_fit(spec, study, engine = NULL, control = NULL)
```

## Arguments

- spec:

  An `lmm_spec`.

- study:

  The `lmm_study` the spec was built from.

- engine:

  One of the engines supported by the spec. Default: the first supported
  engine with an implemented adapter (`mmrm`, `nlme`, `lme4`,
  `glmmTMB`); the choice is recorded and printed.

- control:

  Optional optimizer-control argument (a string `"control = <call>"`,
  see [`lmm_code()`](lmm_code.md)); recorded in the fit and written into
  its code. One attempt only: the deterministic multi-attempt procedure
  is [`lmm_fit_ladder()`](lmm_fit_ladder.md).

## Value

An `lmm_fit`, a list with the same fields for every engine: `engine`,
`spec` and `spec_hash`; `status` (`ok`, `warning`, `singular`,
`nonconverged` or `error`; the worst applicable one) with `reasons`,
`warnings` and `messages`; `logLik`, `nobs`, `n_subjects`, `estimation`
and `family`; `npar_fixed`, `npar_cov` and `ic` (AIC, AICc and BIC,
computed by the rule in `ic_rule`; full convention and the difference
from [`stats::AIC()`](https://rdrr.io/r/stats/AIC.html) on the engine
object: the Information criteria section of
[`?lmmlab`](lmmlab-package.md)); `coef` (coefficient table, see
[`lmm_coef()`](lmm_coef.md)); `varcomp` (`G`, the covariance matrix of
the random effects, and `sigma`, the residual or dispersion scale, where
the model has them. For glmmTMB with `variance_by`,
`varcomp$residual_sd` gives the standard deviation of each fitted
group); `frame` (one row per used observation: `.row`, `subject`,
`visit`, `time`, `observed`, `fitted`; `time` is the visit index when
the model has no numeric time); `contrast_data` (fitted-row
fixed-effects predictors when the model includes the treatment group);
`code` (the code of the fit, see [`lmm_code()`](lmm_code.md));
`optimizer` and `seconds`; `native` (the fitted object of the engine).
`status` is never `ok` merely because no error was raised: convergence
codes, the Hessian and singularity are evaluated.

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
fit <- lmm_fit(lmm_spec(study, resid = "SP_EXP"), study, "nlme")
fit
#> <lmm_fit> nlme | spec 24edd8aa | status: ok
#>   n = 84 obs, 14 subjects; logLik = -196.5453 (REML)
#>   parameters: 2 fixed, 2 covariance | AIC 397.091  AICc 397.242  BIC 401.904
#>   IC rule: REML: k = covariance parameters, n = nobs - rank(X)
#>   df for tests: residual (N - p)
lmm_coef(fit)
#>          term  estimate         se df statistic      p.value
#> 1 (Intercept) -1.512011 0.89926322 82 -1.681389 9.649264e-02
#> 2         age  2.550853 0.05048068 82 50.531278 1.452108e-63
```
