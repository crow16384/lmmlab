# Registered random-effect (G-side) structures

Registered random-effect (G-side) structures

## Usage

``` r
lmm_ranef_list()
```

## Value

A data frame: id, name, whether a numeric time variable is needed, the
structures that contain it as a special case, references.

## Examples

``` r
lmm_ranef_list()[, c("id", "name", "npar")]
#>              id                                     name npar
#> 1            RI                         Random intercept    1
#> 2 RI_SLOPE_DIAG Random intercept and slope, uncorrelated    2
#> 3   RI_SLOPE_UN   Random intercept and slope, correlated    3
```
