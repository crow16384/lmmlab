# Classify a response vector and propose model families

Deterministic, rule-based. The proposal is advisory: the family is a
user decision made later in the model specification.

## Usage

``` r
lmm_response_type(y)
```

## Arguments

- y:

  Response vector.

## Value

A list: \`type\`, \`family_candidates\` (first = default),
\`needs_user_choice\`, \`detail\`.

## Examples

``` r
lmm_response_type(datasets::Loblolly$height)
#> $type
#> [1] "positive_continuous"
#> 
#> $family_candidates
#> [1] "gaussian" "Gamma"   
#> 
#> $needs_user_choice
#> [1] FALSE
#> 
#> $detail
#> [1] "strictly positive; Gamma(log) is an alternative to gaussian"
#> 
lmm_response_type(c(0L, 3L, 1L, 7L))
#> $type
#> [1] "integer_nonneg"
#> 
#> $family_candidates
#> [1] "poisson"  "nbinom2"  "gaussian"
#> 
#> $needs_user_choice
#> [1] TRUE
#> 
#> $detail
#> [1] "non-negative whole numbers: count (poisson/nbinom2) or score (gaussian)"
#> 
lmm_response_type(c(0, 1, 1, 0))
#> $type
#> [1] "binary"
#> 
#> $family_candidates
#> [1] "binomial"
#> 
#> $needs_user_choice
#> [1] FALSE
#> 
#> $detail
#> [1] "two distinct values"
#> 
```
