# lmmlab: deterministic model selection for longitudinal mixed models

lmmlab takes a longitudinal data set through the analysis of a linear or
generalized linear mixed model: data checks, variable roles, a model
specification, a grid of candidate covariance structures, fits with four
engines (`mmrm`, `nlme`, `lme4`, `glmmTMB`), a comparison that respects
what can be compared, a selection, and diagnostics. Each step is a
function; the console wizard [`lmm_wizard()`](lmm_wizard.md) asks for
the same inputs and calls the same functions, and the application
[`lmm_run()`](lmm_app.md) offers the same steps with explanations of the
covariance structures.

## The path of an analysis

|  |  |
|----|----|
| data, roles | [`lmm_data()`](lmm_data.md), [`lmm_propose_roles()`](lmm_propose_roles.md), [`lmm_roles()`](lmm_roles.md), [`lmm_issues()`](lmm_issues.md) |
| specification | [`lmm_spec()`](lmm_spec.md), [`lmm_spec_engines()`](lmm_spec_engines.md), [`lmm_code()`](lmm_code.md), [`lmm_family_list()`](lmm_family_list.md), [`lmm_response_type()`](lmm_response_type.md) |
| covariance structures | [`lmm_cov_list()`](lmm_cov_list.md), [`lmm_ranef_list()`](lmm_ranef_list.md), [`lmm_cov()`](lmm_cov.md), [`lmm_cov_matrix()`](lmm_cov_matrix.md), [`lmm_cov_nested_in()`](lmm_cov_nested_in.md) |
| candidates and fits | [`lmm_candidates()`](lmm_candidates.md), [`lmm_plan()`](lmm_plan.md), [`lmm_fit_all()`](lmm_fit_all.md), [`lmm_fit()`](lmm_fit.md), [`lmm_fit_ladder()`](lmm_fit_ladder.md), [`lmm_fit_table()`](lmm_fit_table.md), [`lmm_get_fit()`](lmm_fit_table.md) |
| comparison, selection, contrasts | [`lmm_compare()`](lmm_compare.md), [`lmm_select()`](lmm_select.md), [`lmm_visit_contrast()`](lmm_visit_contrast.md), [`lmm_treatment_contrast()`](lmm_treatment_contrast.md) |
| results of a fit | [`lmm_coef()`](lmm_coef.md), [`lmm_residuals()`](lmm_residuals.md), [`lmm_vcov()`](lmm_vcov.md), [`lmm_ranef()`](lmm_vcov.md), [`lmm_cov_matrices()`](lmm_cov_matrices.md) |
| diagnostics | [`lmm_diagnose()`](lmm_diagnose.md), [`lmm_plots()`](lmm_plot.md), [`lmm_plot()`](lmm_plot.md), [`theme_lmmlab()`](theme_lmmlab.md) |
| wizard, sessions | [`lmm_wizard()`](lmm_wizard.md), [`lmm_session()`](lmm_session.md), [`lmm_session_script()`](lmm_session.md), [`lmm_prompt_script()`](lmm_prompt_script.md) |
| application | [`lmm_run()`](lmm_app.md), [`lmm_app()`](lmm_app.md), [`lmm_addin()`](lmm_app.md) |

## Principles

- **Deterministic.** Candidates, ties and optimizer attempts follow
  fixed orders. Simulation-based diagnostics take their seed from the
  hash of the specification and leave the random-number state of the
  session as it was.

- **Explicit.** Every defaulted choice is listed in the specification,
  every exclusion has a reason, every fit has a status (`ok`, `warning`,
  `singular`, `nonconverged`, `error`) and keeps its optimizer attempts.
  Nothing is overridden silently.

- **Comparable only where comparable.** Information criteria are
  compared within one family, link, estimation method, mean model and
  engine; for Gaussian models the engines can be pooled because the
  likelihoods of identical models agree.

- **Reproducible.** [`lmm_code()`](lmm_code.md) writes the code of a
  model for an engine without lmmlab;
  [`lmm_session_script()`](lmm_session.md) writes a whole analysis as a
  script of this package's functions; a saved session replays from its
  journal.

## Information criteria

[`lmm_fit()`](lmm_fit.md) computes AIC, AICc and BIC by one fixed
package-wide rule; the rule travels with every fit as `ic_rule` and is
printed with it. With `logLik` the likelihood as reported by the engine
and `k` and `n` as below:

- REML fits: `k` counts the covariance parameters only (variance
  components and correlation parameters), `n = nobs - rank(X)`, the
  residual degrees of freedom.

