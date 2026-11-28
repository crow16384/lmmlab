# Fixed-effect covariance matrix and random-effect predictions of a fit

\`lmm_vcov()\` returns the covariance matrix of the fixed-effect
estimates, with the term names of the coefficient table. \`lmm_ranef()\`
returns the predicted random effects (BLUPs), one row per subject and
one column per random-effect term; models without random effects have
none.

## Usage

``` r
lmm_vcov(fit)

lmm_ranef(fit)
```

## Arguments

- fit:

  An \`lmm_fit\` with a usable record (status other than \`error\`).

## Value

\`lmm_vcov()\`: a matrix; \`lmm_ranef()\`: a data frame with \`subject\`
and the terms.
