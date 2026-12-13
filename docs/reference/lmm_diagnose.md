# Diagnostics of a fitted model

Collects the numeric diagnostics that the printed report and the plots
are built from. For mixed Gaussian models fitted with nlme or with
glmmTMB and grouped independent residuals, `gr` reports local covariance
sensitivity and per-subject checks of positive definiteness of R and V
and the identity `V = Z G Z' + R`. The joint rank and shared directions
summarize local separation of covariance parameters, without testing
global identifiability. A small angle between the G and R derivative
subspaces indicates that their parameters can have similar effects on
the covariance of the observed data.

## Usage

``` r
lmm_diagnose(
  fit,
  study = NULL,
  influence = c("auto", "yes", "no"),
  max_subjects = NULL,
  nsim = 250L,
  re = c("new", "fitted")
)
```

## Arguments

- fit:

  An `lmm_fit` (status other than `error`).

- study:

  The `lmm_study` of the fit; needed for the influence analysis and to
  count dropped rows.

- influence:

  `"auto"` (run when `study` is given and the number of subjects is
  within `max_subjects`), `"yes"` or `"no"`.

- max_subjects:

  Largest number of subject refits allowed (default 300 for Gaussian
  models and 60 for non-Gaussian ones, whose refits are slow;
  `influence = "yes"` still refuses above it).

- nsim:

  Number of simulated data sets (non-Gaussian models).

- re:

  `"new"` or `"fitted"` random effects in the simulations (non-Gaussian
  models). `"fitted"` needs a lme4 fit: glmmTMB's
  [`simulate()`](https://rdrr.io/r/stats/simulate.html) cannot condition
  on the estimated random effects.

## Value

An `lmm_diagnosis`.

## Details

The object is deterministic: refits for the influence analysis run in
sorted subject order with the same engine and settings, simulations use
a seed derived from the specification hash, and nothing else is random.

**Gaussian models** (`kind = "lmm"`): `residuals` (marginal,
conditional, Pearson and decorrelated (Cholesky) residuals next to the
observation key); `missing` (observations by visit or time point);
`boundary` (variance components and boundary flags); `cov_compare`
(model-implied against empirical covariance of the marginal residuals by
visit, when the time is a visit factor), with `n_pairs` (subjects behind
every pair of visits) and `pd` (smallest eigenvalue of the model and the
empirical correlation matrix, and the pairs observed in fewer than 30%
of the largest count; the empirical matrix is estimated pair by pair, so
with incomplete data it need not be positive definite); `variogram`
(semivariogram of the marginal residuals, empirical against the model,
over the same pairs); `acf` (autocorrelation of the decorrelated
residuals by lag); `ranef` (predicted random effects); `influence`.

**Non-Gaussian models** (`kind = "glmm"`, lme4 and glmmTMB fits): the
response is simulated `nsim` times from the fitted model with the
engine's own [`simulate()`](https://rdrr.io/r/stats/simulate.html); with
`re = "new"` (the default) new random effects are drawn, so the check
covers the model as a whole, with `re = "fitted"` the estimated ones are
kept. `residuals` carries the randomised quantile residuals (uniform on
(0, 1) under a correct model; `quantile`, and `quantile_z` on the normal
scale), the simulated population-level mean (`pred_pop`) and the
engine's conditional and Pearson residuals. `tests` has five rows:
`uniformity` (Kolmogorov-Smirnov distance of the quantile residuals from
the uniform distribution), `outliers` (observations beyond every
simulated value). Both upper-tail p-values use whole simulated data sets
from the fitted model and leave-one-data-set-out ranks, preserving
within-subject dependence. `dispersion` compares the observed statistic
against simulated sums of squared standardised deviations (two-sided
simulation p-value). `zeros` compares the observed and simulated number
of zeros (count families only). `conditional_dispersion` uses the
Pearson chi-square over the residual degrees of freedom, `n` minus fixed
minus covariance parameters, with the random effects at their
predictions (count families only). The simulation check `dispersion`
draws new random effects, which already spread the simulated data, and
detects overdispersion weakly; `conditional_dispersion` is sharper. It
is one-sided (overdispersion) and conservative: the predicted random
effects absorb part of the variation, so for a correct model the ratio
lies below 1 (0.84 on average in simulated Poisson counts of 40 subjects
with six visits and a random intercept), and the lower tail says nothing
about underdispersion. `calibration` compares the observed mean with the
simulated mean in ten equal-count bins; `binned` holds binned residuals
with 2-standard-error bounds (binomial); `qbins` holds quartiles of the
quantile residuals by predicted-mean bin. `missing`, `boundary`, `ranef`
and `influence` are shared with the Gaussian case.

Influence is the leave-one-subject-out analysis: each refit goes through
the optimizer ladder; a refit that still does not converge leaves its
values empty. Cook's distance of the fixed effects above
`4 / n_subjects` is flagged; that is a common convention, not a test.

## Examples

``` r
# \donttest{
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
fit <- lmm_fit(lmm_spec(study, resid = "SP_EXP"), study, "nlme")
dg <- lmm_diagnose(fit, study)
dg
#> <lmm_diagnosis> nlme | spec f30221b5 | status ok
#>   84 obs, 14 subjects; gaussian family, identity link; logLik -196.5453 (REML); 2 covariance parameters
#> 
#> Convergence
#>   no warnings; optimizer reports convergence
#> 
#> Variance components
#>   sd(residual)                                       3.0918 
#> 
#> Observations by visit / time point
#>    3           14 obs    14 subjects (100%)
#>    5           14 obs    14 subjects (100%)
#>   10           14 obs    14 subjects (100%)
#>   15           14 obs    14 subjects (100%)
#>   20           14 obs    14 subjects (100%)
#>   25           14 obs    14 subjects (100%)
#>   rows in the data 84, used 84, dropped 0 (missing values in the model variables)
#> 
#> Model against empirical covariance
#>   not available (continuous time without visit factor, or no per-subject matrix); see the variogram
#> 
#> Autocorrelation of decorrelated residuals: lag 1 = 0.425 (bound +/- 0.234); largest |acf| over lags = 0.947
#> Decorrelated residuals: mean 0.109, variance 0.976 (1 for a well-fitting covariance model)
#> 
#> Influence of subjects (leave one subject out)
#>   14 refits; Cook's distance of the fixed effects: median 0.0121, max 0.0945 (flag > 4/n = 0.2857)
#>   no subject flagged
names(lmm_plots(dg))
#>  [1] "resid_fitted" "qq"           "hist"         "resid_visit"  "variogram"   
#>  [6] "acf"          "obs_pred"     "matrices"     "profiles"     "influence"   
lmm_plot(dg, "variogram")

# }
```
