# Covariance builders: pure linear algebra, no engine knowledge ------------------
#
# A registry structure = a correlation KIND x a heterogeneity flag.
#   theta = c(sd part, correlation part)
#   sd part:  one value (sigma) when homogeneous, p values (sd_1..sd_p) when heterogeneous
#   matrix  = diag(sd) %*% Corr %*% diag(sd)
# Correlation parameters are real-scale values (not engine-internal transforms):
#   mmrm keeps a Cholesky factor, nlme uses atanh-type transforms, glmmTMB log-sd /
#   fisher-z; adapters translate, the registry never stores engine internals.
# Index-based kinds (ident, cs, ar1, toep, arma, ante, un) depend on the number of
# visits p only; spatial kinds (sp_*) use the numeric time coordinates.

.abort_theta <- function(msg) .abort(msg, "lmmlab_bad_theta")

.assert_built <- function(mat, label = "matrix", tol = 1e-8) {
  if (!isTRUE(all.equal(mat, t(mat), tolerance = 1e-8))) {
    .abort(paste0("Builder produced a non-symmetric matrix (", label, ")."),
           "lmmlab_internal_error")
  }
  ev <- min(eigen(mat, symmetric = TRUE, only.values = TRUE)$values)
  if (!is.finite(ev) || ev <= tol) {
    .abort(paste0("Matrix is not positive definite (min eigenvalue ", format(ev, digits = 4),
                  ") for ", label, ". Boundary values such as |rho| = 1 or zero variances ",
                  "are not admissible for fitting."), "lmmlab_not_positive_definite")
  }
  invisible(mat)
}

# corr: p x p correlation matrix; sd_vec: length 1 (recycled) or p.
.scale_cov <- function(corr, sd_vec, label) {
  p <- nrow(corr)
  if (length(sd_vec) == 1L) sd_vec <- rep(sd_vec, p)
  if (length(sd_vec) != p || any(!is.finite(sd_vec)) || any(sd_vec <= 0)) {
    .abort_theta(paste0("Standard deviations must be finite and > 0 (", label, ")."))
  }
  mat <- corr * outer(sd_vec, sd_vec)
  mat <- (mat + t(mat)) / 2
  dimnames(mat) <- NULL
  .assert_built(mat, label)
}

.in_open_unit <- function(x) all(is.finite(x)) && all(abs(x) < 1)

