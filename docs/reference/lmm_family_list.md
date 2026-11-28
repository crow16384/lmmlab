# Registered response families

Registered response families

## Usage

``` r
lmm_family_list()
```

## Value

A data frame: family, allowed links, default link, admissible response
types and, per engine, the family call fragment (\`-\` = unsupported).

## Examples

``` r
lmm_family_list()[, c("family", "default_link", "disp")]
#>     family default_link  disp
#> 1 gaussian     identity  TRUE
#> 2 binomial        logit FALSE
#> 3  poisson          log FALSE
#> 4  nbinom2          log  TRUE
#> 5    Gamma          log  TRUE
#> 6     beta        logit  TRUE
```
