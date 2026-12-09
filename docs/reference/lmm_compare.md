# Compare the fits of a fit set

Builds, for each comparable group of fits, a table with the information
criteria, differences, weights and a recommendation, and the
likelihood-ratio tests between nested candidates.

## Usage

``` r
lmm_compare(
  set,
  criterion = c("BIC", "AICc", "AIC"),
  corridor = 2,
  force = NULL,
  pool_engines = FALSE,
  equiv_tol = 0.001,
  gr_diagnostics = FALSE
)
```

## Arguments

- set:

  An `lmm_fit_set`.

- criterion:

  `"BIC"` (default), `"AICc"` or `"AIC"`.

- corridor:

  Width of the near-equivalence corridor, in criterion units.

- force:

  Job ids to rank although their status excludes them.

- pool_engines:

  Compare Gaussian fits across engines.

- equiv_tol:

  Tolerance for equivalent candidates.

- gr_diagnostics:

  If `TRUE`, compute local G/R sensitivity for supported mixed Gaussian
  fits within the corridor of each group. The diagnostics are advisory.

## Value

An `lmm_compare` (`$table`, `$groups`, `$lrt`). With
`gr_diagnostics = TRUE`, the table includes G/R status, joint rank and
smallest angle in degrees, and `$gr` contains the sensitivity details by
job when at least one fit was assessed.

## Details

Fits are comparable when they share the family, link, estimation method,
quadrature, mean model (fixed part and time term), the same observation
IDs and the engine. Information criteria are never compared across
engines unless `pool_engines = TRUE`, which is allowed for Gaussian
models only (their likelihoods were verified to agree between engines).
Models fitted on a compressed visit lag grid are kept within their
engine; every non-Gaussian group also stays within one engine.

Only fits with status `ok` or `warning` and finite criteria are ranked.
`nonconverged`, `singular` and `error` fits are listed with the reason;
`force` puts a fit with finite criteria back. A fit that duplicates an
earlier candidate (equal likelihood, fixed effects and covariance within
`equiv_tol`) is marked `equivalent_to` and neither ranked nor given
weight. A Gaussian candidate remains ranked when its likelihood and
fixed effects agree with another candidate but their covariance
agreement cannot be verified. `equivalence_unverified_with` identifies
the earlier candidate in that case.

`delta` is the criterion minus its minimum in the group; `weight` is
`exp(-delta / 2)` normalised in the group (for BIC an approximate
posterior model probability). The `corridor` marks models within that
many units of the best one; it is a convention for "near-equivalent",
not a test. Ties are broken by fewer covariance parameters, then by job
order.

Likelihood-ratio tests are made for every nested pair of ranked
candidates of the same design (registry nesting): the statistic is twice
the log-likelihood difference with the covariance parameter difference
as degrees of freedom. When exactly one variance component is tested at
zero (random intercept against random slope) the reference is the
mixture 0.5 chisq(d - 1) + 0.5 chisq(d), and the row says so. The mean
model is identical within a group, so REML likelihoods can be compared.
A nested pair can have an unavailable p-value, for example when
independent residuals are the null model for ARMA(1,1). The LRT table
retains the statistic and gives the reason in `note`.
