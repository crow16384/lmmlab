#' lmmlab: deterministic model selection for longitudinal mixed models
#'
#' lmmlab takes a longitudinal data set through the analysis of a linear or generalized linear mixed
#' model: data checks, variable roles, a model specification, a grid of candidate covariance
#' structures, fits with four engines (`mmrm`, `nlme`, `lme4`, `glmmTMB`), a comparison that respects
#' what can be compared, a selection, and diagnostics. Each step is a function; the console wizard
#' [lmm_wizard()] asks for the same inputs and calls the same functions, and the application [lmm_run()]
#' offers the same steps with explanations of the covariance structures.
#'
#' @section The path of an analysis:
#' \tabular{ll}{
#'   data, roles \tab [lmm_data()], [lmm_propose_roles()], [lmm_roles()], [lmm_issues()] \cr
#'   specification \tab [lmm_spec()], [lmm_spec_engines()], [lmm_code()], [lmm_family_list()],
#'     [lmm_response_type()] \cr
#'   covariance structures \tab [lmm_cov_list()], [lmm_ranef_list()], [lmm_cov()], [lmm_cov_matrix()],
#'     [lmm_cov_nested_in()] \cr
#'   candidates and fits \tab [lmm_candidates()], [lmm_plan()], [lmm_fit_all()], [lmm_fit()],
#'     [lmm_fit_ladder()], [lmm_fit_table()], [lmm_get_fit()] \cr
#'   comparison, selection, contrasts \tab [lmm_compare()], [lmm_select()], [lmm_visit_contrast()], [lmm_treatment_contrast()] \cr
#'   results of a fit \tab [lmm_coef()], [lmm_residuals()], [lmm_vcov()], [lmm_ranef()],
#'     [lmm_cov_matrices()] \cr
#'   diagnostics \tab [lmm_diagnose()], [lmm_plots()], [lmm_plot()], [theme_lmmlab()] \cr
#'   wizard, sessions \tab [lmm_wizard()], [lmm_session()], [lmm_session_script()],
#'     [lmm_prompt_script()] \cr
#'   application \tab [lmm_run()], [lmm_app()], [lmm_addin()] \cr
#' }
#'
#' @section Principles:
#' - **Deterministic.** Candidates, ties and optimizer attempts follow fixed orders. Simulation-based
#'   diagnostics take their seed from the hash of the specification and leave the random-number
#'   state of the session as it was.
#' - **Explicit.** Every defaulted choice is listed in the specification, every exclusion has a
#'   reason, every fit has a status (`ok`, `warning`, `singular`, `nonconverged`, `error`) and keeps its
#'   optimizer attempts. Nothing is overridden silently.
#' - **Comparable only where comparable.** Information criteria are compared within one family,
#'   link, estimation method, mean model and engine; for Gaussian models the engines can be pooled
#'   because the likelihoods of identical models agree.
#' - **Reproducible.** [lmm_code()] writes the code of a model for an engine without lmmlab;
#'   [lmm_session_script()] writes a whole analysis as a script of this package's functions; a saved
#'   session replays from its journal.
#'
#' @section Information criteria:
#' `lmm_fit()` computes AIC, AICc and BIC by one fixed package-wide rule; the rule travels with
#' every fit as `ic_rule` and is printed with it. With `logLik` the likelihood as reported by the
#' engine and `k` and `n` as below:
#'
#' - REML fits: `k` counts the covariance parameters only (variance components and correlation
#'   parameters), `n = nobs - rank(X)`, the residual degrees of freedom.
#' - ML fits: `k` counts fixed and covariance parameters, `n = nobs`.
#' - `AIC = -2 logLik + 2k`; `AICc = AIC + 2k(k+1)/(n-k-1)` (`NA` when `n - k - 1 <= 0`);
#'   `BIC = -2 logLik + k log(n)`. A non-finite `logLik` yields `NA` criteria and a
#'   `nonconverged` status.
#'
#' REML is a likelihood for the covariance parameters: the fixed-effect coefficients are profiled
#' out, so they should not be charged in `k`, and models with different mean models should not be
#' compared through a REML likelihood at all. Under the rule above the cost of the shared mean
#' model drops out and the criteria rank covariance and random-effect structures on equal footing.
#'
#' This is why the printed criteria differ from `stats::AIC()` and `stats::BIC()` applied to the
#' raw engine object: the generic counts every free parameter (fixed, variance, correlation) and
#' uses `n = nobs` even for a REML fit. For the CS fit of `mmrm::fev_data` on
#' `FEV1 ~ ARMCD * AVISIT + FEV1_BL`, for example, the two fits agree to the last digit
#' (`logLik = -1776.239981`, identical coefficients, sigma and rho), while `stats::AIC` of the
#' `nlme::gls` object is 3574.48 (k = 11, n = 537) and `lmm_fit()` reports 3556.48 (k = 2, n = 528).
#' The difference is convention, not fit.
#'
#' Each fit keeps the components (`logLik`, `nobs`, `rank_x`, `npar_fixed`, `npar_cov`, and `k`
#' and `n` inside `ic`), so a criterion under any other convention can be recomputed from the
#' record. [lmm_compare()] and [lmm_select()] apply the same rule and compare criteria only within
#' one family, link, estimation method, mean model and engine (see Principles).
#'
#' @section Covariance structures:
#' Structures are known by their mathematical definition, and the registry says which engine fits which
#' structure natively, by emulation or not at all: [lmm_cov_list()] for the residual (R-side) structures
#' of marginal models, [lmm_ranef_list()] for the random-effect (G-side) structures. Non-Gaussian
#' families use random-effect structures only.
#'
#' @section Scripts of this repository:
#' `scripts/run-doc-code.R` runs the code of a vignette or README without rendering it, and
#' `scripts/run-example-code.R` runs the examples of the help pages. Neither builds or checks the package.
#'
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height",
#'                    subject = "Seed", time_cont = "age")
#' lmm_candidates(study, space = "marginal")
#' @keywords internal
"_PACKAGE"

# `density` is the computed variable of ggplot2::after_stat() in the histograms
utils::globalVariables("density")
