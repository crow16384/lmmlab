# Diagnostics, numeric layer: tables that the print and the plots are built from ----------------

#' Fixed-effect covariance matrix and random-effect predictions of a fit
#'
#' `lmm_vcov()` returns the covariance matrix of the fixed-effect estimates, with the term names of
#' the coefficient table. `lmm_ranef()` returns the predicted random effects (BLUPs), one row per
#' subject and one column per random-effect term; models without random effects have none.
#'
#' @param fit An `lmm_fit` with a usable record (status other than `error`).
#' @return `lmm_vcov()`: a matrix; `lmm_ranef()`: a data frame with `subject` and the terms.
#' @export
lmm_vcov <- function(fit) {
  .check_fit(fit)
  v <- stats::vcov(fit$native)
  if (is.list(v) && !is.matrix(v) && !is.null(v$cond)) v <- v$cond
  v <- as.matrix(v)
  nm <- fit$coef$term
  if (!all(nm %in% rownames(v))) {
    .abort("The engine's covariance matrix does not carry the terms of the coefficient table.", "lmmlab_internal_error")
  }
  v[nm, nm, drop = FALSE]
}

#' @rdname lmm_vcov
#' @export
lmm_ranef <- function(fit) {
  .check_fit(fit)
  if (is.null(fit$spec$ranef)) .abort("The model has no random effects.", "lmmlab_not_available")
  parts <- switch(fit$engine,
    nlme = list(nlme::ranef(fit$native)),
    lme4 = lme4::ranef(fit$native),
    glmmTMB = glmmTMB::ranef(fit$native)$cond,
    .abort("This engine has no random effects.", "lmmlab_not_available"))
  parts <- lapply(unname(parts), function(p) as.data.frame(p, check.names = FALSE))
  subj <- rownames(parts[[1L]])
  out <- do.call(cbind, lapply(parts, function(p) p[match(subj, rownames(p)), , drop = FALSE]))
  nm <- colnames(out); colnames(out) <- ifelse(grepl("^\\(Intercept\\)", nm) & duplicated(nm), paste0(nm, "_2"), nm)
  out <- cbind(subject = subj, out); rownames(out) <- NULL
  out$subject <- as.character(out$subject)
  out[order(out$subject), , drop = FALSE]
}

.check_fit <- function(fit) {
  if (!inherits(fit, "lmm_fit")) .abort("`fit` must be an lmm_fit.", "lmmlab_bad_arg")
  if (identical(fit$status, "error") || is.null(fit$native)) .abort("The fit has no usable model object (status error).", "lmmlab_bad_arg")
  .load_fit_engine(fit)
  invisible(fit)
}

# Residual table: every residual type next to the observation key ------------------------------
.diag_residuals <- function(fit, covariance_available = TRUE) {
  fr <- fit$frame
  out <- fr
  out$marginal <- lmm_residuals(fit, "marginal")$residual
  out$conditional <- lmm_residuals(fit, "conditional")$residual
  out$pearson <- if (covariance_available) lmm_residuals(fit, "pearson")$residual else NA_real_
  out$cholesky <- if (covariance_available) lmm_residuals(fit, "cholesky")$residual else NA_real_
  out$fitted_cond <- fr$observed - out$conditional
  out
}

# Visit / time labels of the frame, ordered
.time_key <- function(fr) {
  if (!all(is.na(fr$visit))) return(factor(fr$visit, levels = unique(fr$visit[order(fr$time)])))
  factor(format(round(fr$time, 8)), levels = format(sort(unique(round(fr$time, 8)))))
}

# Observations by visit (or time point) ----------------------------------------------------------
.diag_missing <- function(fit, study = NULL) {
  fr <- fit$frame; k <- .time_key(fr)
  if (nlevels(k) > 20L) k <- cut(fr$time, breaks = 10L, dig.lab = 3)      # dense continuous time: ten intervals
  n <- as.integer(table(k)); tot <- fit$n_subjects
  tab <- data.frame(point = levels(k), n_obs = n, n_subjects = as.integer(tapply(fr$subject, k, function(z) length(unique(z)))),
                    stringsAsFactors = FALSE)
  tab$n_subjects[is.na(tab$n_subjects)] <- 0L
  tab$pct_of_subjects <- 100 * tab$n_subjects / tot
  rows_total <- if (!is.null(study)) nrow(study$data_obj$data) else NA_integer_
  list(by_point = tab, n_subjects = tot, rows_in_data = rows_total, rows_used = fit$nobs,
       rows_dropped = if (is.na(rows_total)) NA_integer_ else rows_total - fit$nobs)
}

