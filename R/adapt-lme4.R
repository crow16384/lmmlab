# lme4 adapter: lmer (Gaussian random effects) and glmer / glmer.nb (GLMM) -----------------

# G as a block matrix over all random-effect components (our specs have one grouping factor;
# `(x || g)` produces two components that are combined block-diagonally).
.lme4_G <- function(fit) {
  vc <- lme4::VarCorr(fit)
  blocks <- lapply(vc, function(x) matrix(as.numeric(x), nrow(x), dimnames = dimnames(x)))
  q <- vapply(blocks, nrow, integer(1)); G <- matrix(0, sum(q), sum(q))
  nm <- character(); at <- 0L
  for (b in blocks) { i <- at + seq_len(nrow(b)); G[i, i] <- b; nm <- c(nm, rownames(b)); at <- at + nrow(b) }
  dimnames(G) <- list(nm, nm)
  G
}

.Z_for <- function(spec, fr) {
  if (identical(spec$ranef, "RI")) {
    return(matrix(1, nrow(fr), 1L, dimnames = list(NULL, "(Intercept)")))
  }
  z <- cbind(`(Intercept)` = 1, time = if (is.null(fr$random_time)) fr$time else fr$random_time)
  if (!is.null(spec$time$random_var)) colnames(z)[2L] <- spec$time$random_var
  z
}

.family_has_disp <- function(family) {
  f <- .families_tbl(); as.logical(f$disp[f$family == family])
}

.linkinv <- function(fit, eta, family) if (family == "gaussian") eta else stats::family(fit)$linkinv(eta)

.ext_lme4 <- function(fit, data, spec) {
  rows <- rownames(fit@frame)
  X <- lme4::getME(fit, "X"); beta <- lme4::fixef(fit)
  eta <- stats::predict(fit, re.form = NA, type = "link")
  if (!identical(names(eta), rows)) stop("row alignment failed (lme4 prediction names differ from model frame rows)")
  expected <- as.numeric(X %*% beta)
  offset <- stats::model.offset(fit@frame)
  if (!is.null(offset)) expected <- expected + offset
  if (max(abs(as.numeric(eta) - expected)) > 1e-6 * max(1, max(abs(eta)))) stop("row alignment failed (predict differs from X beta plus offset)")
  reasons <- .no_reasons()
  add <- function(level, text) reasons <<- rbind(reasons, data.frame(level = level, text = text, stringsAsFactors = FALSE))
  for (m in fit@optinfo$conv$lme4$messages) add(.classify_text(m), m)   # boundary notes live in this list too
  oc <- fit@optinfo$conv$opt
  if (!is.null(oc) && !identical(as.integer(oc), 0L)) add("nonconverged", paste0("optimizer code ", oc))
  if (lme4::isSingular(fit, tol = 1e-4)) add("singular", "boundary (singular) fit: random-effect covariance at the boundary (lme4 isSingular, tol 1e-4)")
  ll <- stats::logLik(fit)
  glmm <- inherits(fit, "glmerMod")
  sm <- summary(fit)$coefficients
  frame <- .build_frame(data, rows, spec, .linkinv(fit, eta, spec$family))
  coef <- .coef_table(rownames(sm), sm[, 1L], sm[, 2L], NA, sm[, 3L], if (ncol(sm) >= 4L) sm[, 4L] else NA)
  df_method <- if (!glmm) "none: lme4 reports no df or p-values for LMM"
               else if (colnames(sm)[3L] == "z value") "Wald z (no df)"
               else "Wald t with estimated dispersion (no df)"
  list(logLik = as.numeric(ll), npar_fixed = ncol(X), npar_cov = as.integer(attr(ll, "df")) - ncol(X),
       nobs = length(rows), n_subjects = length(unique(frame$subject)), rank = qr(X)$rank,
       converged = TRUE, reasons = reasons, coef = coef, df_method = df_method,
       optimizer = as.character(fit@optinfo$optimizer),
       varcomp = list(G = .lme4_G(fit), sigma = if (.family_has_disp(spec$family)) stats::sigma(fit) else NA_real_),
       frame = frame)
}

.cov_lme4 <- function(rec, subject) {
  fr <- rec$frame[rec$frame$subject == subject, , drop = FALSE]
  Z <- .Z_for(rec$spec, fr); G <- rec$varcomp$G
  dimnames(G) <- list(colnames(Z), colnames(Z))
  .assemble_cov(rec, fr, subject, Z, G)
}

# V = Z G Z' + sigma^2 I for Gaussian models; GLMM: no residual covariance on the response scale.
.assemble_cov <- function(rec, fr, subject, Z, G) {
  if (rec$family != "gaussian") return(list(subject = subject, rows = fr$.row, V = NULL, R = NULL, G = G, Z = Z))
  n <- nrow(fr)
  lab <- if (!all(is.na(fr$visit))) fr$visit else format(fr$time)
  R <- diag(rec$varcomp$sigma^2, n); V <- Z %*% G %*% t(Z) + R
  dimnames(R) <- dimnames(V) <- list(lab, lab)
  list(subject = subject, rows = fr$.row, V = V, R = R, G = G, Z = Z)
}

.rescond_lme4 <- function(rec) as.numeric(stats::residuals(rec$native, type = "response"))
.respear_lme4 <- function(rec) as.numeric(stats::residuals(rec$native, type = "pearson"))
