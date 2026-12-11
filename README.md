# lmmlab <img src="man/figures/logo.png" align="right" height="139" alt="lmmlab logo" />

A guided, deterministic workflow for longitudinal linear and generalized linear mixed models.
lmmlab takes a data set through variable roles, a model specification, a grid of candidate covariance
structures (residual and random-effect), fits with `mmrm`, `nlme`, `lme4` and `glmmTMB`, a comparison that
only compares what can be compared, a selection, and diagnostics. Every step is a function; a console
wizard asks for the same inputs and calls the same functions.

* **Deterministic.** Candidates, ties and optimizer attempts follow fixed orders; simulations take their
  seed from the hash of the specification and leave your random-number state alone.
* **Explicit.** Every default is listed, every exclusion has a reason, every fit has a status (`ok`,
  `warning`, `singular`, `nonconverged`, `error`) and keeps its optimizer attempts.
* **Reproducible.** `lmm_code()` writes the code of a model for an engine without lmmlab; a session
  keeps a journal that replays, and writes the whole analysis as an R script.

## Installation

From the source directory:

```
R CMD INSTALL .
```

lmmlab imports `nlme`, `ggplot2` and `cli`. The other engines (`mmrm`, `lme4`, `glmmTMB`) are used when
installed; `lmm_spec_engines()` shows which engines can fit a specification and how.

## A short analysis

```r
library(lmmlab)

trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)

study <- lmm_roles(lmm_data(trees, name = "Loblolly"),
                   response = "height", subject = "Seed", time_cont = "age")
cands <- lmm_candidates(study, space = "marginal")      # which structures can be fitted, and why not
plan  <- lmm_plan(cands, engines = "nlme")
set   <- lmm_fit_all(plan, study)                       # fixed ladder of optimizer settings per fit
cmp   <- lmm_compare(set, criterion = "BIC")            # groups, weights, corridor, boundary-corrected LRT
sel   <- lmm_select(cmp)                                # the recommendation; your own choice by job id
dg    <- lmm_diagnose(sel$fit[[1]], study)              # covariance, residuals, influence
lmm_plot(dg, "variogram")
lmm_code(sel$fit[[1]]$spec, "nlme")                     # the model as plain nlme code
```

The same analysis with questions:

```r
# interactive: the wizard asks on the console
session <- lmm_wizard(trees)                            # console; every answer goes into a journal
lmm_session_script(session)                             # the analysis as R code
lmm_session_save(session, "analysis-session.rds")
session <- lmm_session_load("analysis-session.rds", data = trees)   # checks the data hash, replays
```

`lmm_prompt_preset()` and `lmm_prompt_script()` replace the console for reruns and tests.

The same analysis as an application (RStudio menu *Addins*, or `lmm_run()`):

```r
# interactive: opens the application
lmm_run()                                # data, roles, model, structures, fit, compare, diagnose, script
lmm_run(data = trees)                    # starts with a data frame
```

The application needs `shiny` and `bslib`, which are suggested, not required. It builds the same session
journal as the wizard, so its last tab gives the analysis as an R script. Every covariance structure has an
explanation (formula, number of parameters, when to use it, what to watch for), and the *Atlas of structures*
tab draws the covariance and correlation matrix of a structure for parameters you choose. After installing
the package, restart RStudio once so that the two addins appear in the menu.

## What it covers

| Area | Content |
|------|---------|
| Responses | Gaussian; binomial (Bernoulli), Poisson, negative binomial, Gamma and beta as GLMM |
| Residual structures (marginal models) | `VC`, `DIAG_HET`, `CS`, `CSH`, `AR1`, `ARH1`, `TOEP`, `TOEPH`, `ARMA11`, `ANTE1`, `ANTE1H`, `UN`, and the spatial `SP_EXP`, `SP_GAU`, `SP_SPH`, `SP_LIN` |
| Random-effect structures | random intercept; random intercept and slope, uncorrelated or correlated |
| Comparison | Akaike weights, a corridor, likelihood ratio tests with boundary correction, equivalent structures, pooling of engines for Gaussian models |
| Diagnostics | Gaussian: covariance against the data, variogram, autocorrelation, random effects, leave-one-subject-out influence. Non-Gaussian: simulation-based quantile residuals, uniformity, outliers, dispersion, zeros, conditional Pearson dispersion (counts), calibration, binned residuals |

Use `lmm_plan(..., study = study, cohort = "common")` to fit every candidate
on the same eligible observations. Use `lmm_compare(..., gr_diagnostics = TRUE)`
to show local G/R sensitivity for supported mixed models inside the criterion corridor.
With a fitted `mmrm` model, `lmm_visit_contrast()` estimates a treatment difference
at a requested visit. The result includes a confidence interval, degrees of freedom,
and the reference grid. It requires `emmeans`.

## Limits

* `lme4` has no residual covariance structure, so marginal models use `mmrm`, `nlme` or `glmmTMB`.
* Non-Gaussian families use random-effect structures only.
* `glmmTMB` cannot simulate conditionally on the estimated random effects, so `re = "fitted"` in the
  residual checks is for `lme4` fits.
* The roles `weights` and `cluster_outer` can be assigned but are not used by the specification yet.
* Zero-inflation and dispersion sub-models, and ordinal or multinomial responses, are not covered.
* The simulation-based dispersion check is a weak detector of overdispersion when new random effects are
  simulated. For counts, `conditional_dispersion` (Pearson chi-square over the residual degrees of freedom)
  is sharper; it tests overdispersion only and is conservative (see `vignette("random-slopes")`).

## Documentation

* `vignette("lmmlab")`: the whole path on one example, and the wizard.
* `vignette("app")`: the application, tab by tab, and how it relates to the scripting API.
* `vignette("model-selection-ru")`: a detailed Russian step-by-step guide to model selection in the GUI.
* `vignette("mmrm-trial")`: a trial with a residual covariance structure, several engines, diagnostics.
* `vignette("random-slopes")`: random intercepts and slopes, boundary estimates, a count model.
* `vignette("spatial-structures")`: continuous time with unequal spacing.
* `?lmmlab` has the map of the functions; every function has examples.

## Checks

```
Rscript -e 'testthat::test_local(".")'          # tests; set NOT_CRAN=true for the plot snapshots
Rscript scripts/run-doc-code.R vignettes/*.Rmd  # runs the code of the vignettes without rendering
Rscript scripts/run-example-code.R              # runs the examples of every help page
Rscript scripts/check-engines.R                 # executable parity checks and engine versions
```

Building and checking the package (`R CMD build`, `R CMD check`) and rendering the vignettes are done
on request; the scripts above do none of that.
