# Choose a model: the recommendation and a manual choice, side by side

Without \`id\` the automatic recommendation of every group is returned.
With \`id\` (a job) that fit is recorded as the choice of its group next
to the recommendation, with its difference from the best one; a fit that
was not ranked can be chosen too and the reason is kept.

## Usage

``` r
lmm_select(cmp, id = NULL)
```

## Arguments

- cmp:

  An \`lmm_compare\`.

- id:

  A job id, or \`NULL\`.

## Value

An \`lmm_selection\` (\`\$selection\`, one row per group, and \`\$fit\`
for the chosen fits).
