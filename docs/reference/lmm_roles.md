# Assign variable roles

Roles: \`response\`, \`subject\`, \`time_cont\` (continuous time),
\`time_cat\` (visit factor), \`group\` (treatment/exposure),
\`baseline\`, \`covariates\`, \`cluster_outer\` (higher-level cluster),
\`weights\`, \`ignore\`. \`time_cont\` and \`time_cat\` may name the
same column (two forms of one variable) or two different columns. Pass
\`NULL\` to clear a role of an existing \`lmm_study\`.

## Usage

``` r
lmm_roles(x, ...)
```

## Arguments

- x:

  A data frame, an \`lmm_data\`, or an \`lmm_study\` (roles are then
  updated).

- ...:

  Role assignments by name.

## Value

An \`lmm_study\`: data, roles, profile, issues.

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
study
#> <lmm_study> Loblolly: 84 rows x 3 columns
#> roles (user):
#>   response       height
#>   subject        Seed
#>   time_cont      age
#>   time_cat       -
#>   group          -
#>   baseline       -
#>   covariates     -
#>   cluster_outer  -
#>   weights        -
#>   ignore         -
#> 
#> subjects: 14 | observed responses: 84 | obs/subject: min 6, median 6, max 6
#> per level: 3=14  5=14  10=14  15=14  20=14  25=14
#> subject classes: complete=14  monotone_dropout=0  late_entry=0  intermittent=0  no_observations=0
#> equal spacing: FALSE
#> response: positive_continuous -> gaussian / Gamma
#> 
#> note  C006 UNEQUAL_SPACING [age]: Observation times are not equally spaced.
#> note  R012 TIME_CONT_FEW_DISTINCT [age]: Continuous time has few distinct values; a visit factor (time_cat) may be more natural. (6 distinct values).
lmm_issues(study)
#> note  C006 UNEQUAL_SPACING [age]: Observation times are not equally spaced.
#> note  R012 TIME_CONT_FEW_DISTINCT [age]: Continuous time has few distinct values; a visit factor (time_cat) may be more natural. (6 distinct values).
```
