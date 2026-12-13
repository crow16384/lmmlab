# Treatment contrast at one MMRM visit

Uses the fitted mmrm model and its degrees-of-freedom method. The
contrast is `treatment - reference`, with a pointwise confidence
interval and a two-sided p-value. Numeric covariates are reduced to
their fitted-data means by the reference grid. Factor covariates are
averaged according to `weights`.

## Usage

``` r
lmm_visit_contrast(
  fit,
  visit,
  treatment,
  reference,
  level = 0.95,
  weights = c("equal", "proportional")
)
```

## Arguments

- fit:

  A converged `lmm_fit` from mmrm with group and categorical visit terms
  in the fixed-effects formula.

- visit:

  A fitted visit level.

- treatment, reference:

  Two different treatment levels.

- level:

  Confidence level between zero and one.

- weights:

  Factor averaging in the reference grid, either `"equal"` or
  `"proportional"` to the observed frequencies.

## Value

A list with `contrast` (one row with estimate, standard error, degrees
of freedom, interval and p-value), `df_method`, `level`, `weights`, and
`reference_grid` with the covariate values and grid frequencies.

## Examples

``` r
if (requireNamespace("mmrm", quietly = TRUE) && requireNamespace("emmeans", quietly = TRUE)) {
  study <- lmm_roles(mmrm::fev_data, response = "FEV1", subject = "USUBJID",
                     group = "ARMCD", time_cat = "AVISIT", baseline = "FEV1_BL")
  fit <- lmm_fit(lmm_spec(study, resid = "CS"), study, "mmrm")
  lmm_visit_contrast(fit, visit = "VIS4", treatment = "TRT", reference = "PBO")
}
#> $contrast
#>   visit treatment reference estimate       se       df    lower    upper
#> 1  VIS4       TRT       PBO 4.936975 1.168538 518.9253 2.641327 7.232622
#>        p.value
#> 1 2.823771e-05
#> 
#> $df_method
#> [1] "Satterthwaite"
#> 
#> $level
#> [1] 0.95
#> 
#> $weights
#> [1] "equal"
#> 
#> $reference_grid
#>   ARMCD AVISIT  FEV1_BL .wgt.
#> 1   PBO   VIS4 40.23596    67
#> 2   TRT   VIS4 40.23596    67
#> 
```
