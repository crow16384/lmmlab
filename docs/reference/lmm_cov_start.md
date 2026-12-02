# Deterministic admissible start values

Deterministic admissible start values

## Usage

``` r
lmm_cov_start(id, times, sd = 1)
```

## Arguments

- id:

  Registry id, see [`lmm_cov_list()`](lmm_cov_list.md).

- times:

  Numeric visit indices (index-based structures) or time coordinates
  (spatial).

- sd:

  Standard deviation used for the variance part.

## Value

A parameter vector accepted by [`lmm_cov_matrix()`](lmm_cov_matrix.md).
