# mmrm adapter: Gaussian marginal models ----------------------------------------------

.no_reasons <- function() data.frame(level = character(), text = character(), stringsAsFactors = FALSE)

.coef_table <- function(term, est, se, df, stat, p) {
  data.frame(term = term, estimate = as.numeric(est), se = as.numeric(se), df = as.numeric(df),
             statistic = as.numeric(stat), p.value = as.numeric(p), stringsAsFactors = FALSE, row.names = NULL)
}

.min_eig <- function(m) min(eigen((m + t(m)) / 2, symmetric = TRUE, only.values = TRUE)$values)

.ext_mmrm <- function(fit, data, spec) {
  tb <- fit$tmb_data
  rows <- rownames(tb$full_frame)
  fv <- stats::fitted(fit)
  if (!identical(names(fv), rows)) stop("row alignment failed (mmrm fitted names differ from model frame rows)")
  rank <- ncol(tb$x_matrix) - sum(tb$x_cols_aliased)
  reasons <- .no_reasons()
  add <- function(level, text) reasons <<- rbind(reasons, data.frame(level = level, text = text, stringsAsFactors = FALSE))
  conv <- identical(as.integer(fit$opt_details$convergence), 0L)
  if (!conv) add("nonconverged", paste0("optimizer convergence code ", fit$opt_details$convergence, ": ", fit$opt_details$message))
  tv <- fit$theta_vcov
  if (any(!is.finite(tv)) || .min_eig(tv) <= 0) add("nonconverged", "Hessian of the covariance parameters is not positive definite")
  spatial <- isTRUE(fit$formula_parts$is_spatial)
  visit_cov <- if (spatial) NULL else as.matrix(fit$cov)
  if (!is.null(visit_cov)) {
    me <- .min_eig(stats::cov2cor(visit_cov))
    if (!is.finite(me) || me < .sing_tol) add("singular", sprintf("fitted visit covariance is singular (min correlation eigenvalue %.2e)", me))
  }
  sm <- summary(fit)$coefficients
  frame <- .build_frame(data, rows, spec, fv)
  list(logLik = as.numeric(stats::logLik(fit)), npar_fixed = rank, npar_cov = length(fit$theta_est),
       nobs = length(rows), n_subjects = length(unique(frame$subject)), rank = rank,
       converged = conv, reasons = reasons,
       coef = .coef_table(rownames(sm), sm[, "Estimate"], sm[, "Std. Error"], sm[, "df"], sm[, "t value"], sm[, "Pr(>|t|)"]),
       df_method = spec$df_method, optimizer = fit$optimizer,
       varcomp = list(visit_cov = visit_cov), frame = frame,
       time_levels = rownames(visit_cov))
}

.cov_mmrm <- function(rec, subject) {
  vc <- rec$varcomp$visit_cov
  if (is.null(vc)) {
    .abort("Per-subject covariance is not available for mmrm spatial structures; fit the spec with engine = \"nlme\".",
           "lmmlab_not_available")
  }
  fr <- rec$frame[rec$frame$subject == subject, , drop = FALSE]
  idx <- match(fr$visit, .fitted_visit_levels(rec))
  V <- vc[idx, idx, drop = FALSE]
  dimnames(V) <- list(fr$visit, fr$visit)
  list(subject = subject, rows = fr$.row, V = V, R = V, G = NULL, Z = NULL)
}
