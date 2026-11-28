# Diagnostics: influence of subjects and the lmm_diagnose() object ----------------------------

# Covariance parameters as one numeric vector, comparable between a fit and its refits.
.cov_summary <- function(fit) {
  vc <- fit$varcomp
  if (!is.null(vc$G)) {
    G <- vc$G
    return(c(G[lower.tri(G, diag = TRUE)], sigma2 = if (is.null(vc$sigma)) NA_real_ else vc$sigma^2))
  }
  if (!is.null(vc$visit_cov)) { V <- vc$visit_cov; return(V[lower.tri(V, diag = TRUE)]) }
  NA_real_
}

# Leave-one-subject-out refits. Deterministic: subjects in sorted order, same engine, same code,
# same control. Cook's distance of the fixed effects uses the covariance matrix of the full fit.
.diag_influence <- function(fit, study, max_subjects) {
  data <- study$data_obj$data; sc <- fit$spec$roles$subject
  subs <- sort(unique(as.character(fit$frame$subject)))
  if (length(subs) > max_subjects) {
    .abort(sprintf("Influence needs %d refits, above the cap of %d. Raise `max_subjects` or use influence = \"no\".",
                   length(subs), max_subjects), "lmmlab_plan_cap")
  }
  V <- lmm_vcov(fit); b <- stats::setNames(fit$coef$estimate, fit$coef$term); se <- stats::setNames(fit$coef$se, fit$coef$term)
  Vinv <- tryCatch(solve(V), error = function(e) NULL)
  th <- .cov_summary(fit); p <- length(b)
  rows <- lapply(subs, function(s) {
    d <- data[as.character(data[[sc]]) != s, , drop = FALSE]
    f <- .ladder_core(fit$spec, d, fit$engine, FALSE, .run_fit(fit$spec, d, fit$engine, FALSE, NULL))
    # a refit that stays nonconverged after the ladder carries no trustworthy numbers
    if (!(f$status %in% .ladder_accept) || is.null(f$coef)) {
      return(data.frame(subject = s, cook_beta = NA_real_, dfbetas_max = NA_real_, cov_change = NA_real_, status = f$status, stringsAsFactors = FALSE))
    }
    bi <- stats::setNames(f$coef$estimate, f$coef$term)
    if (!all(names(b) %in% names(bi))) {
      return(data.frame(subject = s, cook_beta = NA_real_, dfbetas_max = NA_real_, cov_change = NA_real_, status = f$status, stringsAsFactors = FALSE))
    }
    db <- b - bi[names(b)]
    cook <- if (is.null(Vinv)) NA_real_ else as.numeric(t(db) %*% Vinv %*% db) / p
    ti <- .cov_summary(f)
    cc <- if (length(ti) == length(th) && all(is.finite(th)) && all(is.finite(ti))) sqrt(sum((ti - th)^2)) / sqrt(sum(th^2)) else NA_real_
    data.frame(subject = s, cook_beta = cook, dfbetas_max = max(abs(db / se[names(b)])), cov_change = cc, status = f$status, stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows); rownames(out) <- NULL
  out$flag <- !is.na(out$cook_beta) & out$cook_beta > 4 / length(subs)
  out
}

#' Diagnostics of a fitted Gaussian model
#'
#' Collects the numeric diagnostics that the printed report and the plots are built from. The
#' object is deterministic: refits for the influence analysis run in sorted subject order with the
#' same engine and settings, and nothing is random.
#'
#' Contents: `residuals` (marginal, conditional, Pearson and decorrelated (Cholesky) residuals next
#' to the observation key); `missing` (observations by visit or time point); `boundary` (variance
#' components and boundary flags); `cov_compare` (model-implied against empirical covariance of
#' the marginal residuals by visit, when the time is a visit factor); `variogram` (semivariogram of
#' the marginal residuals, empirical against the model, over the same pairs); `acf` (autocorrelation
#' of the decorrelated residuals by lag); `ranef` (predicted random effects); `influence`
#' (leave-one-subject-out, each refit with the optimizer ladder; a refit that still does not converge leaves its values empty: Cook's distance of the fixed effects with the full model's covariance
#' matrix, the largest standardised change of a coefficient, and the relative change of the
#' covariance parameters). Cook's distance above `4 / n_subjects` is flagged; that is a common
#' convention, not a test.
#'
#' Non-Gaussian fits are covered by the quantile-residual diagnostics of the GLMM stage and are
#' refused here (`lmmlab_not_available`).
#'
#' @param fit An `lmm_fit` (Gaussian, status other than `error`).
#' @param study The `lmm_study` of the fit; needed for the influence analysis and to count dropped rows.
#' @param influence `"auto"` (run when `study` is given and the number of subjects is within
#'   `max_subjects`), `"yes"` or `"no"`.
#' @param max_subjects Largest number of subject refits allowed.
#' @return An `lmm_diagnosis`.
#' @export
lmm_diagnose <- function(fit, study = NULL, influence = c("auto", "yes", "no"), max_subjects = 300L) {
  .check_fit(fit)
  influence <- match.arg(influence)
  if (!identical(fit$family, "gaussian")) {
    .abort("Diagnostics of non-Gaussian models are provided by the GLMM stage (quantile residuals); not available for this fit.", "lmmlab_not_available")
  }
  if (!is.null(study)) {
    if (!inherits(study, "lmm_study")) .spec_abort("`study` must be an lmm_study.", "study")
    if (!identical(fit$spec$study_hash, study$data_obj$hash)) {
      .abort("The fit was made from different data than `study` (hash mismatch).", c("lmmlab_hash_mismatch", "lmmlab_bad_spec"))
    }
  }
  if (influence == "yes" && is.null(study)) .abort("`influence = \"yes\"` needs `study`.", "lmmlab_bad_arg")
  run_inf <- influence == "yes" || (influence == "auto" && !is.null(study) && fit$n_subjects <= max_subjects)
  has_g <- !is.null(fit$spec$ranef)
  res <- .diag_residuals(fit)
  gv <- fit$spec$roles$group
  if (!is.null(study) && !is.null(gv) && !is.na(gv)) {            # treatment / group column for profile plots
    dd <- study$data_obj$data
    res$group <- dd[[gv]][match(as.character(res$.row), rownames(dd))]
  }
  structure(list(
    fit = fit, residuals = res, missing = .diag_missing(fit, study), boundary = .diag_boundary(fit),
    cov_compare = .diag_cov_compare(fit), variogram = .diag_variogram(fit), acf = .diag_acf(fit),
    ranef = if (has_g) lmm_ranef(fit) else NULL,
    influence = if (run_inf) .diag_influence(fit, study, max_subjects) else NULL,
    influence_note = if (run_inf) NA_character_ else if (influence == "no") "not requested"
                     else if (is.null(study)) "needs `study`" else "number of subjects above max_subjects"),
    class = "lmm_diagnosis")
}

#' @export
print.lmm_diagnosis <- function(x, ...) {
  f <- x$fit
  cat(sprintf("<lmm_diagnosis> %s | spec %s | status %s\n", f$engine, substr(f$spec_hash, 1L, 8L), f$status))
  cat(sprintf("  %d obs, %d subjects; logLik %.4f (%s); %d covariance parameters\n", f$nobs, f$n_subjects, f$logLik, f$estimation, f$npar_cov))
  cat("\nConvergence\n")
  if (nrow(f$reasons)) cat(paste0("  ", f$reasons$level, ": ", gsub("\n", " ", substr(f$reasons$text, 1L, 100)), "\n"), sep = "") else cat("  no warnings; optimizer reports convergence\n")
  if (!is.null(f$attempts) && nrow(f$attempts) > 1L) cat(sprintf("  optimizer ladder: attempt %d of %d used\n", f$rung, nrow(f$attempts)))
  cat("\nVariance components\n")
  b <- x$boundary
  cat(sprintf("  %-46s %10.4f %s\n", b$component, b$estimate, ifelse(is.na(b$note), "", paste0(" <- ", b$note))), sep = "")
  m <- x$missing
  cat("\nObservations by visit / time point\n")
  cat(sprintf("  %-8s %6d obs  %4d subjects (%.0f%%)\n", m$by_point$point, m$by_point$n_obs, m$by_point$n_subjects, m$by_point$pct_of_subjects), sep = "")
  if (!is.na(m$rows_dropped)) cat(sprintf("  rows in the data %d, used %d, dropped %d (missing values in the model variables)\n", m$rows_in_data, m$rows_used, m$rows_dropped))
  cc <- x$cov_compare
  cat("\nModel against empirical covariance\n")
  if (is.null(cc)) {
    cat("  not available (continuous time without visit factor, or no per-subject matrix); see the variogram\n")
  } else {
    cat(sprintf("  largest difference %.3f (%.1f%% of the largest model covariance)\n", cc$max_abs_diff, 100 * cc$rel_diff))
  }
  a <- x$acf
  if (nrow(a)) cat(sprintf("\nAutocorrelation of decorrelated residuals: lag 1 = %.3f (bound +/- %.3f)%s\n", a$acf[1L], a$bound[1L],
                           if (nrow(a) > 1L) sprintf("; largest |acf| over lags = %.3f", max(abs(a$acf), na.rm = TRUE)) else ""))
  r <- x$residuals$cholesky
  cat(sprintf("Decorrelated residuals: mean %.3f, variance %.3f (1 for a well-fitting covariance model)\n", mean(r), stats::var(r)))
  cat("\nInfluence of subjects (leave one subject out)\n")
  if (is.null(x$influence)) cat("  not run: ", x$influence_note, "\n", sep = "") else {
    i <- x$influence; fl <- i[i$flag %in% TRUE, ]; fl <- fl[order(-fl$cook_beta), ]
    cat(sprintf("  %d refits; Cook's distance of the fixed effects: median %.4f, max %.4f (flag > 4/n = %.4f)\n",
                nrow(i), stats::median(i$cook_beta, na.rm = TRUE), max(i$cook_beta, na.rm = TRUE), 4 / nrow(i)))
    if (nrow(fl)) cat(sprintf("  flagged: %s%s\n", paste(utils::head(fl$subject, 8L), collapse = ", "), if (nrow(fl) > 8L) ", ..." else "")) else cat("  no subject flagged\n")
    if (any(is.na(i$cook_beta))) cat(sprintf("  %d refit(s) did not converge even after the optimizer ladder: values left empty (%s)\n", sum(is.na(i$cook_beta)),
                                             paste(utils::head(i$subject[is.na(i$cook_beta)], 6L), collapse = ", ")))
  }
  invisible(x)
}
