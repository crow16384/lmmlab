# Per-subject covariance matrices of a fit

Returns, for each subject, the marginal covariance \`V = Z G Z' + R\`
and its parts, extracted from the engine in the row order of
\`fit\$frame\`. Marginal (R-side only) models have \`G = NULL\` and \`V
= R\`.

## Usage

``` r
lmm_cov_matrices(fit, subjects = NULL)
```

## Arguments

- fit:

  An \`lmm_fit\` (status other than \`error\`).

- subjects:

  Subject labels (character); default all subjects in sorted order.

## Value

A named list; each element has \`subject\`, \`rows\`, \`V\`, \`R\`,
\`G\`, \`Z\`.
