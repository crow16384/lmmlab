# Changelog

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
