#' Treatment contrast at one MMRM visit
#'
#' Uses the fitted mmrm model and its degrees-of-freedom method. The contrast is
#' `treatment - reference`, with a pointwise confidence interval and a two-sided
#' p-value. Numeric covariates are reduced to their fitted-data means by the
#' reference grid. Factor covariates are averaged according to `weights`.
#'
#' @param fit A converged `lmm_fit` from mmrm with group and categorical visit
#'   terms in the fixed-effects formula.
#' @param visit A fitted visit level.
#' @param treatment,reference Two different treatment levels.
#' @param level Confidence level between zero and one.
#' @param weights Factor averaging in the reference grid, either `"equal"` or
#'   `"proportional"` to the observed frequencies.
#' @return A list with `contrast` (one row with estimate, standard error,
#'   degrees of freedom, interval and p-value), `df_method`, `level`, `weights`,
#'   and `reference_grid` with the covariate values and grid frequencies.
#' @examples
#' if (requireNamespace("mmrm", quietly = TRUE) && requireNamespace("emmeans", quietly = TRUE)) {
#'   study <- lmm_roles(mmrm::fev_data, response = "FEV1", subject = "USUBJID",
#'                      group = "ARMCD", time_cat = "AVISIT", baseline = "FEV1_BL")
#'   fit <- lmm_fit(lmm_spec(study, resid = "CS"), study, "mmrm")
#'   lmm_visit_contrast(fit, visit = "VIS4", treatment = "TRT", reference = "PBO")
#' }
#' @export
lmm_visit_contrast <- function(fit, visit, treatment, reference, level = 0.95,
                               weights = c("equal", "proportional")) {
  .check_fit(fit)
  if (!identical(fit$engine, "mmrm") || !fit$status %in% c("ok", "warning")) {
    .abort("A usable, converged mmrm fit is required.", "lmmlab_not_available")
  }
  args <- list(visit, treatment, reference)
  if (!all(vapply(args, function(x) is.character(x) && length(x) == 1L && !is.na(x), logical(1))) ||
      identical(treatment, reference)) {
    .abort("Supply one visit and two distinct treatment levels.", "lmmlab_bad_arg")
  }
  if (!is.numeric(level) || length(level) != 1L || is.na(level) || level <= 0 || level >= 1) {
    .abort("The confidence level must be between zero and one.", "lmmlab_bad_arg")
  }
  weights <- match.arg(weights)
  group <- fit$spec$roles$group
  visit_var <- fit$spec$time$vis_var
  vars <- all.vars(stats::as.formula(fit$spec$fixed$formula)[[3L]])
  if (!all(c(group, visit_var) %in% vars) || !visit %in% fit$frame$visit) {
    .abort("The fixed formula must include the treatment and visit roles, and the visit must occur in the fitted rows.",
           "lmmlab_bad_arg")
  }
  if (!requireNamespace("emmeans", quietly = TRUE)) {
    .abort("Install emmeans to estimate visit contrasts.", "lmmlab_not_available")
  }
  grid <- emmeans::ref_grid(fit$native, at = stats::setNames(list(visit), visit_var),
                             cov.reduce = mean, cov.keep = character())
  means <- emmeans::emmeans(grid, specs = group, by = visit_var, weights = weights)
  groups <- as.character(as.data.frame(means)[[group]])
  if (!all(c(treatment, reference) %in% groups)) {
    .abort("Both treatment levels must occur in the fitted reference grid.", "lmmlab_bad_arg")
  }
  contrast <- as.numeric(groups == treatment) - as.numeric(groups == reference)
  effects <- emmeans::contrast(means, list(difference = contrast), adjust = "none")
  result <- as.data.frame(summary(effects, infer = c(TRUE, TRUE), level = level))
  if (nrow(result) != 1L || !is.finite(result$estimate) || !is.finite(result$SE)) {
    .abort("This treatment contrast is not estimable at the requested visit.", "lmmlab_not_available")
  }
  table <- data.frame(visit = visit, treatment = treatment, reference = reference,
                      estimate = result$estimate, se = result$SE, df = result$df,
                      lower = result$lower.CL, upper = result$upper.CL, p.value = result$p.value)
  list(contrast = table, df_method = fit$df_method, level = level, weights = weights,
       reference_grid = grid@grid)
}
