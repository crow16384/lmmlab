# GLMM diagnostics, numeric layer: simulation-based quantile residuals and tests ----------------

# Run `expr` with a fixed RNG state (Mersenne-Twister, inversion, rejection sampling) and restore
# the caller's state afterwards.
.with_seed <- function(seed, expr) {
  had <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  old <- if (had) get(".Random.seed", envir = globalenv(), inherits = FALSE) else NULL
  old_kind <- RNGkind()
  on.exit({
    suppressWarnings(do.call(RNGkind, as.list(old_kind)))
    if (had) assign(".Random.seed", old, envir = globalenv())
    else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) rm(".Random.seed", envir = globalenv())
  }, add = TRUE)
  suppressWarnings(set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection"))
  force(expr)
}

# Seed derived from the specification hash: the same specification always simulates the same data.
.sim_seed <- function(fit) {
  s <- strtoi(substr(fit$spec_hash, 1L, 7L), 16L)
  if (is.na(s)) .abort("The fit has no specification hash to derive a seed from.", "lmmlab_internal_error")
  as.integer(s)
}

# n x nsim matrix of simulated responses, rows aligned with fit$frame. `re = "new"` draws new
# random effects (the model as a data-generating process); "fitted" conditions on the estimated ones.
.simulate_matrix <- function(fit, nsim, re = c("new", "fitted")) {
  re <- match.arg(re)
  if (identical(fit$engine, "glmmTMB") && identical(re, "fitted")) {
    .abort("glmmTMB cannot simulate conditionally on the estimated random effects (its simulate() always draws new ones); use re = \"new\" or a lme4 fit.", "lmmlab_not_available")
  }
  seed <- .sim_seed(fit)
  # the engines' own simulate() with the seed applied around it, so the caller's RNG state is restored
  raw <- .with_seed(seed, switch(fit$engine,
    lme4 = stats::simulate(fit$native, nsim = nsim, use.u = identical(re, "fitted")),
    glmmTMB = stats::simulate(fit$native, nsim = nsim),
    .abort("Simulation-based diagnostics need a lme4 or glmmTMB fit.", "lmmlab_not_available")))
  rn <- row.names(raw)
  # glmmTMB can return positional labels even when the fitted rows have other IDs.
  if (identical(fit$engine, "glmmTMB") && identical(rn, as.character(seq_len(nrow(raw))))) {
    rn <- rownames(stats::model.frame(fit$native))
  }
  rows <- as.character(fit$frame$.row)
  ix <- match(rows, rn)
  if (length(rn) != nrow(raw) || length(rows) != nrow(raw) || anyNA(ix) || anyDuplicated(ix)) {
    stop("simulated rows do not match the rows of the fit")
  }
  # glmmTMB returns (successes, failures) pairs for binomial responses: use the proportion of successes
  one <- function(v) if (is.matrix(v)) v[, 1L] / rowSums(v) else as.numeric(v)
  s <- vapply(raw, one, numeric(nrow(raw)))
  s <- s[ix, , drop = FALSE]
  storage.mode(s) <- "double"
  dimnames(s) <- NULL
  s
}

# Treat the observed and simulated data sets symmetrically. Within each observation,
# ranks against the other columns give leave-one-data-set-out PIT values. A column
# retains all observations of a simulated study, including dependence within subjects.
.glmm_rank_checks <- function(y, S, seed) {
  draws <- cbind(y, S)
  n <- nrow(draws); B <- ncol(S)
  lo <- hi <- matrix(0, n, B + 1L)
  for (i in seq_len(n)) {
    lo[i, ] <- rank(draws[i, ], ties.method = "min") - 1L
    hi[i, ] <- rank(draws[i, ], ties.method = "max") - 1L
  }
  U <- .with_seed(seed, matrix(stats::runif(n * (B + 1L)), n))
  u <- lo / B + U * ((hi - lo) / B)
  ks <- apply(u, 2L, function(z) {
    z <- sort(z)
    max(seq_len(n) / n - z, z - (seq_len(n) - 1L) / n)
  })
  out <- colSums(hi == 0L | lo == B)
  result <- function(z) list(observed = z[1L], simulated = z[-1L],
                             p = mean(z >= z[1L]))
  list(quantile = u[, 1L], uniformity = result(ks), outliers = result(out))
}

.two_sided <- function(obs, sim) {
  n <- length(sim)
  min(1, 2 * min((1 + sum(sim >= obs)) / (n + 1), (1 + sum(sim <= obs)) / (n + 1)))
}

# Equal-count bins in the order of `x` (ties broken by position: deterministic)
.bins <- function(x, k) {
  k <- max(1L, min(as.integer(k), length(x)))
  r <- rank(x, ties.method = "first")
  ceiling(r * k / length(x))
}

.wilson <- function(x, n, z = 1.96) {
  p <- x / n; d <- 1 + z^2 / n
  ctr <- (p + z^2 / (2 * n)) / d; hw <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / d
  cbind(lower = ctr - hw, upper = ctr + hw)
}