# Variance components and boundary flags --------------------------------------------------------
.diag_boundary <- function(fit) {
  vc <- fit$varcomp; out <- list()
  add <- function(component, estimate, note = NA_character_) {
    out[[length(out) + 1L]] <<- data.frame(component = component, estimate = estimate, note = note, stringsAsFactors = FALSE)
  }
  gauss <- identical(fit$family, "gaussian")
  scale <- if (gauss && !is.null(vc$sigma) && is.finite(vc$sigma)) vc$sigma^2 else 1
  if (!is.null(vc$residual_sd)) scale <- mean(vc$residual_sd^2)
  if (!is.null(vc$G)) {
    G <- vc$G; sd <- sqrt(pmax(diag(G), 0))
    for (i in seq_along(sd)) {
      add(paste0("sd(", rownames(G)[i], ")"), sd[i],
          if (diag(G)[i] / scale < .sing_tol) "at the boundary (variance 0)" else NA_character_)
    }
    if (nrow(G) > 1L && all(sd > 0)) {
      cr <- stats::cov2cor(G)
      for (i in 2:nrow(G)) for (j in seq_len(i - 1L)) {
        add(paste0("cor(", rownames(G)[j], ", ", rownames(G)[i], ")"), cr[i, j],
            if (abs(cr[i, j]) > 1 - 1e-4) "at the boundary (|correlation| = 1)" else NA_character_)
      }
    }
  }
  if (!is.null(vc$sigma) && is.finite(vc$sigma)) add(if (gauss) "sd(residual)" else "dispersion parameter (sigma)", vc$sigma)
  for (group in names(vc$residual_sd)) {
    add(paste0("sd(residual: ", group, ")"), vc$residual_sd[[group]])
  }
  if (is.null(vc$G) && !is.null(vc$visit_cov)) {
    V <- vc$visit_cov; sdv <- sqrt(pmax(diag(V), 0)); lv <- if (!is.null(rownames(V))) rownames(V) else if (length(fit$spec$time$levels) == length(sdv)) fit$spec$time$levels else seq_along(sdv)
    if (length(sdv) <= 8L) for (i in seq_along(sdv)) add(paste0("sd(", lv[i], ")"), sdv[i])
    else { add("sd(visit), smallest", min(sdv)); add("sd(visit), largest", max(sdv)) }
    ev <- tryCatch(.min_eig(stats::cov2cor(vc$visit_cov)), error = function(e) NA_real_)
    add("min eigenvalue of the visit correlation matrix", ev, if (is.finite(ev) && ev < .sing_tol) "singular covariance" else NA_character_)
  }
  do.call(rbind, out)
}

# Positive definiteness of the visit-by-visit matrices and how many subjects stand behind each pair -----
# `n` holds, for every pair of visits, the number of observation pairs (subjects with both visits when each
# subject has one observation per visit). The empirical matrix is built from different subjects in every
# cell, so with incomplete data it is not guaranteed to be positive definite; the model matrix is an average
# of implied matrices over the same pairs and is checked in the same way.
.pd_check <- function(emp, mod, n, frac = 0.3) {
  one <- function(m) {
    if (anyNA(m)) return(list(min_eig = NA_real_, pd = NA, note = "a pair of visits is never observed together"))
    ev <- tryCatch(.min_eig(stats::cov2cor(m)), error = function(e) NA_real_)
    list(min_eig = ev, pd = is.finite(ev) && ev > .sing_tol, note = NA_character_)
  }
  off <- row(n) != col(n)
  nmax <- if (any(off)) max(n[off]) else max(n)
  low <- off & n < frac * nmax
  list(empirical = one(emp), model = one(mod), frac = frac,
       n_min = if (any(off)) min(n[off]) else NA_integer_, n_max = nmax,
       low = low, any_low = any(low))
}

