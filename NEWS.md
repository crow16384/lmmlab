# lmmlab (development version)

## Changes

* The covariance heat maps print the number of subjects behind every pair of visits and shade the pairs
  seen in fewer than 30% of the largest count. `lmm_diagnose()` reports the smallest eigenvalue of the
  model and of the empirical correlation matrix, and the plots and the printed report say when the
  empirical matrix, which is estimated pair by pair, is not positive definite.
* New vignette "Atlas of diagnostics", generated from the same pages as the application tab (`scripts/make-atlas-vignette.R`).
* New tab "Atlas of diagnostics" in the application, with a page for each diagnostic plot: what it checks, how to
  read it, what it cannot tell, and patterns drawn from simulated studies with a known flaw next to a healthy
  reference, with the numbers behind each example. Pages exist for the residual plots and the covariance plots (semivariogram,
  autocorrelation, covariance and correlation heat maps, difference map, matrices of a subject) the subject plots (profiles, random-effect QQ and scatter, the matrix G, influence) and the plots of the non-Gaussian models (quantile residuals, calibration, binned residuals, dispersion and zero checks); the Diagnose tab links
  to the page of the plot it shows.
* `resid_visit` and `q_visit` show every observation next to the boxplot, with a fixed jitter, and
  mark the mean of each visit.

# lmmlab 0.0.2

## Changes

* The package is licensed under the MIT license.
* The formulas in the application (the help texts of the covariance structures and the atlas) are
  typeset with KaTeX, bundled with the package; the TeX source is the fallback text, so the
  application renders its formulas without network access.
* `update-version.sh` at the package root stamps the version in every place it appears.

# lmmlab 0.0.1

First complete version of the package.

## Analysis path

* Data and roles: `lmm_data()`, `lmm_propose_roles()`, `lmm_roles()`, `lmm_issues()`; data issues have a
  code, a severity and a text, and an error blocks the specification.
* Specification: `lmm_spec()` with every default listed, `lmm_spec_engines()`, `lmm_code()` for `mmrm`,
  `nlme`, `lme4` and `glmmTMB`; families Gaussian, binomial, Poisson, negative binomial, Gamma and beta.
* Covariance structures: a registry of residual (R-side) and random-effect (G-side) structures with
  engine support probed against the engines; spatial structures for continuous time.
* Candidates and fits: `lmm_candidates()`, `lmm_plan()`, `lmm_fit_all()` with a deterministic ladder of
  optimizer settings and a status for every fit.
* Comparison and selection: `lmm_compare()` (groups of comparable fits, Akaike weights, corridor,
  likelihood ratio tests with the boundary correction, equivalent structures, optional pooling of engines
  for Gaussian models), `lmm_select()`.
* Diagnostics: `lmm_diagnose()` for Gaussian models (covariance against empirical, variogram,
  autocorrelation, random effects, influence by leaving one subject out) and for non-Gaussian models
  (simulation-based quantile residuals with a seed from the specification hash, tests of uniformity,
  outliers, dispersion and zeros, a conditional Pearson dispersion ratio for counts, calibration, binned
  residuals); `lmm_plot()` with one set of plots for
  Gaussian and another for non-Gaussian models, one theme, `theme_lmmlab()`.
* Interface: `lmm_wizard()` with three prompt back ends (console, scripted, preset), sessions with a
  replayable journal (`lmm_session()`, `lmm_session_save()`, `lmm_session_load()`), `lmm_session_script()`.

## Application

* `lmm_run()`, `lmm_app()` and the RStudio addins *lmmlab: model builder* and *lmmlab: atlas of covariance
  structures*: a Shiny application over the whole analysis (data, roles, model, structures, plan and fit,
  comparison and selection, diagnostics, script). It calls `lmm_session_do()`, so its journal is the one of
  the wizard and exports as an R script. Every structure has an explanation in the application, and an atlas
  draws the matrix of a structure for chosen parameters. `shiny` and `bslib` are suggested packages.

* The formulas in the explanations of the application are typeset with KaTeX, bundled with the package (no network, no extra R package).

## Documentation

* Vignettes: getting started, a clinical-trial analysis with a residual covariance structure, random
  intercepts and slopes with a count model, and spatial structures for unequal spacing.
* Examples for the main functions.