.glmm_diag <- function(fit, nsim, re) {
  y <- fit$frame$observed; n <- length(y)
  S <- .simulate_matrix(fit, nsim, re)
  seed <- .sim_seed(fit)
  checks <- .glmm_rank_checks(y, S, seed + 1L)
  u <- checks$quantile
  m <- rowMeans(S); v <- rowSums((S - m)^2) / (nsim - 1L)
  keep <- v > 0
  T_obs <- sum((y[keep] - m[keep])^2 / v[keep]); T_sim <- colSums((S[keep, , drop = FALSE] - m[keep])^2 / v[keep])
  fam <- fit$family
  counts <- fam %in% c("poisson", "nbinom2")
  z_obs <- sum(y == 0); z_sim <- colSums(S == 0)
  # conditional Pearson dispersion (count families, whose variance has no free scale): Pearson chi-square over the
  # residual degrees of freedom, with the random effects at their predictions; one-sided, overdispersion only
  pr <- lmm_residuals(fit, "pearson")$residual
  pe <- .pearson_dispersion(pr, n - fit$npar_fixed - fit$npar_cov, counts)
  ks <- checks$uniformity; ot <- checks$outliers
  n_out <- ot$observed
  tests <- data.frame(
    test = c("uniformity", "outliers", "dispersion", "zeros", "conditional_dispersion"),
    statistic = c(ks$observed, n_out / n, T_obs / mean(T_sim), if (counts) z_obs / max(mean(z_sim), 1e-12) else NA_real_, pe$ratio),
    p.value = c(ks$p, ot$p, .two_sided(T_obs, T_sim), if (counts) .two_sided(z_obs, z_sim) else NA_real_, pe$p),
    note = c("Kolmogorov-Smirnov distance; p-value calibrated against whole simulated data sets",
             sprintf("%d of %d observations outside every simulated value (simulated mean %.2f)", n_out, n, mean(ot$simulated)),
             "observed / mean simulated sum of squared standardised deviations; above 1 = overdispersed",
             if (counts) sprintf("observed %d zeros; simulated mean %.1f", z_obs, mean(z_sim)) else "only for count families",
             if (!is.na(pe$ratio)) sprintf("Pearson chi-square %.1f on %.0f residual df; one-sided (overdispersion)", pe$chisq, pe$rdf) else "only for count families"),
    stringsAsFactors = FALSE)
  fr <- fit$frame
  res <- fr
  res$fitted_cond <- fr$observed - lmm_residuals(fit, "conditional")$residual
  res$pred_pop <- m
  res$marginal <- fr$observed - fr$fitted
  res$conditional <- lmm_residuals(fit, "conditional")$residual
  res$pearson <- pr
  res$quantile <- u
  res$quantile_z <- stats::qnorm(pmin(pmax(u, 1 / (2 * nsim)), 1 - 1 / (2 * nsim)))
  # calibration of the population-level mean: observed against the simulated mean, ten equal-count bins
  b <- .bins(m, 10L)
  cal <- do.call(rbind, lapply(sort(unique(b)), function(k) {
    i <- b == k; nn <- sum(i); ob <- mean(y[i])
    ci <- if (identical(fam, "binomial")) .wilson(sum(y[i]), nn) else {
      se <- stats::sd(y[i]) / sqrt(nn); cbind(lower = ob - 1.96 * se, upper = ob + 1.96 * se) }
    data.frame(bin = k, n = nn, predicted = mean(m[i]), observed = ob, lower = ci[, "lower"], upper = ci[, "upper"])
  }))
  binned <- NULL
  if (identical(fam, "binomial")) {                        # binned residuals (Gelman & Hill)
    k <- max(2L, min(50L, floor(sqrt(n)))); bb <- .bins(m, k)
    binned <- do.call(rbind, lapply(sort(unique(bb)), function(j) {
      i <- bb == j; pj <- mean(m[i]); nn <- sum(i)
      data.frame(bin = j, n = nn, predicted = pj, residual = mean(y[i] - m[i]), bound = 2 * sqrt(pj * (1 - pj) / nn))
    }))
    binned$outside <- abs(binned$residual) > binned$bound
  }
  qb <- .bins(m, 10L)
  qbins <- do.call(rbind, lapply(sort(unique(qb)), function(j) {
    i <- qb == j; q <- stats::quantile(u[i], c(0.25, 0.5, 0.75), names = FALSE, type = 7)
    data.frame(bin = j, n = sum(i), predicted = mean(m[i]), q25 = q[1L], q50 = q[2L], q75 = q[3L])
  }))
  list(residuals = res, tests = tests, calibration = cal, binned = binned, qbins = qbins,
       sim = list(nsim = nsim, seed = seed, re = re, uniformity = ks, outliers = ot, dispersion = list(observed = T_obs, simulated = T_sim), pearson = pe,
                  zeros = if (counts) list(observed = z_obs, simulated = z_sim) else NULL))
}

# Conditional Pearson dispersion: ratio = sum of squared Pearson residuals / residual df, referred to
# chisq(rdf) in the upper tail. The predicted random effects absorb part of the variation, so for a correct
# model the ratio lies below 1 and the lower tail is not interpretable: the test is one-sided and
# conservative. Only for count families (poisson, nbinom2), whose variance has no free scale.
.pearson_dispersion <- function(pr, rdf, counts) {
  na <- list(ratio = NA_real_, p = NA_real_, chisq = NA_real_, rdf = NA_real_)
  pr <- pr[is.finite(pr)]
  if (!counts || !length(pr) || !is.finite(rdf) || rdf < 1) return(na)
  x <- sum(pr^2)
  list(ratio = x / rdf, p = stats::pchisq(x, rdf, lower.tail = FALSE), chisq = x, rdf = rdf)
}