# Model-implied vs empirical covariance of the marginal residuals (visit-indexed models) -----
.diag_cov_compare <- function(fit) {
  fr <- fit$frame
  if (all(is.na(fr$visit))) return(NULL)
  lv <- levels(.time_key(fr)); p <- length(lv)
  mats <- lmm_cov_matrices(fit)
  r <- lmm_residuals(fit, "marginal")$residual
  emp <- matrix(NA_real_, p, p, dimnames = list(lv, lv)); mod <- emp
  sums <- matrix(0, p, p); msum <- matrix(0, p, p); cnt <- matrix(0L, p, p)
  for (s in names(mats)) {
    ix <- which(fr$subject == s); v <- match(fr$visit[ix], lv); rr <- r[ix]
    V <- mats[[s]]$V
    if (is.null(V)) return(NULL)
    for (a in seq_along(ix)) for (b in seq_along(ix)) {
      sums[v[a], v[b]] <- sums[v[a], v[b]] + rr[a] * rr[b]
      msum[v[a], v[b]] <- msum[v[a], v[b]] + V[a, b]
      cnt[v[a], v[b]] <- cnt[v[a], v[b]] + 1L
    }
  }
  ok <- cnt > 0L
  emp[ok] <- sums[ok] / cnt[ok]; mod[ok] <- msum[ok] / cnt[ok]
  npair <- cnt; dimnames(npair) <- dimnames(emp)
  list(empirical = emp, model = mod, n_pairs = npair, pd = .pd_check(emp, mod, npair),
       max_abs_diff = max(abs(emp - mod), na.rm = TRUE), rel_diff = max(abs(emp - mod), na.rm = TRUE) / max(abs(mod), na.rm = TRUE))
}

# Semivariogram of the marginal residuals: empirical against the model, over the same pairs ---
.diag_variogram <- function(fit, max_bins = 20L) {
  fr <- fit$frame; mats <- lmm_cov_matrices(fit)
  r <- lmm_residuals(fit, "marginal")$residual
  time <- if (is.null(fr$correlation_time)) fr$time else fr$correlation_time
  by_subject <- split(seq_len(nrow(fr)), fr$subject)
  pairs <- lapply(names(mats), function(s) {
    ix <- by_subject[[s]]; V <- mats[[s]]$V
    if (length(ix) < 2L || is.null(V)) return(NULL)
    ij <- utils::combn(length(ix), 2L)
    a <- ij[1L, ]; b <- ij[2L, ]; v <- diag(V)
    data.frame(lag = abs(time[ix[a]] - time[ix[b]]),
               emp = 0.5 * (r[ix[a]] - r[ix[b]])^2,
               mod = 0.5 * (v[a] + v[b] - 2 * V[cbind(a, b)]))
  })
  d <- do.call(rbind, pairs)
  if (is.null(d)) return(data.frame(lag = numeric(), empirical = numeric(), model = numeric(), n = integer()))
  lag <- d$lag
  key <- round(lag, 8); u <- sort(unique(key))
  d$g <- if (length(u) <= max_bins) match(key, u) else cut(lag, breaks = seq(min(lag) - 1e-9, max(lag) + 1e-9, length.out = max_bins + 1L), labels = FALSE)
  agg <- do.call(rbind, lapply(sort(unique(d$g)), function(g) {
    z <- d[d$g == g, ]
    data.frame(lag = mean(z$lag), empirical = mean(z$emp), model = mean(z$mod), n = nrow(z))
  }))
  agg[order(agg$lag), , drop = FALSE]
}

# Autocorrelation of the decorrelated residuals by within-subject lag --------------------------
.diag_acf <- function(fit, max_lag = NULL) {
  rs <- .diag_residuals(fit)
  time <- if (is.null(rs$correlation_time)) rs$time else rs$correlation_time
  rs <- rs[order(rs$subject, time), ]
  by <- split(rs$cholesky, rs$subject)
  mx <- max(vapply(by, length, 1L)) - 1L
  if (is.null(max_lag)) max_lag <- min(mx, 10L)
  rows <- lapply(seq_len(max(max_lag, 0L)), function(k) {
    a <- unlist(lapply(by, function(z) if (length(z) > k) z[seq_len(length(z) - k)] else NULL))
    b <- unlist(lapply(by, function(z) if (length(z) > k) z[(k + 1L):length(z)] else NULL))
    keep <- is.finite(a) & is.finite(b)
    a <- a[keep]; b <- b[keep]
    n <- length(a)
    denom <- sqrt(sum(a^2) * sum(b^2))
    data.frame(lag = k, acf = if (denom > 0) sum(a * b) / denom else NA_real_, n_pairs = n,
               bound = if (n) 1.96 / sqrt(n) else NA_real_)
  })
  do.call(rbind, rows)
}
