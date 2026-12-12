# Compare two treatment groups in a fitted model

Estimates treatment minus reference using emmeans. Gaussian models use
the outcome scale. Generalized mixed models use the conditional link
scale. Numeric covariates are held at their fitted-row means and other
factors are averaged equally over their fitted levels.

## Usage

``` r
lmm_treatment_contrast(
  fit,
  treatment,
  reference,
  mode = c("visits", "times", "slopes"),
  visits = NULL,
  times = NULL,
  level = 0.95,
  study = NULL
)
```

## Arguments

- fit:

  A converged `lmm_fit` from mmrm, nlme, lme4 or glmmTMB.

- treatment, reference:

  Character labels of two distinct groups in the fitted rows.

- mode:

  One of `"visits"`, `"times"` or `"slopes"`. Slopes are per unit of
  numeric time and require a linear treatment-by-time interaction.

- visits:

  Character vector of visit labels for `mode = "visits"`.

- times:

  Numeric vector of model evaluation times for `mode = "times"`. Each
  time must be in the intersection of the groups' observed ranges.

- level:

  Confidence level for pointwise intervals.

- study:

  Optional original `lmm_study` for recovering predictors from older fit
  records.

## Value

A list with `contrast` (one row per requested comparison with estimate,
standard error, degrees of freedom, interval, two-sided p-value and any
reason for unavailability). Multiple visits or times also have `p.holm`,
adjusted using the full number of requests. The `slopes` table gives
individual group slopes when requested. The list also reports the
inference method, scale, confidence level, fitted covariate settings and
reference grid.

## Examples

``` r
if (requireNamespace("mmrm", quietly = TRUE) && requireNamespace("emmeans", quietly = TRUE)) {
  study <- lmm_roles(mmrm::fev_data, response = "FEV1", subject = "USUBJID",
                     group = "ARMCD", time_cat = "AVISIT", baseline = "FEV1_BL")
  fit <- lmm_fit(lmm_spec(study, resid = "CS"), study, "mmrm")
  lmm_treatment_contrast(fit, "TRT", "PBO", visits = c("VIS1", "VIS4"))$contrast
}
#>   visit treatment reference estimate       se       df    lower    upper
#> 1  VIS1       TRT       PBO 4.427576 1.169911 519.1316 2.129235 6.725917
#> 2  VIS4       TRT       PBO 4.936975 1.168538 518.9253 2.641327 7.232622
#>        p.value reason       p.holm
#> 1 1.719513e-04        1.719513e-04
#> 2 2.823771e-05        5.647543e-05
```
