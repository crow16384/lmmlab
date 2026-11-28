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
#'   comparison, selection \tab [lmm_compare()], [lmm_select()] \cr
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
