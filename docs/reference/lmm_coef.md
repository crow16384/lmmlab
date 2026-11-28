# Coefficient table of a fit

Coefficient table of a fit

## Usage

``` r
lmm_coef(fit)
```

## Arguments

- fit:

  An \`lmm_fit\`.

## Value

Data frame: term, estimate, se, df, statistic, p.value (df and tests as
the engine reports them; the method is in \`fit\$df_method\`).
