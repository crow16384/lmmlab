# Uniform extraction from an lmm_fit: covariance matrices and residuals ------------------

#' Per-subject covariance matrices of a fit
#'
#' Returns, for each subject, the marginal covariance `V = Z G Z' + R` and its parts, extracted
#' from the engine in the row order of `fit$frame`. Marginal (R-side only) models have `G = NULL`
#' and `V = R`.
#'
#' @param fit An `lmm_fit` (status other than `error`).
#' @param subjects Subject labels (character); default all subjects in sorted order.
#' @return A named list; each element has `subject`, `rows`, `V`, `R`, `G`, `Z`.
#' @export
lmm_cov_matrices <- function(fit, subjects = NULL) {
  if (!inherits(fit, "lmm_fit")) .abort("`fit` must be an lmm_fit.", "lmmlab_bad_arg")
  if (fit$status == "error") .abort("The fit failed; there are no covariance matrices.", "lmmlab_fit_failed")
  .load_fit_engine(fit)
  all_s <- .sorted_unique(fit$frame$subject)
  if (is.null(subjects)) subjects <- all_s
  subjects <- as.character(subjects)
  bad <- setdiff(subjects, all_s)
  if (length(bad)) .abort(paste0("Unknown subject(s): ", paste(utils::head(bad, 5L), collapse = ", ")), "lmmlab_bad_arg")
  ad <- .adapter(fit$engine)
  stats::setNames(lapply(subjects, function(s) ad$cov(fit, s)), subjects)
}

#' Residuals of a fit
#'
#' Types (Gaussian): `marginal` (y - X beta); `conditional` (y - X beta - Z b for random-effect models;
#' equal to marginal for marginal models); `pearson` (marginal residual / sqrt(diag V_i)); `cholesky`
#' (L^-1 r_i with V_i = L L', the decorrelated residuals used for diagnostics).
#' Non-Gaussian: `marginal` is the population-level response residual y - g^-1(X beta) (random
#' effects at zero), `conditional` the engine's response residual, `pearson` the engine's conditional
#' Pearson residual; `cholesky` is not defined.
#'
#' @param fit An `lmm_fit`.
#' @param type See above.
#' @return Data frame: row key, subject, visit, time, observed, fitted (marginal), residual.
#' @export
lmm_residuals <- function(fit, type = c("marginal", "conditional", "pearson", "cholesky")) {
  type <- match.arg(type)
  if (!inherits(fit, "lmm_fit")) .abort("`fit` must be an lmm_fit.", "lmmlab_bad_arg")
  if (fit$status == "error") .abort("The fit failed; there are no residuals.", "lmmlab_fit_failed")
  .load_fit_engine(fit)
  fr <- fit$frame
  out <- fr
  r <- fr$observed - fr$fitted
  nongauss <- fit$family != "gaussian"
  if (type == "cholesky" && nongauss) {
    .abort("Decorrelated (Cholesky) residuals are defined for Gaussian models; non-Gaussian diagnostics use simulated quantile residuals via lmm_diagnose().",
           "lmmlab_not_available")
  }
  if (type == "conditional") {
    rc <- .adapter(fit$engine)$resid_cond
    if (!is.null(rc)) { v <- rc(fit); if (!is.null(v)) r <- v }
  } else if (type == "pearson" && nongauss) {
    r <- .adapter(fit$engine)$resid_pearson(fit)
  } else if (type %in% c("pearson", "cholesky")) {
    mats <- lmm_cov_matrices(fit)
    r0 <- r; r <- rep(NA_real_, length(r0))
    for (m in mats) {
      i <- match(m$rows, fr$.row)
      if (type == "pearson") r[i] <- r0[i] / sqrt(diag(m$V))
      else {
        L <- tryCatch(t(chol(m$V)), error = function(e) NULL)
        if (!is.null(L)) r[i] <- as.numeric(forwardsolve(L, r0[i]))
      }
    }
  }
  out$residual <- r
  out$type <- type
  out
}
