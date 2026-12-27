# Changelog

## lmmlab 0.1.0

[English](NEWS.md) \|
[Русский](https://crow16384.github.io/lmmlab/NEWS-ru.html)

### New features

- Add Russian companions for the getting-started, application,
  clinical-trial, random-slopes and component-times guides, and publish
  the Russian README and release notes.
- Add English/Russian language switching for every paired article on the
  pkgdown site.
- Bring the Russian component-times vignette into line with the English
  guide, including all executable examples.

### Fixes

- Make `scripts/run-doc-code.R` honor knitr chunk `code=` overrides, so
  examples using displayed external code execute as they do when
  knitted.

## lmmlab 0.0.9

### New features

- Add English and Russian atlases explaining G- and R-side covariance
  structures and their implementation across model engines.
- Explain advanced role controls in the application and remove
  unsupported cluster and observation-weight roles from the UI and API.

## lmmlab 0.0.8

### New features

- Start Shiny analyses with a guided questionnaire, and download an HTML
  decision report after diagnostics.
- Preview fixed-effects formulas by design, and apply an editable
  starter set of covariance structures.
- Review planned observation sets, participant counts by visit and visit
  pair, and expected covariance parameter counts before fitting.
- See which model or sample conditions separate comparison groups.
- Read the step-by-step model-selection guide in Russian.

## lmmlab 0.0.7

### New features

- Plan eligible observations before fitting and opt into a common
  analysis cohort in the API or Shiny.
- Compare mixed models with local G/R sensitivity in the criterion
  corridor.
- Estimate treatment contrasts at a specified MMRM visit with the fitted
  degrees-of-freedom method.
- Run larger Shiny model grids in the background when callr is
  installed. Completed jobs can be resumed within the app session.

### Fixes

- Retain Gaussian models in the ranking when covariance equivalence
  cannot be verified.
- Report an unavailable LRT p-value when the reference distribution is
  unsuitable for the comparison.

## lmmlab 0.0.6

### New features

- Gaussian `glmmTMB` models with `resid = "VC"` can estimate a separate
  residual standard deviation for each `variance_by` group, with
  optional subject-level random effects.
- Shiny improves session recovery and navigation through fitted models
  and diagnostic plots.

## lmmlab 0.0.5

### New features

- [`lmm_spec()`](../reference/lmm_spec.md) accepts separate time columns
  for random slopes and spatial residual correlation. Gaussian `nlme`
  models can also estimate separate residual standard deviations by
  visit or another grouping column.
- Mixed Gaussian `nlme` diagnostics report how independently G and R
  parameters affect the marginal covariance on the observed schedules.
  They also check the residual and marginal covariance matrices by
  subject. Both reports are available in the session table export.
- Shiny and the console wizard expose the model component options and
  record them in the analysis journal.
- [`lmm_time_deviation()`](../reference/lmm_time_deviation.md)
  calculates actual minus planned visit time and summarizes within-visit
  variation. Candidate-specific time mappings support comparing discrete
  and spatial residual structures on the same observations.
- The component-times vignette shows visit-specific means, random
  slopes, adjustments for early or late visits, and discrete versus
  continuous residual correlation.

## lmmlab 0.0.4

### Fixes

- Model comparison groups now require identical fitted observation IDs.
  Fits on compressed visit lag grids are flagged and kept out of
  cross-engine pooling. Covariance extraction uses the visit levels
  retained by the fitted engine.
- Population-level predictions and residuals account for formula offsets
  in `lme4` and `glmmTMB`.
- GLMM uniformity and outlier tests use whole simulated data sets to
  calibrate their p-values, preserving within-subject dependence.
- Selection reports groups with no eligible model. Spatial fits retain
  diagnostics that do not require subject covariance matrices, and visit
  pairs with no shared subjects are reported with a count of zero.
- Independent Gaussian models in `nlme` work with a visit factor alone.
  Standalone code for the selected model retains the optimizer settings
  used by the fit.

## lmmlab 0.0.3

### Changes

- The application reports completed fits and their statuses as a plan
  runs. [`lmm_fit_all()`](../reference/lmm_fit_all.md) accepts an
  optional progress callback; session journals and generated scripts do
  not store it.
- The pkgdown site includes Russian translations of the diagnostics
  atlas and spatial-structures vignette, with an English/Russian link on
  each translated pair.
- The covariance heat maps print the number of subjects behind every
  pair of visits and shade the pairs seen in fewer than 30% of the
  largest count. [`lmm_diagnose()`](../reference/lmm_diagnose.md)
  reports the smallest eigenvalue of the model and of the empirical
  correlation matrix, and the plots and the printed report say when the
  empirical matrix, which is estimated pair by pair, is not positive
  definite.
- New vignette “Atlas of diagnostics”, generated from the same pages as
  the application tab (`scripts/make-atlas-vignette.R`).
- New tab “Atlas of diagnostics” in the application, with a page for
  each diagnostic plot: what it checks, how to read it, what it cannot
  tell, and patterns drawn from simulated studies with a known flaw next
  to a healthy reference, with the numbers behind each example. Pages
  exist for the residual plots and the covariance plots (semivariogram,
  autocorrelation, covariance and correlation heat maps, difference map,
  matrices of a subject) the subject plots (profiles, random-effect QQ
  and scatter, the matrix G, influence) and the plots of the
  non-Gaussian models (quantile residuals, calibration, binned
  residuals, dispersion and zero checks); the Diagnose tab links to the
  page of the plot it shows.
- `resid_visit` and `q_visit` show every observation next to the
  boxplot, with a fixed jitter, and mark the mean of each visit.
- Marginal (visit covariance) fits through `glmmTMB` on continuous time
  without a visit factor report per-subject covariance matrices built on
  the fitted time points, so the covariance diagnostics and the Cholesky
  residuals carry values there too. Pooling engines for Gaussian models
  compares across engines and collapses identical models into one entry.
- The “Model of group” selector of the Diagnose tab, and the matching
  wizard question, name each comparability group with its mean model and
  engine, as the Compare tab does.
- The information-criteria convention for REML fits is documented: the
  parameter count covers the covariance parameters only and the
  observation count drops the rank of the model matrix, so `AIC`, `AICc`
  and `BIC` of an `lmmlab` fit differ from
  [`stats::AIC`](https://rdrr.io/r/stats/AIC.html) and
  [`stats::BIC`](https://rdrr.io/r/stats/AIC.html) of the same engine
  object; ML fits are unaffected.
- The package documentation is written in roxygen markdown; topics
  cross-link and the formula in the REML note renders as text, not raw
  markup.
- New package emblem: the refA sticker ships as `man/figures/logo.png`
  (CRAN convention); the application icon and the site favicons derive
  from the hex icon of the same set.

## lmmlab 0.0.2

### Changes

- The package is licensed under the MIT license.
- The formulas in the application (the help texts of the covariance
  structures and the atlas) are typeset with KaTeX, bundled with the
  package; the TeX source is the fallback text, so the application
  renders its formulas without network access.
- `update-version.sh` at the package root stamps the version in every
  place it appears.

## lmmlab 0.0.1

First complete version of the package.

### Analysis path

- Data and roles: [`lmm_data()`](../reference/lmm_data.md),
  [`lmm_propose_roles()`](../reference/lmm_propose_roles.md),
  [`lmm_roles()`](../reference/lmm_roles.md),
  [`lmm_issues()`](../reference/lmm_issues.md); data issues have a code,
  a severity and a text, and an error blocks the specification.
- Specification: [`lmm_spec()`](../reference/lmm_spec.md) with every
  default listed,
  [`lmm_spec_engines()`](../reference/lmm_spec_engines.md),
  [`lmm_code()`](../reference/lmm_code.md) for `mmrm`, `nlme`, `lme4`
  and `glmmTMB`; families Gaussian, binomial, Poisson, negative
  binomial, Gamma and beta.
- Covariance structures: a registry of residual (R-side) and
  random-effect (G-side) structures with engine support probed against
  the engines; spatial structures for continuous time.
- Candidates and fits:
  [`lmm_candidates()`](../reference/lmm_candidates.md),
  [`lmm_plan()`](../reference/lmm_plan.md),
  [`lmm_fit_all()`](../reference/lmm_fit_all.md) with a deterministic
  ladder of optimizer settings and a status for every fit.
- Comparison and selection:
  [`lmm_compare()`](../reference/lmm_compare.md) (groups of comparable
  fits, Akaike weights, corridor, likelihood ratio tests with the
  boundary correction, equivalent structures, optional pooling of
  engines for Gaussian models),
  [`lmm_select()`](../reference/lmm_select.md).
- Diagnostics: [`lmm_diagnose()`](../reference/lmm_diagnose.md) for
  Gaussian models (covariance against empirical, variogram,
  autocorrelation, random effects, influence by leaving one subject out)
  and for non-Gaussian models (simulation-based quantile residuals with
  a seed from the specification hash, tests of uniformity, outliers,
  dispersion and zeros, a conditional Pearson dispersion ratio for
  counts, calibration, binned residuals);
  [`lmm_plot()`](../reference/lmm_plot.md) with one set of plots for
  Gaussian and another for non-Gaussian models, one theme,
  [`theme_lmmlab()`](../reference/theme_lmmlab.md).
- Interface: [`lmm_wizard()`](../reference/lmm_wizard.md) with three
  prompt back ends (console, scripted, preset), sessions with a
  replayable journal ([`lmm_session()`](../reference/lmm_session.md),
  [`lmm_session_save()`](../reference/lmm_session.md),
  [`lmm_session_load()`](../reference/lmm_session.md)),
  [`lmm_session_script()`](../reference/lmm_session.md).

### Application

- [`lmm_run()`](../reference/lmm_app.md),
  [`lmm_app()`](../reference/lmm_app.md) and the RStudio addins *lmmlab:
  model builder* and *lmmlab: atlas of covariance structures*: a Shiny
  application over the whole analysis (data, roles, model, structures,
  plan and fit, comparison and selection, diagnostics, script). It calls
  [`lmm_session_do()`](../reference/lmm_session.md), so its journal is
  the one of the wizard and exports as an R script. Every structure has
  an explanation in the application, and an atlas draws the matrix of a
  structure for chosen parameters. `shiny` and `bslib` are suggested
  packages.

- The formulas in the explanations of the application are typeset with
  KaTeX, bundled with the package (no network, no extra R package).

### Documentation

- Vignettes: getting started, a clinical-trial analysis with a residual
  covariance structure, random intercepts and slopes with a count model,
  and spatial structures for unequal spacing.
- Examples for the main functions.
