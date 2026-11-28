# Residuals of a fit

Types (Gaussian): \`marginal\` (y - X beta); \`conditional\` (y - X
beta - Z b for random-effect models; equal to marginal for marginal
models); \`pearson\` (marginal residual / sqrt(diag V_i)); \`cholesky\`
(L^-1 r_i with V_i = L L', the decorrelated residuals used for
diagnostics). Non-Gaussian: \`marginal\` is the population-level
response residual y - g^-1(X beta) (random effects at zero),
\`conditional\` the engine's response residual, \`pearson\` the engine's
conditional Pearson residual; \`cholesky\` is not defined.

## Usage

``` r
lmm_residuals(fit, type = c("marginal", "conditional", "pearson", "cholesky"))
```

## Arguments

- fit:

  An \`lmm_fit\`.

- type:

  See above.

## Value

Data frame: row key, subject, visit, time, observed, fitted (marginal),
residual.
