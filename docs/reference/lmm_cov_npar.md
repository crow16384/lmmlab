# Number of covariance parameters at `p` time points

Number of covariance parameters at `p` time points

## Usage

``` r
lmm_cov_npar(id, p)
```

## Arguments

- id:

  Registry id, see [`lmm_cov_list()`](lmm_cov_list.md).

- p:

  Number of time points.

## Value

Integer scalar.

## Examples

``` r
lmm_cov_npar("UN", p = 4)
#> [1] 10
lmm_cov_npar("AR1", p = 4)
#> [1] 2
```
