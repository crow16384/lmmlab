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
  cor <- NULL
  var_groups <- names(fit$varcomp$residual_sd)[-1L]  # remaining group effects relative to a common scale
  if (identical(fit$engine, "nlme")) {
    cor <- fit$native$modelStruct$corStruct
    var <- fit$native$modelStruct$varStruct
    var_groups <- if (is.null(var)) character() else names(stats::coef(var, unconstrained = FALSE))
  }
  z <- mats[[1L]]$Z
  g_pairs <- which(if (identical(fit$spec$ranef, "RI_SLOPE_UN")) lower.tri(crossprod(z), diag = TRUE)
                   else diag(TRUE, ncol(z)), arr.ind = TRUE)
  ng <- nrow(g_pairs)
  n_cor <- if (is.null(cor)) 0L else length(stats::coef(cor))
  nr <- 1L + length(var_groups) + n_cor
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
  singular_values <- function(values) sqrt(pmax(values, 0))
  relative <- function(sv) if (max(sv) > 0) sv / max(sv) else sv
  tol <- 1e-6
  near_tol <- 1e-3
  basis <- function(indices) {
    e <- eigen(gram[indices, indices, drop = FALSE], symmetric = TRUE)
    sv <- singular_values(e$values)
    keep <- relative(sv) > tol
    sweep(e$vectors[, keep, drop = FALSE], 2L, sv[keep], "/")
  }
  g <- seq_len(ng)
  r <- seq.int(ng + 1L, p)
  sr <- relative(singular_values(eigen(gram, symmetric = TRUE, only.values = TRUE)$values))
  rank <- sum(sr > tol)
  bg <- basis(g)
  br <- basis(r)
  rank_g <- ncol(bg)
  rank_r <- ncol(br)
  # In the retained orthonormal bases the largest singular value is the cosine
  # of the smallest angle between the two derivative subspaces.
  angle <- NA_real_
  if (rank_g && rank_r) {
    cross <- crossprod(bg, gram[g, r, drop = FALSE]) %*% br
    cosine <- min(1, svd(cross, nu = 0, nv = 0)$d[1L])
    angle <- acos(cosine)
  }
  shared <- max(0L, rank_g + rank_r - rank)
  status <- if (rank < p) "rank_deficient" else if (min(sr) < near_tol) "near_dependent" else "full_rank"
  detail <- if (shared > 0L) {
    "G and R share covariance directions on the fitted schedules."
  } else if (isTRUE(sin(angle) < near_tol)) {
    "G and R can produce nearly the same covariance change on the fitted schedules."
  } else if (status != "full_rank") {
    "Some covariance parameters have dependent or nearly dependent effects on the fitted schedules."
  } else NA_character_
  data.frame(parameters_g = ng, parameters_r = nr, rank_g = rank_g, rank_r = rank_r,
             joint_rank = rank, shared_directions = shared, relative_smallest_sv = min(sr),
             status = status, detail = detail, min_gr_angle_deg = angle * 180 / pi, stringsAsFactors = FALSE)
}

.supports_gr <- function(fit) {
  identical(fit$spec$design, "mixed") &&
    (identical(fit$engine, "nlme") || !is.null(fit$varcomp$residual_sd))
}

.gr_unavailable <- function(e) {
  data.frame(parameters_g = NA_integer_, parameters_r = NA_integer_, rank_g = NA_integer_, rank_r = NA_integer_,
             joint_rank = NA_integer_, shared_directions = NA_integer_, relative_smallest_sv = NA_real_,
             status = "unavailable", detail = conditionMessage(e), min_gr_angle_deg = NA_real_, stringsAsFactors = FALSE)
}

.diag_gr <- function(fit) {
  if (!.supports_gr(fit)) return(NULL)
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
  sensitivity <- tryCatch(.gr_sensitivity(fit, mats), error = .gr_unavailable)
  list(sensitivity = sensitivity, subjects = subjects)
}
