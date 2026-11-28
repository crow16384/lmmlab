# List registered covariance structures

List registered covariance structures

## Usage

``` r
lmm_cov_list()
```

## Value

A data frame, one row per structure: id, name, kind, heterogeneity,
requirements, minimum number of time points, parameter count at p = 4,
references.

## Examples

``` r
lmm_cov_list()[, c("id", "name", "npar_p4")]
#>          id                                                 name npar_p4
#> 1        VC    Variance components (independent, equal variance)       1
#> 2  DIAG_HET                    Diagonal, heterogeneous variances       4
#> 3        CS                                    Compound symmetry       2
#> 4       CSH           Compound symmetry, heterogeneous variances       5
#> 5       AR1                           First-order autoregressive       2
#> 6      ARH1  First-order autoregressive, heterogeneous variances       5
#> 7      TOEP                                             Toeplitz       4
#> 8     TOEPH                    Toeplitz, heterogeneous variances       7
#> 9    ARMA11                                ARMA(1,1) correlation       3
#> 10    ANTE1                          First-order ante-dependence       4
#> 11   ANTE1H First-order ante-dependence, heterogeneous variances       7
#> 12       UN                                         Unstructured      10
#> 13   SP_EXP    Exponential spatial correlation (continuous time)       2
#> 14   SP_GAU       Gaussian spatial correlation (continuous time)       2
#> 15   SP_SPH      Spherical spatial correlation (continuous time)       2
#> 16   SP_LIN         Linear spatial correlation (continuous time)       2
```
