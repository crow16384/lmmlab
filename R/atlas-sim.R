# Simulated longitudinal data with a known flaw, for the atlas of diagnostics ---------------------------------
# Every scenario has a fixed seed and is drawn with `.with_seed()`, so the data, the fits and the plots are the same
# on every run and the random-number state of the session is left alone.

# Subjects x visits, Gaussian. `sd` is one value or one per visit; `rho` the AR(1) correlation of the residuals
# between neighbouring visits (0 gives independent residuals); `sd_b` the standard deviations of a random intercept and
# a random slope in time; `mean` a function of time and arm; `noise` the shape of the residual distribution.
.sim_gauss <- function(seed, n = 60L, times = 0:4, sd = 2, rho = 0, sd_b = c(2, 0), corr_b = 0,
                       mean = function(t, arm) 10 + 0.6 * t + 0.4 * arm * t,
                       noise = c("normal", "t3", "skew"), shift = NULL, spike = NULL, dropout = 0, lag_cor = c("ar1", "cs"), cor_time = FALSE,
                       re_noise = c("normal", "t3"), re_mix = NULL) {
  noise <- match.arg(noise); lag_cor <- match.arg(lag_cor); re_noise <- match.arg(re_noise)
  .with_seed(seed, {
    p <- length(times); sdv <- rep_len(sd, p)
    pos <- if (cor_time) times else seq_len(p)                                            # correlation by time distance or by visit number
    R <- if (lag_cor == "ar1") rho^abs(outer(pos, pos, "-")) else { M <- matrix(rho, p, p); diag(M) <- 1; M }
    L <- chol(R)
    id <- rep(seq_len(n), each = p); t <- rep(times, n); arm <- rep(rep(0:1, length.out = n), each = p)
    z <- matrix(stats::rnorm(n * p), n, p) %*% L                                      # correlated standard normals
    z <- switch(noise,
      normal = z,
      t3 = z / sqrt(matrix(stats::rchisq(n, 3) / 3, n, p)) / sqrt(3),                  # variance 1, heavy tails
      skew = (exp(0.9 * z) - exp(0.405)) / sqrt((exp(0.81) - 1) * exp(0.81)))        # lognormal, mean 0, variance 1
    e <- z * rep(sdv, each = n)
    b0 <- if (re_noise == "t3") stats::rt(n, 3) * sd_b[1L] / sqrt(3) else stats::rnorm(n, 0, sd_b[1L])      # t3: heavy-tailed intercepts, same variance
    if (!is.null(re_mix)) b0[seq_len(ceiling(re_mix$frac * n))] <- b0[seq_len(ceiling(re_mix$frac * n))] + re_mix$by   # a hidden subgroup
    b1 <- if (length(sd_b) > 1L && sd_b[2L] > 0) corr_b * b0 * sd_b[2L] / max(sd_b[1L], 1e-8) + sqrt(1 - corr_b^2) * stats::rnorm(n, 0, sd_b[2L]) else rep(0, n)
    y <- mean(t, arm) + rep(b0, each = p) + rep(b1, each = p) * t + as.numeric(t(e))
    if (!is.null(shift)) y[id %in% shift$subject] <- y[id %in% shift$subject] + shift$by                 # a whole subject
    if (!is.null(spike)) { k <- which(id == spike$subject & t == spike$time); y[k] <- y[k] + spike$by }   # one observation
    if (dropout > 0) {                                                                  # monotone dropout, completely at random
      last <- pmin(p, stats::rgeom(n, dropout) + 1L)
      y[rep(seq_len(p), n) > rep(last, each = p)] <- NA
    }
    data.frame(USUBJID = sprintf("S%03d", id), AVISIT = factor(paste0("V", match(t, times))), TIME = t,
               ARM = factor(c("A", "B")[arm + 1L]), Y = y, stringsAsFactors = FALSE)
  })
}

# The two standard analyses of such data ------------------------------------------------------------------
.sim_study <- function(df, time = c("visit", "continuous")) {
  time <- match.arg(time)
  if (time == "visit") lmm_roles(df, response = "Y", subject = "USUBJID", time_cat = "AVISIT", group = "ARM")
  else lmm_roles(df, response = "Y", subject = "USUBJID", time_cont = "TIME", group = "ARM")
}
.sim_quiet <- function(x) suppressWarnings(suppressMessages(x))

# One scenario = a study, its fit and its diagnosis
.sim_diagnose <- function(st, spec, engine, influence = "no", ...) {
  f <- .sim_quiet(lmm_fit(spec, st, engine))
  list(study = st, fit = f, diag = .sim_quiet(lmm_diagnose(f, st, influence = influence, ...)))
}

# Non-Gaussian studies: subjects x visits, a random intercept, one family that is not the one fitted -------------
# `kind`: pois (correct for a Poisson fit), nb (overdispersed counts), zip (extra zeros), under (underdispersed counts),
# arch (the log-mean bends in time), bin (binary), bin_arch (binary, the logit bends in time).
.sim_glmm <- function(seed, kind = c("pois", "nb", "zip", "under", "arch", "bin", "bin_arch", "bin_jump"), n = 60L, p = 6L, sd_b = 0.5) {
  kind <- match.arg(kind)
  .with_seed(seed, {
    id <- rep(seq_len(n), each = p); t <- rep(0:(p - 1L), n); b <- rep(stats::rnorm(n, 0, sd_b), each = p)
    y <- switch(kind,
      pois = stats::rpois(n * p, exp(1 + 0.15 * t + b)),
      nb = stats::rnbinom(n * p, mu = exp(1 + 0.15 * t + b), size = 0.7),
      zip = ifelse(stats::runif(n * p) < 0.35, 0L, stats::rpois(n * p, exp(1.2 + 0.1 * t + b))),
      under = stats::rbinom(n * p, 5L, stats::plogis(-0.2 + 0.1 * t + b)),
      arch = stats::rpois(n * p, exp(0.2 + 0.9 * t - 0.17 * t^2 + b)),
      bin = stats::rbinom(n * p, 1L, stats::plogis(-0.6 + 0.35 * t + b)),
      bin_jump = stats::rbinom(n * p, 1L, stats::plogis(-2 + 0.2 * t + 3 * (t == p - 1L) + b)),
      bin_arch = stats::rbinom(n * p, 1L, stats::plogis(-3 + 0.9 * (t - (p - 1L) / 2)^2 + b)))
    data.frame(id = id, t = t, y = as.integer(y))
  })
}
.sim_study_glmm <- function(df) lmm_roles(df, response = "y", subject = "id", time_cont = "t")