# Correlation kinds: n(p) = number of correlation parameters, corr(par, times),
# start(times) = canonical admissible parameters (deterministic start values).
.cov_kinds <- local({
  lagmat <- function(p) abs(outer(seq_len(p), seq_len(p), "-"))
  spatial <- function(kernel) list(
    n = function(p) 1L,
    corr = function(par, times) {
      if (!is.finite(par) || par <= 0) .abort_theta("Spatial structures need range > 0.")
      u <- abs(outer(times, times, "-")) / par
      r <- switch(kernel, exp = exp(-u), gau = exp(-u^2),
                  sph = ifelse(u < 1, 1 - 1.5 * u + 0.5 * u^3, 0),
                  lin = pmax(1 - u, 0))   # matrix first: pmax() keeps attributes of its first argument
      diag(r) <- 1
      r
    },
    start = function(times) max(diff(range(times)), 1) / 2)
  list(
    ident = list(n = function(p) 0L,
                 corr = function(par, times) diag(length(times)),
                 start = function(times) numeric()),
    cs = list(n = function(p) 1L,
              corr = function(par, times) {
                p <- length(times)
                if (!is.finite(par) || abs(par) >= 1) .abort_theta("CS needs |rho| < 1.")
                matrix(par, p, p) + diag(1 - par, p)
              },
              start = function(times) 0.5),
    ar1 = list(n = function(p) 1L,
               corr = function(par, times) {
                 if (!.in_open_unit(par)) .abort_theta("AR1 needs |rho| < 1.")
                 par^lagmat(length(times))
               },
               start = function(times) 0.5),
    toep = list(n = function(p) p - 1L,
                corr = function(par, times) {
                  p <- length(times)
                  if (length(par) != p - 1L || !.in_open_unit(par))
                    .abort_theta(paste0("Toeplitz needs ", p - 1L, " correlations with |rho| < 1."))
                  matrix(c(1, par)[lagmat(p) + 1L], p, p)
                },
                start = function(times) 0.5^seq_len(length(times) - 1L)),
    # ARMA(1,1): r(1) = (1 + phi*th)(phi + th) / (1 + 2*phi*th + th^2), r(k) = phi^(k-1) r(1)
    arma = list(n = function(p) 2L,
                corr = function(par, times) {
                  phi <- par[1L]; th <- par[2L]
                  if (!.in_open_unit(par)) .abort_theta("ARMA(1,1) needs |phi| < 1 and |theta| < 1.")
                  r1 <- (1 + phi * th) * (phi + th) / (1 + 2 * phi * th + th^2)
                  lag <- lagmat(length(times))
                  matrix(ifelse(lag == 0L, 1, r1 * phi^pmax(lag - 1L, 0L)), nrow(lag), ncol(lag))
                },
                start = function(times) c(0.5, 0.3)),
    # Ante-dependence of order 1 (Gabriel 1962): corr[i, j] = prod_{k = i}^{j-1} rho_k,
    # rho_k = correlation of adjacent visits k, k+1.
    ante = list(n = function(p) p - 1L,
                corr = function(par, times) {
                  p <- length(times)
                  if (length(par) != p - 1L || !.in_open_unit(par))
                    .abort_theta(paste0("Ante-dependence needs ", p - 1L, " adjacent correlations with |rho| < 1."))
                  M <- diag(p)
                  ij <- which(upper.tri(M), arr.ind = TRUE)
                  M[ij] <- vapply(seq_len(nrow(ij)),
                                  function(k) prod(par[ij[k, 1L]:(ij[k, 2L] - 1L)]), numeric(1))
                  M[ij[, 2:1, drop = FALSE]] <- M[ij]
                  M
                },
                start = function(times) rep(0.5, length(times) - 1L)),
    # Unstructured correlation: par fills a unit lower-triangular T in lower.tri() order,
    # Corr = D^(-1/2) T T' D^(-1/2), D = diag(T T'). Bijective with positive-definite
    # correlation matrices: row i of chol(Corr)' divided by its diagonal gives T.
    un = list(n = function(p) as.integer(p * (p - 1L) / 2L),
              corr = function(par, times) {
                p <- length(times)
                if (length(par) != p * (p - 1L) / 2L || any(!is.finite(par)))
                  .abort_theta(paste0("UN needs ", p * (p - 1L) / 2L, " finite lower-triangle elements."))
                Tm <- diag(p)
                Tm[lower.tri(Tm)] <- par
                L <- Tm / sqrt(rowSums(Tm^2))
                tcrossprod(L)
              },
              start = function(times) rep(0.2, length(times) * (length(times) - 1L) / 2L)),
    sp_exp = spatial("exp"), sp_gau = spatial("gau"),
    sp_sph = spatial("sph"), sp_lin = spatial("lin"))
})

.check_times <- function(times, min_p, id) {
  if (!is.numeric(times) || any(!is.finite(times))) {
    .abort("`times` must be a finite numeric vector (visit indices or time coordinates).",
           "lmmlab_bad_times")
  }
  if (length(times) < min_p) {
    .abort(paste0(id, " needs at least ", min_p, " time points, got ", length(times), "."),
           "lmmlab_too_few_times")
  }
  invisible(as.numeric(times))
}

# Generic builder used by the registry.
.build_cov <- function(spec, theta, times) {
  times <- .check_times(times, spec$min_p, spec$id)
  p <- length(times)
  kind <- .cov_kinds[[spec$kind]]
  n_sd <- if (spec$hetero) p else 1L
  n <- n_sd + kind$n(p)
  if (length(theta) != n) {
    .abort_theta(paste0(spec$id, " expects ", n, " theta values at p = ", p, ", got ",
                        length(theta), "."))
  }
  if (any(!is.finite(theta))) .abort_theta(paste0(spec$id, ": non-finite theta."))
  .scale_cov(kind$corr(theta[-seq_len(n_sd)], times), theta[seq_len(n_sd)], spec$id)
}

.npar_cov <- function(spec, p) {
  as.integer((if (spec$hetero) p else 1L) + .cov_kinds[[spec$kind]]$n(p))
}

.start_cov <- function(spec, times, sd) {
  p <- length(times)
  c(rep(sd, if (spec$hetero) p else 1L), .cov_kinds[[spec$kind]]$start(as.numeric(times)))
}
