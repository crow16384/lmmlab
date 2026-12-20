# Keep the original predictor values, including inputs to transformed terms.
.contrast_predictors <- function(spec, data, rows) {
  vars <- all.vars(stats::as.formula(spec$fixed$formula)[[3L]])
  if (spec$roles$group %in% vars) data[rows, intersect(vars, names(data)), drop = FALSE]
}

.contrast_data <- function(fit, study) {
  if (!is.null(fit$contrast_data)) return(fit$contrast_data)
  spec <- fit$spec
  rows <- fit$frame$.row
  if (!is.null(study)) {
    if (!inherits(study, "lmm_study") || !identical(study$data_obj$hash, spec$study_hash)) {
      .abort("Supply the study used to fit this model.", "lmmlab_bad_arg")
    }
    env <- new.env(parent = globalenv())
    env$data <- study$data_obj$data
    eval(parse(text = .code_prelude(spec, fit$engine, rows_only = TRUE)), env)
    return(.contrast_predictors(spec, env$data, rows))
  }
  native <- fit$native
  data <- switch(fit$engine,
    mmrm = native$tmb_data$full_frame,
    nlme = if (inherits(native, "lme")) native$data,
    stats::model.frame(native))
  vars <- all.vars(stats::as.formula(spec$fixed$formula)[[3L]])
  if (!all(vars %in% names(data)) || !all(rows %in% rownames(data))) {
    .abort("The fitted predictors could not be recovered. Supply the original study or refit the model.",
           "lmmlab_not_available")
  }
  data[rows, vars, drop = FALSE]
}

.contrast_info <- function(fit, study = NULL) {
  .check_fit(fit)
  if (!fit$status %in% c("ok", "warning", "singular")) {
    .abort("Treatment contrasts require a converged fit.", "lmmlab_not_available")
  }
  spec <- fit$spec
  group <- spec$roles$group
  form <- stats::as.formula(spec$fixed$formula)
  vars <- all.vars(form[[3L]])
  if (!group %in% vars) {
    .abort("The fixed-effects formula must include the treatment group role.", "lmmlab_not_available")
  }
  if (!requireNamespace("emmeans", quietly = TRUE)) {
    .abort("Install emmeans to estimate treatment contrasts.", "lmmlab_not_available")
  }
  data <- .contrast_data(fit, study)
  groups <- as.character(.sorted_unique(data[[group]]))
  if (length(groups) < 2L) {
    .abort("At least two treatment groups must occur in the fitted rows.", "lmmlab_not_available")
  }

  term_spec <- stats::terms(form)
  terms <- attr(term_spec, "factors")
  expressions <- lapply(rownames(terms), str2lang)
  term_vars <- lapply(expressions, all.vars)
  coerced_factors <- unlist(lapply(expressions, function(x) {
    if (is.call(x) && utils::tail(all.names(x[[1L]]), 1L) %in% c("factor", "as.factor", "ordered") &&
        is.symbol(x[[2L]])) as.character(x[[2L]])
  }), use.names = FALSE)
  is_categorical <- function(x) is.factor(x) || is.character(x) || is.logical(x)
  visit <- spec$time$vis_var
  time <- spec$time$cont_var
  # A shared time column may be explicitly factored in a user formula.
  if (!visit %in% vars && time %in% coerced_factors) visit <- time
  has_visit <- visit %in% vars && (is_categorical(data[[visit]]) || visit %in% coerced_factors)
  has_time <- time %in% vars && is.numeric(data[[time]]) && !time %in% coerced_factors
  uses_time <- vapply(term_vars, function(x) time %in% x, logical(1))
  bare_time <- vapply(expressions, function(x) is.symbol(x) && identical(as.character(x), time), logical(1))
  uses_group <- vapply(term_vars, function(x) group %in% x, logical(1))
  visit_terms <- vapply(term_vars, function(x) visit %in% x, logical(1))
  group_visit_interaction <- any(attr(term_spec, "order") > 1L &
                                 colSums(terms[visit_terms, , drop = FALSE] > 0) > 0 &
                                 colSums(terms[uses_group, , drop = FALSE] > 0) > 0)
  interaction <- any(colSums(terms[uses_time, , drop = FALSE] > 0) > 0 &
                     colSums(terms[uses_group, , drop = FALSE] > 0) > 0)
  reasons <- c(visits = if (has_visit) "" else "The fixed-effects formula needs a categorical visit term.",
               times = if (has_time) "" else "The fixed-effects formula needs a numeric time term.",
               slopes = if (!has_time && has_visit) "Visit is categorical, so the model has no numeric time slope."
                        else if (!has_time) "The fixed-effects formula needs a numeric time term."
                        else if (any(uses_time & !bare_time)) "Time is transformed or nonlinear in the fixed-effects formula."
                        else if (has_visit && group_visit_interaction) "A treatment-by-visit interaction can absorb the numeric treatment slope when visit and numeric time describe the same schedule."
                        else if (!interaction) "The model has a common slope because it has no treatment-by-time interaction."
                        else "")

  link <- spec$link
  scale <- if (fit$family == "gaussian") "outcome" else
    switch(link, logit = "log odds", log = "log mean", paste(link, "link"))
  list(data = data, group = group, groups = groups, visit = visit, time = time,
       visits = if (has_visit) as.character(.sorted_unique(data[[visit]])) else character(),
       reasons = reasons, scale = scale, conditional = fit$family != "gaussian",
       factors = union(names(data)[vapply(data, is_categorical, logical(1))], coerced_factors))
}