- ML fits: `k` counts fixed and covariance parameters, `n = nobs`.

- `AIC = -2 logLik + 2k`; `AICc = AIC + 2k(k+1)/(n-k-1)` (`NA` when
  `n - k - 1 <= 0`); `BIC = -2 logLik + k log(n)`. A non-finite `logLik`
  yields `NA` criteria and a `nonconverged` status.

REML is a likelihood for the covariance parameters: the fixed-effect
coefficients are profiled out, so they should not be charged in `k`, and
models with different mean models should not be compared through a REML
likelihood at all. Under the rule above the cost of the shared mean
model drops out and the criteria rank covariance and random-effect
structures on equal footing.

This is why the printed criteria differ from
[`stats::AIC()`](https://rdrr.io/r/stats/AIC.html) and
[`stats::BIC()`](https://rdrr.io/r/stats/AIC.html) applied to the raw
engine object: the generic counts every free parameter (fixed, variance,
correlation) and uses `n = nobs` even for a REML fit. For the CS fit of
[`mmrm::fev_data`](https://openpharma.github.io/mmrm/latest-tag/reference/fev_data.html)
on `FEV1 ~ ARMCD * AVISIT + FEV1_BL`, for example, the two fits agree to
the last digit (`logLik = -1776.239981`, identical coefficients, sigma
and rho), while [`stats::AIC`](https://rdrr.io/r/stats/AIC.html) of the
[`nlme::gls`](https://rdrr.io/pkg/nlme/man/gls.html) object is 3574.48
(k = 11, n = 537) and [`lmm_fit()`](lmm_fit.md) reports 3556.48 (k = 2,
n = 528). The difference is convention, not fit.

Each fit keeps the components (`logLik`, `nobs`, `rank_x`, `npar_fixed`,
`npar_cov`, and `k` and `n` inside `ic`), so a criterion under any other
convention can be recomputed from the record.
[`lmm_compare()`](lmm_compare.md) and [`lmm_select()`](lmm_select.md)
apply the same rule and compare criteria only within one family, link,
estimation method, mean model and engine (see Principles).

## Covariance structures

Structures are known by their mathematical definition, and the registry
says which engine fits which structure natively, by emulation or not at
all: [`lmm_cov_list()`](lmm_cov_list.md) for the residual (R-side)
structures of marginal models, [`lmm_ranef_list()`](lmm_ranef_list.md)
for the random-effect (G-side) structures. Non-Gaussian families use
random-effect structures only.

## Scripts of this repository

`scripts/run-doc-code.R` runs the code of a vignette or README without
rendering it, and `scripts/run-example-code.R` runs the examples of the
help pages. Neither builds or checks the package.

## Author

**Maintainer**: Vladimir Larchenko <crow16384@gmail.com>

Authors:

- Vladimir Larchenko <crow16384@gmail.com>

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height",
                   subject = "Seed", time_cont = "age")
lmm_candidates(study, space = "marginal")
#> <lmm_candidates> gaussian, REML: 5 kept, 11 excluded
#>   c001  marginal  VC                     nlme,glmmTMB
#>   c013  marginal  SP_EXP                 mmrm,nlme,glmmTMB
#>   c014  marginal  SP_GAU                 mmrm,nlme,glmmTMB
#>   c015  marginal  SP_SPH                 nlme
#>   c016  marginal  SP_LIN                 nlme
#> excluded:
#>   c002  marginal  DIAG_HET               DIAG_HET works on the visit index and needs a time_cat role.
#>   c003  marginal  CS                     CS works on the visit index and needs a time_cat role.
#>   c004  marginal  CSH                    CSH works on the visit index and needs a time_cat role.
#>   c005  marginal  AR1                    AR1 works on the visit index and needs a time_cat role.
#>   c006  marginal  ARH1                   ARH1 works on the visit index and needs a time_cat role.
#>   c007  marginal  TOEP                   TOEP works on the visit index and needs a time_cat role.
#>   c008  marginal  TOEPH                  TOEPH works on the visit index and needs a time_cat role.
#>   c009  marginal  ARMA11                 ARMA11 works on the visit index and needs a time_cat role.
#>   c010  marginal  ANTE1                  ANTE1 works on the visit index and needs a time_cat role.
#>   c011  marginal  ANTE1H                 ANTE1H works on the visit index and needs a time_cat role.
#>   c012  marginal  UN                     UN works on the visit index and needs a time_cat role.
```
