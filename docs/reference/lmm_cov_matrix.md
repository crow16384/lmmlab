# Build a covariance matrix

Build a covariance matrix

## Usage

``` r
lmm_cov_matrix(id, theta, times)
```

## Arguments

- id:

  Registry id, see [`lmm_cov_list()`](lmm_cov_list.md).

- theta:

  Parameter vector: standard deviation(s) first, then correlation
  parameters (see the `note` of the structure and
  [`lmm_cov_start()`](lmm_cov_start.md)).

- times:

  Numeric visit indices (index-based structures) or time coordinates
  (spatial).

## Value

A `p x p` symmetric positive-definite matrix; classed errors otherwise.

## Examples

``` r
th <- lmm_cov_start("AR1", times = 1:4)
lmm_cov_matrix("AR1", th, times = 1:4)
```