.contrast_time_range <- function(info, treatment, reference) {
  times <- info$data[[info$time]]
  groups <- as.character(info$data[[info$group]])
  a <- range(times[groups == treatment])
  b <- range(times[groups == reference])
  c(max(a[1L], b[1L]), min(a[2L], b[2L]))
}

.contrast_grid <- function(fit, info, at, slopes) {
  # gls coefficients use residual N - p. Pass it explicitly to avoid refitting
  # covariance parameters via emmeans' automatic Satterthwaite method.
  args <- list(object = fit$native, data = info$data, at = at, cov.reduce = mean,
               cov.keep = character(), nesting = NULL, options = list())
  if (inherits(fit$native, "gls")) args$options$df <- fit$nobs - fit$npar_fixed
  if (slopes) {
    args$var <- info$time
    return(do.call(emmeans::emtrends, args))
  }
  do.call(emmeans::ref_grid, args)
}

.contrast_summary <- function(object, level) {
  x <- summary(object, infer = c(TRUE, TRUE), level = level, adjust = "none", type = "link")
  data.frame(estimate = x[[attr(x, "estName")]], se = x$SE, df = x$df,
             lower = x[[attr(x, "clNames")[1L]]], upper = x[[attr(x, "clNames")[2L]]],
             p.value = x$p.value)
}

