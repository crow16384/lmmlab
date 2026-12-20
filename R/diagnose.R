# Diagnostics: influence of subjects and the lmm_diagnose() object ----------------------------

# Covariance parameters as one numeric vector, comparable between a fit and its refits.
.cov_summary <- function(fit) {
  vc <- fit$varcomp
  if (!is.null(vc$residual_sd)) {
    G <- vc$G
    return(c(if (!is.null(G)) G[lower.tri(G, diag = TRUE)], vc$residual_sd^2))
  }
  if (!is.null(vc$G)) {
    G <- vc$G
    sg <- if (is.null(vc$sigma) || !is.finite(vc$sigma)) NULL else c(sigma2 = vc$sigma^2)
    return(c(G[lower.tri(G, diag = TRUE)], sg))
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
    base <- .run_fit(fit$spec, d, fit$engine, FALSE, cohort_rows = fit$cohort_rows)
    f <- .ladder_core(fit$spec, d, fit$engine, FALSE, base)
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

#' Diagnostics of a fitted model
#'
#' Collects the numeric diagnostics that the printed report and the plots are built from.
#' For mixed Gaussian models fitted with nlme or with glmmTMB and grouped independent residuals,
#' `gr` reports local covariance sensitivity and per-subject checks of positive
#' definiteness of R and V and the identity
#' `V = Z G Z' + R`. The joint rank and shared directions summarize local
#' separation of covariance parameters, without testing global identifiability.
#' A small angle between the G and R derivative subspaces indicates that their
#' parameters can have similar effects on the covariance of the observed data.
#'
#' The object is deterministic: refits for the influence analysis run in sorted subject order with the
#' same engine and settings, simulations use a seed derived from the specification hash, and
#' nothing else is random.
#'
#' **Gaussian models** (`kind = "lmm"`): `residuals` (marginal, conditional, Pearson and
#' decorrelated (Cholesky) residuals next to the observation key); `missing` (observations by visit
#' or time point); `boundary` (variance components and boundary flags); `cov_compare` (model-implied
#' against empirical covariance of the marginal residuals by visit, when the time is a visit
#' factor), with `n_pairs` (subjects behind every pair of visits) and `pd` (smallest eigenvalue of the
#' model and the empirical correlation matrix, and the pairs observed in fewer than 30% of the
#' largest count; the empirical matrix is estimated pair by pair, so with incomplete data it need not be
#' positive definite); `variogram` (semivariogram of the marginal residuals, empirical against the model, over
#' the same pairs); `acf` (autocorrelation of the decorrelated residuals by lag); `ranef`
#' (predicted random effects); `influence`.
#'
#' **Non-Gaussian models** (`kind = "glmm"`, lme4 and glmmTMB fits): the response is simulated
#' `nsim` times from the fitted model with the engine's own `simulate()`; with `re = "new"` (the
#' default) new random effects are drawn, so the check covers the model as a whole, with
#' `re = "fitted"` the estimated ones are kept. `residuals` carries the randomised quantile
#' residuals (uniform on (0, 1) under a correct model; `quantile`, and `quantile_z` on the normal
#' scale), the simulated population-level mean (`pred_pop`) and the engine's conditional and Pearson
#' residuals. `tests` has five rows: `uniformity` (Kolmogorov-Smirnov distance of the quantile
#' residuals from the uniform distribution), `outliers` (observations beyond every simulated value).
#' Both upper-tail p-values use whole simulated data sets from the fitted model and leave-one-data-set-out
#' ranks, preserving within-subject dependence. `dispersion` compares the observed statistic
#' against simulated sums of squared standardised deviations (two-sided simulation p-value). `zeros`
#' compares the observed and simulated number of zeros (count families only). `conditional_dispersion` uses
#' the Pearson chi-square over the residual degrees of freedom, `n` minus fixed minus covariance
#' parameters, with the random effects at their predictions (count families only). The simulation check
#' `dispersion` draws new random effects, which already spread the simulated data, and detects
#' overdispersion weakly; `conditional_dispersion` is sharper. It is one-sided (overdispersion) and
#' conservative: the predicted random effects absorb part of the variation, so for a correct model the
#' ratio lies below 1 (0.84 on average in simulated Poisson counts of 40 subjects with six visits and
#' a random intercept), and the
#' lower tail says nothing about underdispersion. `calibration` compares
#' the observed mean with the simulated mean in ten equal-count bins; `binned` holds binned
#' residuals with 2-standard-error bounds (binomial); `qbins` holds quartiles of the quantile
#' residuals by predicted-mean bin. `missing`, `boundary`, `ranef` and `influence` are shared with
#' the Gaussian case.
#'
#' Influence is the leave-one-subject-out analysis: each refit goes through the optimizer ladder; a
#' refit that still does not converge leaves its values empty. Cook's distance of the fixed effects
#' above `4 / n_subjects` is flagged; that is a common convention, not a test.
#'
#' @param fit An `lmm_fit` (status other than `error`).
#' @param study The `lmm_study` of the fit; needed for the influence analysis and to count dropped rows.
#' @param influence `"auto"` (run when `study` is given and the number of subjects is within
#'   `max_subjects`), `"yes"` or `"no"`.
#' @param max_subjects Largest number of subject refits allowed (default 300 for Gaussian models and 60
#'   for non-Gaussian ones, whose refits are slow; `influence = "yes"` still refuses above it).
#' @param nsim Number of simulated data sets (non-Gaussian models).
#' @param re `"new"` or `"fitted"` random effects in the simulations (non-Gaussian models). `"fitted"`
#'   needs a lme4 fit: glmmTMB's `simulate()` cannot condition on the estimated random effects.
#' @return An `lmm_diagnosis`.
#' @examples
#' \donttest{
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
#' fit <- lmm_fit(lmm_spec(study, resid = "SP_EXP"), study, "nlme")
#' dg <- lmm_diagnose(fit, study)
#' dg
#' names(lmm_plots(dg))
#' lmm_plot(dg, "variogram")
#' }
#' @export
lmm_diagnose <- function(fit, study = NULL, influence = c("auto", "yes", "no"), max_subjects = NULL,
                         nsim = 250L, re = c("new", "fitted")) {
  .check_fit(fit)
  influence <- match.arg(influence); re <- match.arg(re)
  gauss <- identical(fit$family, "gaussian")
  if (is.null(max_subjects)) max_subjects <- if (gauss) 300L else 60L       # GLMM refits are slow
  if (!gauss) {
    if (!fit$engine %in% c("lme4", "glmmTMB")) .abort("Simulation-based diagnostics need a lme4 or glmmTMB fit.", "lmmlab_not_available")
    if (!is.numeric(nsim) || length(nsim) != 1L || nsim < 50L) .abort("`nsim` must be a number of at least 50.", "lmmlab_bad_arg")
    nsim <- as.integer(nsim)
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
  g <- if (gauss) NULL else .glmm_diag(fit, nsim, re)
  covariance_note <- if (gauss && fit$engine %in% c("mmrm", "glmmTMB") &&
                          !is.null(fit$spec$resid) && lmm_cov(fit$spec$resid)$requires == "time_coordinate") {
    "Per-subject covariance is unavailable for this spatial fit. Use nlme for covariance diagnostics."
  } else NULL
  with_cov <- is.null(covariance_note)
  res <- if (gauss) .diag_residuals(fit, covariance_available = with_cov) else g$residuals
  gv <- fit$spec$roles$group
  if (!is.null(study) && !is.null(gv) && !is.na(gv)) {            # treatment / group column for profile plots
    dd <- study$data_obj$data
    res$group <- dd[[gv]][match(as.character(res$.row), rownames(dd))]
  }
  common <- list(
    fit = fit, residuals = res, missing = .diag_missing(fit, study), boundary = .diag_boundary(fit),
    ranef = if (has_g) lmm_ranef(fit) else NULL,
    influence = if (run_inf) .diag_influence(fit, study, max_subjects) else NULL,
    influence_note = if (run_inf) NA_character_ else if (influence == "no") "not requested"
                     else if (is.null(study)) "needs `study`" else "number of subjects above max_subjects")
  parts <- if (gauss) list(kind = "lmm", covariance_note = covariance_note,
                           cov_compare = if (with_cov) .diag_cov_compare(fit),
                           variogram = if (with_cov) .diag_variogram(fit), acf = if (with_cov) .diag_acf(fit))
           else list(kind = "glmm", tests = g$tests, calibration = g$calibration, binned = g$binned, qbins = g$qbins, sim = g$sim)
  gr <- if (gauss && with_cov) .diag_gr(fit)
  if (!is.null(gr)) parts$gr <- gr
  structure(c(parts[1L], common, parts[-1L]), class = "lmm_diagnosis")
}

#' @export
print.lmm_diagnosis <- function(x, ...) {
  f <- x$fit
  cat(sprintf("<lmm_diagnosis> %s | spec %s | status %s\n", f$engine, substr(f$spec_hash, 1L, 8L), f$status))
  cat(sprintf("  %d obs, %d subjects; %s family, %s link; logLik %s (%s); %d covariance parameters\n", f$nobs, f$n_subjects, f$family, f$spec$link,
              if (is.finite(f$logLik)) sprintf("%.4f", f$logLik) else "not available", f$estimation, f$npar_cov))
  cat("\nConvergence\n")
  if (nrow(f$reasons)) cat(paste0("  ", f$reasons$level, ": ", gsub("\n", " ", substr(f$reasons$text, 1L, 100)), "\n"), sep = "") else cat("  no warnings; optimizer reports convergence\n")
  if (!is.null(f$attempts) && nrow(f$attempts) > 1L) cat(sprintf("  optimizer ladder: attempt %d of %d used\n", f$rung, nrow(f$attempts)))
  cat("\nVariance components\n")
  b <- x$boundary
  cat(sprintf("  %-46s %10.4f %s\n", b$component, b$estimate, ifelse(is.na(b$note), "", paste0(" <- ", b$note))), sep = "")
  m <- x$missing
  if (!is.null(x$gr)) {
    g <- x$gr$sensitivity
    cat("\nG/R covariance sensitivity (local to this fit)\n")
    if (g$status == "unavailable") cat("  unavailable: ", g$detail, "\n", sep = "")
    else {
      cat(sprintf("  %s; joint rank %d of %d, shared directions %d, relative smallest singular value %.3g\n",
                  g$status, g$joint_rank, g$parameters_g + g$parameters_r,
                  g$shared_directions, g$relative_smallest_sv))
      if (isTRUE(is.finite(g$min_gr_angle_deg))) {
        cat(sprintf("  smallest G/R subspace angle: %.3g degrees\n", g$min_gr_angle_deg))
      }
      if (!is.na(g$detail)) cat("  diagnostic: ", g$detail, "\n", sep = "")
    }
    cat(sprintf("  covariance checks passed for %d of %d subjects\n",
                sum(x$gr$subjects$valid), nrow(x$gr$subjects)))
  }
  cat("\nObservations by visit / time point\n")
  cat(sprintf("  %-8s %6d obs  %4d subjects (%.0f%%)\n", m$by_point$point, m$by_point$n_obs, m$by_point$n_subjects, m$by_point$pct_of_subjects), sep = "")
  if (!is.na(m$rows_dropped)) cat(sprintf("  rows in the data %d, used %d, dropped %d (missing values in the model variables)\n", m$rows_in_data, m$rows_used, m$rows_dropped))
  if (identical(x$kind, "glmm")) .print_glmm_middle(x) else {
    cc <- x$cov_compare
    cat("\nModel against empirical covariance\n")
    if (is.null(cc)) {
      cat("  not available (continuous time without visit factor, or no per-subject matrix); see the variogram\n")
    } else {
      cat(sprintf("  largest difference %.3f (%.1f%% of the largest model covariance)\n", cc$max_abs_diff, 100 * cc$rel_diff))
      pd <- cc$pd
      cat(sprintf("  subjects behind a pair of visits: %d to %d%s\n", pd$n_min, pd$n_max,
                  if (pd$any_low) sprintf("; %d pair(s) below %.0f%% of the largest count", sum(pd$low) / 2, 100 * pd$frac) else ""))
      cat(sprintf("  positive definiteness (smallest eigenvalue of the correlation matrix): model %s, empirical %s\n",
                  .fmt_eig(pd$model), .fmt_eig(pd$empirical)))
    }
    a <- x$acf
    if (!is.null(a) && nrow(a)) cat(sprintf("\nAutocorrelation of decorrelated residuals: lag 1 = %.3f (bound +/- %.3f)%s\n", a$acf[1L], a$bound[1L],
                             if (nrow(a) > 1L && any(is.finite(a$acf))) sprintf("; largest |acf| over lags = %.3f", max(abs(a$acf), na.rm = TRUE)) else ""))
    r <- x$residuals$cholesky
    if (!is.null(x$covariance_note)) cat(x$covariance_note, "\n")
    else cat(sprintf("Decorrelated residuals: mean %.3f, variance %.3f (1 for a well-fitting covariance model)\n", mean(r), stats::var(r)))
  }
  cat("\nInfluence of subjects (leave one subject out)\n")
  if (is.null(x$influence)) cat("  not run: ", x$influence_note, "\n", sep = "") else {
    i <- x$influence; fl <- i[i$flag %in% TRUE, ]; fl <- fl[order(-fl$cook_beta), ]
    cook <- i$cook_beta[is.finite(i$cook_beta)]
    cat(sprintf("  %d refits; Cook's distance of the fixed effects: %s\n", nrow(i),
                if (length(cook)) sprintf("median %.4f, max %.4f (flag > 4/n = %.4f)",
                                          stats::median(cook), max(cook), 4 / nrow(i)) else "not available"))
    if (nrow(fl)) cat(sprintf("  flagged: %s%s\n", paste(utils::head(fl$subject, 8L), collapse = ", "), if (nrow(fl) > 8L) ", ..." else "")) else cat("  no subject flagged\n")
    if (any(is.na(i$cook_beta))) cat(sprintf("  %d refit(s) did not converge even after the optimizer ladder: values left empty (%s)\n", sum(is.na(i$cook_beta)),
                                             paste(utils::head(i$subject[is.na(i$cook_beta)], 6L), collapse = ", ")))
  }
  invisible(x)
}

.fmt_eig <- function(z) {
  if (is.na(z$pd)) return("not available (a pair of visits is never observed together)")
  sprintf("%.4f%s", z$min_eig, if (isTRUE(z$pd)) "" else "  <- NOT positive definite")
}

.fmt_p <- function(p) ifelse(is.na(p), "     -", ifelse(p < 1e-4, "<1e-04", sprintf("%.4f", p)))

.print_glmm_middle <- function(x) {
  sm <- x$sim; t <- x$tests
  cat(sprintf("\nSimulation-based residual checks (%d simulated data sets, %s random effects, seed %d from the specification hash)\n",
              sm$nsim, if (identical(sm$re, "new")) "new" else "estimated", sm$seed))
  cat(sprintf("  %-22s %10s  %-8s %s\n", "test", "statistic", "p-value", "reading"))
  rd <- c(uniformity = "quantile residuals are uniform under a correct model",
          outliers = t$note[t$test == "outliers"],
          dispersion = "above 1: more spread than the model produces; below 1: less",
          zeros = t$note[t$test == "zeros"],
          conditional_dispersion = if (is.na(t$statistic[t$test == "conditional_dispersion"])) "only for count families"
                                   else "Pearson chi-square / residual df at the predicted random effects; above 1 = overdispersed (one-sided)")
  cat(sprintf("  %-22s %10s  %-8s %s\n", t$test, ifelse(is.na(t$statistic), "-", sprintf("%.3f", t$statistic)), .fmt_p(t$p.value), rd[t$test]), sep = "")
  flag <- t$test[!is.na(t$p.value) & t$p.value < 0.01]
  cat(if (length(flag)) sprintf("  p < 0.01: %s\n", paste(flag, collapse = ", ")) else "  no check below 0.01\n")
  cal <- x$calibration
  cat(sprintf("Calibration (10 bins of the simulated mean): largest |observed - predicted| = %.3f; %d of %d bins outside the 95%% interval\n",
              max(abs(cal$observed - cal$predicted)), sum(cal$predicted < cal$lower | cal$predicted > cal$upper), nrow(cal)))
  if (!is.null(x$binned)) cat(sprintf("Binned residuals: %d of %d bins outside the 2-standard-error bounds\n", sum(x$binned$outside), nrow(x$binned)))
  q <- x$residuals$quantile
  cat(sprintf("Quantile residuals: mean %.3f, variance %.3f (0.5 and 0.083 for a correct model)\n", mean(q), stats::var(q)))
}
