# Propose roles from column names and types

Deterministic rule-based proposal (name patterns by priority, type
checks, constancy within subject for `group`). Nothing is guessed from
data beyond that; unmatched roles stay unset. Adjust with
[`lmm_roles()`](lmm_roles.md).

## Usage

``` r
lmm_propose_roles(x)
```

## Arguments

- x:

  A data frame or `lmm_data`.

## Value

An `lmm_study` whose roles have source `"proposed"`.

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
lmm_propose_roles(trees)
#> <lmm_study> trees: 84 rows x 3 columns
#> roles (proposed):
#>   response       -
#>   subject        -
#>   time_cont      age
#>   time_cat       -
#>   group          -
#>   baseline       -
#>   covariates     -
#>   cluster_outer  -
#>   weights        -
#>   ignore         -
#>   unassigned candidates: height, Seed
#> 
#> ERROR R001 ROLE_MISSING_RESPONSE: No response variable assigned.
#> ERROR R002 ROLE_MISSING_SUBJECT: No subject variable assigned.
#> note  R012 TIME_CONT_FEW_DISTINCT [age]: Continuous time has few distinct values; a visit factor (time_cat) may be more natural. (6 distinct values).
```
