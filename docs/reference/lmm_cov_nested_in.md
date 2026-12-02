# Structures that contain `id` as a special case

Transitive closure of the direct edges in the registry; these are the
valid targets of a likelihood-ratio test of `id` against a larger
structure (same mean model, same estimation method).

## Usage

``` r
lmm_cov_nested_in(id)
```

## Arguments

- id:

  Registry id, see [`lmm_cov_list()`](lmm_cov_list.md).

## Value

Character vector of ids, in registry order.

## Examples

``` r
lmm_cov_nested_in("CS")
#> [1] "CSH"   "TOEP"  "TOEPH" "UN"   
```
