# Local sensitivity of the marginal covariance to its G and R parameters.

.nlme_cor_directions <- function(cor) {
  theta <- if (is.null(cor)) numeric() else stats::coef(cor)
  lapply(seq_along(theta), function(j) {
    step <- .Machine$double.eps^(1 / 3) * max(1, abs(theta[j]))
    hi <- lo <- theta
    hi[j] <- hi[j] + step
    lo[j] <- lo[j] - step
    plus <- nlme::corMatrix(nlme::`coef<-`(cor, value = hi))
    minus <- nlme::corMatrix(nlme::`coef<-`(cor, value = lo))
    Map(function(a, b) (a - b) / (2 * step), plus, minus)
  })
}

.gr_sensitivity <- function(fit, mats) {
  cor <- fit$native$modelStruct$corStruct
  var <- fit$native$modelStruct$varStruct
  cor_par <- if (is.null(cor)) numeric() else stats::coef(cor)
  var_groups <- if (is.null(var)) character() else names(stats::coef(var, unconstrained = FALSE))
  z <- mats[[1L]]$Z
  g_pairs <- which(if (identical(fit$spec$ranef, "RI_SLOPE_UN")) lower.tri(crossprod(z), diag = TRUE)
                   else diag(TRUE, ncol(z)), arr.ind = TRUE)
  ng <- nrow(g_pairs)
  nr <- 1L + length(var_groups) + length(cor_par)
  p <- ng + nr
  if (p != fit$npar_cov) stop("The native covariance parameter layout could not be matched.")
  n_cells <- sum(vapply(mats, function(m) as.double(nrow(m$R))^2, numeric(1)))
  if (p * n_cells > 5e6) stop("The covariance sensitivity calculation exceeds the size limit.")

  derivatives <- .nlme_cor_directions(cor)
  native_cor <- if (length(derivatives)) nlme::corMatrix(cor)
  gram <- matrix(0, p, p)
  for (m in mats) {
    R <- m$R
    Z <- m$Z
    take <- lower.tri(R, diag = TRUE)
    direction <- function(a) a[take]
    # Directions in the natural G entries and log residual standard deviations.
    g <- lapply(seq_len(ng), function(j) {
      a <- g_pairs[j, 1L]; b <- g_pairs[j, 2L]
      zz <- tcrossprod(Z[, a], Z[, b])
      direction(if (a == b) zz else zz + t(zz))
    })
    fr <- fit$frame[match(m$rows, fit$frame$.row), , drop = FALSE]
    groups <- if (is.null(fr$variance_group)) fr$visit else fr$variance_group
    v <- lapply(var_groups, function(group) {
      use <- as.numeric(groups == group)
      direction(R * outer(use, use, "+"))
    })
    if (length(derivatives) &&
        !isTRUE(all.equal(unname(native_cor[[m$subject]]), unname(stats::cov2cor(R)), tolerance = 1e-7))) {
      stop("The native residual correlation is not aligned with the subject covariance.")
    }
    sd_outer <- tcrossprod(sqrt(diag(R)))
    r <- lapply(derivatives, function(x) direction(x[[m$subject]] * sd_outer))
    J <- do.call(cbind, c(g, list(direction(2 * R)), v, r))
    gram <- gram + crossprod(J)
  }

  # Scaling prevents a change in units alone from dominating the rank calculation.
  norms <- sqrt(diag(gram))
  norms[norms == 0] <- 1
  gram <- gram / tcrossprod(norms)
  relative_sv <- function(A) {
    sv <- sqrt(pmax(eigen(A, symmetric = TRUE, only.values = TRUE)$values, 0))
    ref <- max(sv)
    if (ref > 0) sv / ref else sv
  }
  g <- seq_len(ng)
  r <- seq.int(ng + 1L, p)
  sr <- relative_sv(gram)
  tol <- 1e-6
  rank <- sum(sr > tol)
  rank_g <- sum(relative_sv(gram[g, g, drop = FALSE]) > tol)
  rank_r <- sum(relative_sv(gram[r, r, drop = FALSE]) > tol)
  data.frame(parameters_g = ng, parameters_r = nr, rank_g = rank_g, rank_r = rank_r,
             joint_rank = rank, shared_directions = max(0L, rank_g + rank_r - rank),
             relative_smallest_sv = min(sr),
             status = if (rank < p) "rank_deficient" else if (min(sr) < 1e-3) "near_dependent" else "full_rank",
             detail = NA_character_, stringsAsFactors = FALSE)
}

.diag_gr <- function(fit) {
  if (!identical(fit$engine, "nlme") || !identical(fit$spec$design, "mixed")) return(NULL)
  mats <- lmm_cov_matrices(fit)
  min_cor_eig <- function(A) {
    if (any(!is.finite(A)) || any(diag(A) <= 0)) return(NA_real_)
    .min_eig(stats::cov2cor(A))
  }
  subjects <- do.call(rbind, lapply(mats, function(m) {
    rr <- min_cor_eig(m$R); vv <- min_cor_eig(m$V)
    rebuilt <- m$Z %*% m$G %*% t(m$Z) + m$R
    err <- max(abs(m$V - rebuilt)) / max(abs(m$V), .Machine$double.xmin)
    data.frame(subject = m$subject, n_obs = nrow(m$V), min_eig_r = rr, min_eig_v = vv,
               relative_error = err,
               valid = isTRUE(rr > 0 && vv > 0 && err < 1e-7),
               row.names = NULL, stringsAsFactors = FALSE)
  }))
  rownames(subjects) <- NULL
  sensitivity <- tryCatch(.gr_sensitivity(fit, mats), error = function(e) {
    data.frame(parameters_g = NA_integer_, parameters_r = NA_integer_, rank_g = NA_integer_, rank_r = NA_integer_,
               joint_rank = NA_integer_, shared_directions = NA_integer_, relative_smallest_sv = NA_real_,
               status = "unavailable", detail = conditionMessage(e), stringsAsFactors = FALSE)
  })
  list(sensitivity = sensitivity, subjects = subjects)
}
