# Fitting plan: which fits will run

Expands the kept candidates into jobs (candidate x engine) and reports
their number before anything is fitted. By default each candidate uses
the engine [`lmm_fit()`](lmm_fit.md) would choose; pass `engines` to fit
every candidate with each of the given engines that supports it (a
requested engine that cannot fit a candidate is listed as skipped with
the registry's reason). Each job may take up to `rungs` attempts of the
optimizer ladder. The elapsed time of every fit is recorded by
[`lmm_fit_all()`](lmm_fit_all.md); it is not guessed beforehand because
it depends on the data.

## Usage

``` r
lmm_plan(
  cands,
  engines = NULL,
  max_fits = 200L,
  study = NULL,
  cohort = c("candidate", "common")
)
```

## Arguments

- cands:

  An `lmm_candidates`.

- engines:

  Engines to use, or `NULL` for the default engine of each candidate.

- max_fits:

  Upper cap on the number of jobs; a larger plan is refused until the
  cap is raised.

- study:

  Optional original `lmm_study` for previewing the eligible observations
  of each job.

- cohort:

  With `"candidate"`, preview the rows each job can use. With
  `"common"`, require `study` and restrict all planned jobs to the
  intersection of their eligible rows.

## Value

An `lmm_plan` with `$jobs` and counts. With `study`, the plan also
includes `$eligible_rows` by job, expected cohort counts and exclusion
reasons.
