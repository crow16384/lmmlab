# Prepare the difference between actual and planned visit time

Adds actual minus planned time to a copy of the input and summarizes
observed variation within each visit. The times must have the same
origin and units. A deviation of zero represents an assessment at its
planned time.

## Usage

``` r
lmm_time_deviation(data, actual, planned, visit, name = "TIMEDEV")
```

## Arguments

- data:

  Longitudinal data frame.

- actual, planned:

  Names of the numeric actual and planned time columns.

- visit:

  Name of the scheduled visit column.

- name:

  Name for the new column. It must not already exist.

## Value

A list with `data` (the data with the new column) and `by_visit` (a data
frame with counts, range and a flag for within-visit variation).

## Details

A visit with fewer than two distinct observed deviations provides no
within-visit variation for estimating a slope. Variation is a
prerequisite, and the rank of the full model still depends on the other
predictors. The summary excludes rows with a missing visit label.
Missing times produce missing deviations and are counted in `n_missing`
for their visit.
