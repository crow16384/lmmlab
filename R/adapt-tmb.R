# glmmTMB adapter: Gaussian marginal (visit structure as a latent block, residual fixed ~0),
# Gaussian random effects, and GLMM -------------------------------------------------------

.tmb_blocks <- function(fit) {
  vc <- glmmTMB::VarCorr(fit)$cond
  lapply(vc, function(x) matrix(as.numeric(x), nrow(x), dimnames = dimnames(x)))
}

.tmb_visit_factor <- function(fit, spec) {
  v <- spec$time$vis_var
  fit$frame[[if (is.na(v)) ".lmm_visit" else v]]
}

.ext_tmb <- function(fit, data, spec) {
  rows <- rownames(fit$frame)
  X <- glmmTMB::getME(fit, "X"); beta <- glmmTMB::fixef(fit)$cond
  if (!identical(colnames(X), names(beta))) stop("fixed-effect names differ from the design matrix columns")
  # eta = X beta from fixef(): predict() uses a different parameter vector after a false-convergence
  # stop (stage-4 audit: 0.46 off on fev_data) and cannot be trusted for flagged fits.
  eta <- as.numeric(X %*% beta)
  offset <- stats::model.offset(fit$frame)
  if (!is.null(offset)) eta <- eta + offset
  y_model <- as.numeric(fit$frame[[1L]]); y_data <- as.numeric(data[rows, spec$roles$response])
  if (length(y_model) != length(rows) || any(is.na(y_data)) || max(abs(y_model - y_data)) > 1e-8) {
    stop("row alignment failed (model-frame response differs from the data in the same rows)")
  }
  gauss <- spec$family == "gaussian"
  marginal <- spec$design == "marginal"
  reasons <- .no_reasons()
  add <- function(level, text) reasons <<- rbind(reasons, data.frame(level = level, text = text, stringsAsFactors = FALSE))
  conv <- identical(as.integer(fit$fit$convergence), 0L)
  if (!conv) add("nonconverged", paste0("optimizer convergence code ", fit$fit$convergence, if (!is.null(fit$fit$message)) paste0(": ", fit$fit$message) else ""))
  if (!isTRUE(fit$sdr$pdHess)) add("nonconverged", "Hessian is not positive definite (pdHess = FALSE)")
  ll <- stats::logLik(fit)
  blocks <- .tmb_blocks(fit)
  grouped <- .tmb_grouped_dispersion(spec$resid, spec$time$variance_by)
  sig <- if (gauss && !marginal && !grouped) stats::sigma(fit) else NA_real_
  residual_sd <- NULL
  if (grouped) {
    if (!identical(rows, .used_rows(data, spec))) stop("row alignment failed (engine rows differ from complete cases)")
    Xd <- stats::model.matrix(fit, component = "disp")
    bd <- glmmTMB::fixef(fit)$disp
    if (!identical(colnames(Xd), names(bd)) || nrow(Xd) != length(rows)) {
      stop("dispersion design does not match the fitted coefficients or observations")
    }
    sd <- exp(drop(Xd %*% bd))
    groups <- as.character(data[rows, spec$time$variance_by])
    residual_sd <- vapply(split(sd, groups), function(x) x[1L], numeric(1))
    if (any(!is.finite(residual_sd) | residual_sd <= 0)) stop("invalid fitted residual standard deviation")
  }
  scale <- if (grouped) mean(residual_sd^2) else if (!is.na(sig)) sig^2 else 1
  for (b in blocks) {
    v <- diag(b) / scale
    if (any(!is.finite(v)) || any(v < .sing_tol)) add("singular", "a random-effect variance is at the boundary (relative variance < 1e-8)")
    else if (nrow(b) > 1L) {
      cor <- stats::cov2cor(b)
      me <- if (all(is.finite(cor))) .min_eig(cor) else NA_real_
      if (!is.finite(me)) add("singular", "random-effect correlation matrix is non-finite")
      else if (me < .sing_tol) add("singular", "random-effect correlation matrix is singular (min eigenvalue < 1e-8)")
    }
  }
  sm <- summary(fit)$coefficients$cond
  frame <- .build_frame(data, rows, spec, .linkinv(fit, eta, spec$family))
  # Use levels from the fitted factor, including synthetic visits for numeric time.
  # The engine may have dropped a whole visit while removing incomplete rows.
  time_levels <- NULL
  if (marginal && !grouped && lmm_cov(spec$resid)$requires != "time_coordinate") {
    pv <- .tmb_visit_factor(fit, spec)
    time_levels <- levels(pv)
    frame$visit <- as.character(pv)
    if (length(time_levels) != nrow(blocks[[1L]])) stop("visit levels do not match fitted covariance")
  }
  G <- if (!marginal && length(blocks)) blocks[[1L]] else NULL
  varcomp <- list(G = G, sigma = sig, visit_cov = if (marginal && length(blocks)) blocks[[1L]] else NULL)
  if (grouped) varcomp$residual_sd <- residual_sd
  list(logLik = as.numeric(ll), npar_fixed = ncol(X), npar_cov = as.integer(attr(ll, "df")) - ncol(X),
       nobs = length(rows), n_subjects = length(unique(frame$subject)), rank = qr(X)$rank,
       converged = conv, reasons = reasons,
       coef = .coef_table(rownames(sm), sm[, "Estimate"], sm[, "Std. Error"], NA, sm[, "z value"], sm[, "Pr(>|z|)"]),
       df_method = "Wald z (no df)",
       optimizer = if (identical(glmmTMB::glmmTMBControl()$optimizer, stats::nlminb)) "nlminb (glmmTMB default)" else "glmmTMB default",
       varcomp = varcomp,
       frame = frame, time_levels = time_levels)
}

.cov_tmb <- function(rec, subject) {
  spec <- rec$spec
  fr <- rec$frame[rec$frame$subject == subject, , drop = FALSE]
  if (!is.null(rec$varcomp$residual_sd)) {
    R <- diag(unname(rec$varcomp$residual_sd[fr$variance_group])^2, nrow(fr))
    G <- rec$varcomp$G
    Z <- if (!is.null(G)) .Z_for(spec, fr)
    V <- if (is.null(G)) R else Z %*% G %*% t(Z) + R
    lab <- if (!all(is.na(fr$visit))) fr$visit else format(fr$time)
    dimnames(R) <- dimnames(V) <- list(lab, lab)
    return(list(subject = subject, rows = fr$.row, V = V, R = R, G = G, Z = Z))
  }
  if (spec$design == "marginal") {
    if (lmm_cov(spec$resid)$requires == "time_coordinate") {
      .abort("Per-subject covariance is not available for glmmTMB spatial structures; fit the spec with engine = \"nlme\".", "lmmlab_not_available")
    }
    vc <- rec$varcomp$visit_cov
    idx <- match(fr$visit, .fitted_visit_levels(rec))
    V <- vc[idx, idx, drop = FALSE]
    dimnames(V) <- list(fr$visit, fr$visit)
    return(list(subject = subject, rows = fr$.row, V = V, R = V, G = NULL, Z = NULL))
  }
  Z <- .Z_for(spec, fr); G <- rec$varcomp$G
  dimnames(G) <- list(colnames(Z), colnames(Z))
  .assemble_cov(rec, fr, subject, Z, G)
}

.rescond_tmb <- function(rec) as.numeric(stats::residuals(rec$native, type = "response"))
.respear_tmb <- function(rec) as.numeric(stats::residuals(rec$native, type = "pearson"))
