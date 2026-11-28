# Wrap a data frame for longitudinal modelling

Performs role-independent checks (empty data, duplicated rows, constant
and all-missing columns, unsupported types, non-syntactic names, wide
layout). The data are never modified.

## Usage

``` r
lmm_data(data, name = NULL)
```

## Arguments

- data:

  A data frame in long format (one row per subject and time).

- name:

  Optional label; defaults to the deparsed argument.

## Value

An object of class \`lmm_data\`.

## Examples

``` r
d <- lmm_data(datasets::Loblolly, name = "Loblolly")
d
#> <lmm_data> Loblolly: 84 rows x 3 columns
#> hash: 85b5f5db3ce2488a4999ec8b16587ea5
#>    name   class n_unique n_na
#>  height numeric       84    0
#>     age numeric        6    0
#>    Seed ordered       14    0
d$issues
#> No issues found.
```