#' Compare two treatment groups in a fitted model
#'
#' Estimates treatment minus reference using emmeans. Gaussian models use the
#' outcome scale. Generalized mixed models use the conditional link scale.
#' Numeric covariates are held at their fitted-row means and other factors
#' are averaged equally over their fitted levels.
#'
#' @param fit A converged `lmm_fit` from mmrm, nlme, lme4 or glmmTMB.
#' @param treatment,reference Character labels of two distinct groups in the fitted rows.
#' @param mode One of `"visits"`, `"times"` or `"slopes"`. Slopes are per
#'   unit of numeric time and require a linear treatment-by-time interaction.
#' @param visits Character vector of visit labels for `mode = "visits"`.
#' @param times Numeric vector of model evaluation times for `mode = "times"`.
#'   Each time must be in the intersection of the groups' observed ranges.
#' @param level Confidence level for pointwise intervals.
#' @param study Optional original `lmm_study` for recovering predictors from
#'   older fit records.
#' @return A list with `contrast` (one row per requested comparison with
#'   estimate, standard error, degrees of freedom, interval, two-sided
#'   p-value and any reason for unavailability). Multiple visits or times
#'   also have `p.holm`, adjusted using the full number of requests. The
#'   `slopes` table gives individual group slopes when requested. The list
#'   also reports the inference method, scale, confidence level, fitted
#'   covariate settings and reference grid.
#' @examples
#' if (requireNamespace("mmrm", quietly = TRUE) && requireNamespace("emmeans", quietly = TRUE)) {
#'   study <- lmm_roles(mmrm::fev_data, response = "FEV1", subject = "USUBJID",
#'                      group = "ARMCD", time_cat = "AVISIT", baseline = "FEV1_BL")
#'   fit <- lmm_fit(lmm_spec(study, resid = "CS"), study, "mmrm")
#'   lmm_treatment_contrast(fit, "TRT", "PBO", visits = c("VIS1", "VIS4"))$contrast
#' }
#' @export
lmm_treatment_contrast <- function(fit, treatment, reference,
                                   mode = c("visits", "times", "slopes"),
                                   visits = NULL, times = NULL, level = 0.95, study = NULL) {
  mode <- match.arg(mode)
  info <- .contrast_info(fit, study)
  pair <- c(treatment, reference)
  if (!is.character(treatment) || !is.character(reference) ||
      length(treatment) != 1L || length(reference) != 1L || anyDuplicated(pair) ||
      !all(pair %in% info$groups)) {
    .abort("Choose two distinct treatment groups from the fitted rows.", "lmmlab_bad_arg")
  }
  if (!is.numeric(level) || length(level) != 1L || is.na(level) || level <= 0 || level >= 1) {
    .abort("The confidence level must be between zero and one.", "lmmlab_bad_arg")
  }
  if (nzchar(info$reasons[[mode]])) .abort(info$reasons[[mode]], "lmmlab_not_available")

  data <- info$data
  group <- info$group
  strata <- switch(mode, visits = info$visit, times = info$time, slopes = NULL)
  slopes <- mode == "slopes"
  points <- switch(mode, visits = visits, times = times, slopes = NA)
  reason <- rep("", length(points))
  if (mode == "visits") {
    if (!is.character(visits) || !length(visits) || anyNA(visits) || any(!nzchar(visits))) {
      .abort("Choose one or more visits.", "lmmlab_bad_arg")
    }
    for (arm in pair) {
      observed <- data[[strata]][as.character(data[[group]]) == arm]
      missing <- visits %in% info$visits & !visits %in% as.character(observed)
      reason[missing] <- paste0("No fitted observations for ", arm, " at this visit.")
    }
    reason[!visits %in% info$visits] <- "This visit did not occur in the fitted rows."
  }
  if (mode == "times") {
    if (!is.numeric(times) || !length(times) || any(!is.finite(times))) {
      .abort("Enter one or more finite numeric times.", "lmmlab_bad_arg")
    }
    bounds <- .contrast_time_range(info, treatment, reference)
    outside <- times < bounds[1L] | times > bounds[2L]
    reason[outside] <- if (bounds[1L] > bounds[2L]) "The fitted time ranges of the two groups do not overlap."
      else sprintf("Outside the shared observed time range [%s, %s].", bounds[1L], bounds[2L])
  }

  covariates <- data[setdiff(names(data), c(group, strata))]
  factor_settings <- lapply(covariates[intersect(names(covariates), info$factors)], .sorted_unique)
  numeric_settings <- lapply(covariates[setdiff(names(covariates), info$factors)], function(x) {
    if (is.numeric(x)) mean(x) else NULL
  })
  numeric_settings <- Filter(Negate(is.null), numeric_settings)
  table <- data.frame(treatment = treatment, reference = reference, estimate = NA_real_,
                      se = NA_real_, df = NA_real_, lower = NA_real_, upper = NA_real_,
                      p.value = NA_real_, reason = reason)
  if (!slopes) table <- cbind(stats::setNames(data.frame(points), sub("s$", "", mode)), table)
  result <- list(contrast = table, slopes = NULL, df_method = NULL, level = level, mode = mode,
                 scale = info$scale, conditional = info$conditional, weights = "equal",
                 numeric_covariates = numeric_settings, factor_covariates = factor_settings,
                 time_variable = if (slopes) info$time else strata, reference_grid = NULL)
  available <- which(!nzchar(reason))
  if (length(available)) {
    arms <- .sorted_unique(data[[group]])
    at <- c(numeric_settings, factor_settings, stats::setNames(list(arms[match(pair, as.character(arms))]), group))
    if (!slopes) {
      # Use the original data type for factor-coded numeric visits.
      values <- if (mode == "visits") .sorted_unique(data[[strata]]) else unique(times)
      at[[strata]] <- values[match(points[available], if (mode == "visits") as.character(values) else values)]
      at[[strata]] <- unique(at[[strata]])
    }
    grid <- .contrast_grid(fit, info, at, slopes)
    means <- emmeans::emmeans(grid, specs = group, by = strata, weights = "equal")
    labels <- as.character(means@grid[[group]])
    if (!all(pair %in% labels)) {
      .abort("Both groups must occur in the fitted reference grid.", "lmmlab_not_available")
    }
    first <- if (slopes) seq_along(labels) else which(means@grid[[strata]] == means@grid[[strata]][1L])
    weights <- as.numeric(labels[first] == treatment) - as.numeric(labels[first] == reference)
    effect <- emmeans::contrast(means, list(difference = weights), adjust = "none", ratios = FALSE)
    estimates <- .contrast_summary(effect, level)
    if (!slopes) estimates <- estimates[match(points[available], effect@grid[[strata]]), , drop = FALSE]
    table[available, names(estimates)] <- estimates
    unavailable <- available[!is.finite(estimates$estimate) | !is.finite(estimates$se)]
    table$reason[unavailable] <- "This treatment contrast is not estimable."
    method <- attr(effect@dffun, "mesg")
    result$df_method <- if (fit$engine == "mmrm" || inherits(fit$native, "gls")) fit$df_method
      else if (!is.null(method)) method
      else if ("adjV" %in% names(effect@dfargs)) "Kenward-Roger"
      else if ("dof_satt" %in% names(effect@dfargs)) "Satterthwaite"
      else if (any(is.finite(estimates$df))) "residual"
      else "asymptotic (Wald z)"
    result$reference_grid <- grid@grid
    if (slopes) result$slopes <- cbind(group = labels, .contrast_summary(means, level))
  }
  if (!slopes && nrow(table) > 1L) {
    table$p.holm <- stats::p.adjust(table$p.value, method = "holm", n = nrow(table))
  }
  result$contrast <- table
  result
}
