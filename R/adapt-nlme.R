# nlme adapter: gls (marginal) and lme (random effects, optionally with residual structure) ----

.plain_matrix <- function(x) {
  if (is.list(x)) x <- x[[1L]]
  matrix(as.numeric(x), nrow = nrow(x))
}

.ext_nlme <- function(fit, data, spec) {
  is_lme <- inherits(fit, "lme")
  used <- .used_rows(data, spec)
  rows <- if (is_lme) used else names(stats::residuals(fit))
  if (!identical(as.character(rows), as.character(used))) stop("row alignment failed (engine rows differ from complete cases)")
  fv <- if (is_lme) stats::fitted(fit, level = 0) else stats::fitted(fit)
  fixed <- if (is_lme) stats::formula(fit) else stats::formula(fit)
  X <- stats::model.matrix(fixed, data[rows, , drop = FALSE])
  beta <- if (is_lme) nlme::fixef(fit) else stats::coef(fit)
  if (length(fv) != nrow(X) || max(abs(as.numeric(fv) - as.numeric(X %*% beta))) > 1e-6 * max(1, max(abs(fv)))) {
    stop("row alignment failed (marginal fitted values differ from X beta)")
  }
  ll <- stats::logLik(fit)
  p <- length(beta)
  reasons <- .no_reasons()
  add <- function(level, text) reasons <<- rbind(reasons, data.frame(level = level, text = text, stringsAsFactors = FALSE))
  if (is.character(fit$apVar)) add("nonconverged", paste0("approximate covariance matrix of the variance parameters is not usable: ", fit$apVar[1L]))
  frame <- .build_frame(data, rows, spec, fv)
  rec0 <- list(frame = frame, spec = spec, native = fit, engine = "nlme", time_levels = spec$time$levels, varcomp = list())
  class(rec0) <- "lmm_fit"
  # singularity: random effects relative to the residual variance, and the largest subject's correlation
  G <- NULL
  if (is_lme) {
    G <- .plain_matrix(nlme::getVarCov(fit, type = "random.effects"))
    if (is.null(rownames(G))) {                       # name the terms like the other engines do
      nm <- if (identical(spec$ranef, "RI")) "(Intercept)" else c("(Intercept)", spec$time$cont_var)
      dimnames(G) <- list(nm, nm)
    }
    rel <- G / fit$sigma^2
    me <- .min_eig(rel)
    if (!is.finite(me) || me < .sing_tol) add("singular", sprintf("random-effect covariance relative to the residual variance is singular (min eigenvalue %.2e)", me))
  }
  big <- names(which.max(table(frame$subject)))
  Vb <- tryCatch(.cov_nlme(rec0, big)$R, error = function(e) NULL)
  if (!is.null(Vb) && nrow(Vb) > 1L) {
    me <- .min_eig(stats::cov2cor(Vb))
    if (!is.finite(me) || me < .sing_tol) add("singular", sprintf("fitted residual correlation matrix is singular (min eigenvalue %.2e)", me))
  }
  tt <- summary(fit)$tTable
  coef <- if (is_lme) .coef_table(rownames(tt), tt[, "Value"], tt[, "Std.Error"], tt[, "DF"], tt[, "t-value"], tt[, "p-value"])
          else .coef_table(rownames(tt), tt[, "Value"], tt[, "Std.Error"], fit$dims$N - p, tt[, "t-value"], tt[, "p-value"])
  full_visits <- length(spec$time$levels)
  list(logLik = as.numeric(ll), npar_fixed = p, npar_cov = as.integer(attr(ll, "df")) - p,
       nobs = fit$dims$N, n_subjects = length(unique(frame$subject)), rank = qr(X)$rank,
       converged = TRUE, reasons = reasons, coef = coef,
       df_method = if (is_lme) "containment (nlme default)" else "residual (N - p)",
       optimizer = paste0(if (is_lme) nlme::lmeControl()$opt else nlme::glsControl()$opt, " (nlme default)"),
       varcomp = list(G = G, sigma = fit$sigma,
                      visit_cov = if (!is_lme && !is.null(Vb) && full_visits > 0 && nrow(Vb) == full_visits) Vb else NULL),
       frame = frame)
}

.cov_nlme <- function(rec, subject) {
  fit <- rec$native; spec <- rec$spec
  fr <- rec$frame[rec$frame$subject == subject, , drop = FALSE]
  if (!nrow(fr)) .abort(paste0("Unknown subject: ", subject), "lmmlab_bad_arg")
  lab <- if (!all(is.na(fr$visit))) fr$visit else format(fr$time)
  if (inherits(fit, "lme")) {
    V <- .plain_matrix(nlme::getVarCov(fit, individuals = subject, type = "marginal"))
    R <- .plain_matrix(nlme::getVarCov(fit, individuals = subject, type = "conditional"))
    G <- .plain_matrix(nlme::getVarCov(fit, type = "random.effects"))
    Z <- if (identical(spec$ranef, "RI")) matrix(1, nrow(fr), 1L, dimnames = list(NULL, "(Intercept)"))
         else cbind(`(Intercept)` = 1, time = fr$time)
    dimnames(G) <- list(colnames(Z), colnames(Z))
    dimnames(V) <- dimnames(R) <- list(lab, lab)
    return(list(subject = subject, rows = fr$.row, V = V, R = R, G = G, Z = Z))
  }
  has_cor <- !is.null(fit$modelStruct$corStruct)
  V <- if (has_cor) {
    .plain_matrix(nlme::getVarCov(fit, individual = subject))
  } else {
    vs <- fit$modelStruct$varStruct
    w <- if (is.null(vs)) rep(1, nrow(rec$frame)) else as.numeric(nlme::varWeights(vs))
    diag(fit$sigma^2 / w[rec$frame$subject == subject]^2, nrow = nrow(fr))
  }
  dimnames(V) <- list(lab, lab)
  list(subject = subject, rows = fr$.row, V = V, R = V, G = NULL, Z = NULL)
}

.rescond_nlme <- function(rec) {
  if (inherits(rec$native, "lme")) as.numeric(stats::residuals(rec$native, level = 1)) else NULL
}
