skip_if_not_installed("lme4"); skip_if_not_installed("glmmTMB"); skip_if_not_installed("ggplot2")

quiet <- function(x) suppressWarnings(suppressMessages(x))

# Data with a known generating process (base R, fixed seeds): subjects x visits with a random intercept
gen <- function(seed, kind = c("pois", "nb", "zip", "binary", "binary_quad"), n = 40L, p = 6L) {
  kind <- match.arg(kind)
  set.seed(seed)
  id <- rep(seq_len(n), each = p); t <- rep(0:(p - 1L), n); b <- rep(stats::rnorm(n, 0, 0.5), each = p)
  y <- switch(kind,
    pois = stats::rpois(n * p, exp(1 + 0.15 * t + b)),
    nb = stats::rnbinom(n * p, mu = exp(1 + 0.15 * t + b), size = 0.7),
    zip = ifelse(stats::runif(n * p) < 0.35, 0L, stats::rpois(n * p, exp(1.2 + 0.1 * t + b))),
    binary = stats::rbinom(n * p, 1, stats::plogis(-0.6 + 0.35 * t + b)),
    binary_quad = stats::rbinom(n * p, 1, stats::plogis(-3 + 0.9 * (t - 2.5)^2 + b)))
  lmm_roles(data.frame(id = id, t = t, y = as.integer(y)), response = "y", subject = "id", time_cont = "t")
}
fit_of <- function(st, family, engine = "lme4") quiet(lmm_fit(lmm_spec(st, family = family), st, engine))
diag_of <- function(f, st = NULL, ...) quiet(lmm_diagnose(f, st, influence = "no", ...))

st_pois <- gen(11, "pois"); f_pois <- fit_of(st_pois, "poisson"); d_pois <- diag_of(f_pois)
st_nb <- gen(12, "nb", n = 80L); f_nb_p <- fit_of(st_nb, "poisson"); d_nb_p <- diag_of(f_nb_p)
f_nb_n <- fit_of(st_nb, "nbinom2", "glmmTMB"); d_nb_n <- diag_of(f_nb_n)
st_zip <- gen(13, "zip"); d_zip <- diag_of(fit_of(st_zip, "poisson"))
st_bin <- gen(14, "binary"); f_bin <- fit_of(st_bin, "binomial"); d_bin <- diag_of(f_bin)
st_bq <- gen(15, "binary_quad"); d_bq <- diag_of(fit_of(st_bq, "binomial"))
tv <- function(d, nm) d$tests[d$tests$test == nm, ]

test_that("seed, RNG state and determinism", {
  expect_equal(lmmlab:::.sim_seed(f_pois), strtoi(substr(f_pois$spec_hash, 1L, 7L), 16L))
  expect_false(lmmlab:::.sim_seed(f_pois) == lmmlab:::.sim_seed(f_bin))               # another specification, another seed
  expect_identical(d_pois$sim$seed, lmmlab:::.sim_seed(f_pois))
  again <- diag_of(f_pois)
  expect_identical(again$tests, d_pois$tests); expect_identical(again$residuals, d_pois$residuals)
  expect_identical(again$calibration, d_pois$calibration); expect_identical(again$sim, d_pois$sim)
  set.seed(42); a <- stats::runif(1L); b <- stats::runif(1L)                          # the caller's random stream is untouched
  set.seed(42); a2 <- stats::runif(1L); invisible(diag_of(f_pois)); b2 <- stats::runif(1L)
  expect_identical(c(a, b), c(a2, b2))
  more <- diag_of(f_pois, nsim = 100L)                                                # nsim is part of the object
  expect_equal(more$sim$nsim, 100L); expect_equal(length(more$sim$dispersion$simulated), 100L)
})

test_that("quantile residuals follow their definition", {
  S <- lmmlab:::.simulate_matrix(f_pois, 250L); y <- f_pois$frame$observed
  expect_equal(dim(S), c(f_pois$nobs, 250L))
  lo <- rowMeans(S < y); hi <- rowMeans(S <= y); u <- d_pois$residuals$quantile
  expect_true(all(u >= lo - 1e-12 & u <= hi + 1e-12))
  expect_gt(sum(hi > lo), 200)                                                        # discrete data: ties are randomised
  expect_gt(stats::cor(u, d_pois$residuals$pred_pop, method = "spearman") + 1, 0)     # a number, not NA
  expect_equal(d_pois$residuals$pred_pop, rowMeans(S))
  expect_equal(d_pois$residuals$quantile_z, stats::qnorm(pmin(pmax(u, 1 / 500), 1 - 1 / 500)))
  expect_true(all(is.finite(d_pois$residuals$quantile_z)))
  # the simulation is reproducible and aligned with the model frame
  expect_identical(lmmlab:::.simulate_matrix(f_pois, 250L), S)
  expect_equal(d_pois$residuals$.row, f_pois$frame$.row)
  # glmmTMB: automatic row names must not break the alignment
  f_t <- fit_of(st_pois, "poisson", "glmmTMB"); St <- lmmlab:::.simulate_matrix(f_t, 60L)
  expect_equal(dim(St), c(f_t$nobs, 60L))
})

test_that("tests: hand recomputation from the simulations", {
  S <- lmmlab:::.simulate_matrix(f_nb_p, 250L); y <- f_nb_p$frame$observed
  m <- rowMeans(S); v <- apply(S, 1L, stats::var); k <- v > 0
  Tobs <- sum((y[k] - m[k])^2 / v[k]); Tsim <- apply(S[k, ], 2L, function(z) sum((z - m[k])^2 / v[k]))
  t <- tv(d_nb_p, "dispersion")
  expect_equal(t$statistic, Tobs / mean(Tsim), tolerance = 1e-10)
  p <- min(1, 2 * min((1 + sum(Tsim >= Tobs)) / 251, (1 + sum(Tsim <= Tobs)) / 251)); expect_equal(t$p.value, p)
  expect_equal(d_nb_p$sim$dispersion$observed, Tobs); expect_equal(d_nb_p$sim$dispersion$simulated, Tsim, ignore_attr = TRUE)
  nout <- sum(y < apply(S, 1L, min) | y > apply(S, 1L, max))
  o <- tv(d_nb_p, "outliers"); expect_equal(o$statistic * f_nb_p$nobs, nout)
  draws <- cbind(y, S)
  j <- 2L; x <- draws[, j]; ref <- draws[, -j]
  ref_out <- sum(x < apply(ref, 1L, min) | x > apply(ref, 1L, max))
  expect_equal(d_nb_p$sim$outliers$simulated[j - 1L], ref_out)
  expect_equal(o$p.value, (1 + sum(d_nb_p$sim$outliers$simulated >= nout)) / 251)
  expect_gte(nout, 0L)
  u <- d_nb_p$residuals$quantile
  ks <- suppressWarnings(stats::ks.test(u, "punif", exact = FALSE)); ut <- tv(d_nb_p, "uniformity")
  expect_equal(ut$statistic, unname(ks$statistic)); expect_equal(ut$p.value, (1 + sum(d_nb_p$sim$uniformity$simulated >= ut$statistic)) / 251)
  uniforms <- lmmlab:::.with_seed(d_nb_p$sim$seed + 1L, matrix(runif(length(draws)), nrow(draws)))
  lo <- rowMeans(ref < x); hi <- rowMeans(ref <= x)
  ref_u <- lo + uniforms[, j] * (hi - lo)
  ref_ks <- suppressWarnings(ks.test(ref_u, "punif", exact = FALSE))
  expect_equal(d_nb_p$sim$uniformity$simulated[j - 1L], unname(ref_ks$statistic))
  z <- tv(d_nb_p, "zeros"); expect_equal(z$statistic, sum(y == 0) / mean(colSums(S == 0)), tolerance = 1e-10)
  expect_equal(d_nb_p$sim$zeros$observed, sum(y == 0))
  expect_true(is.na(tv(d_bin, "zeros")$p.value)); expect_null(d_bin$sim$zeros)         # not defined for binary responses
  expect_equal(nrow(d_pois$tests), 5L); expect_equal(d_pois$tests$test, c("uniformity", "outliers", "dispersion", "zeros", "conditional_dispersion"))
})

test_that("conditional Pearson dispersion: definition, scope, known processes, engines", {
  pd <- lmmlab:::.pearson_dispersion
  # the helper: ratio and upper tail of chisq(rdf); only for counts; needs positive df
  x <- c(1.2, -0.7, 0.4, 2.1, -1.5)
  r <- pd(x, 3, TRUE); expect_equal(r$ratio, sum(x^2) / 3); expect_equal(r$p, stats::pchisq(sum(x^2), 3, lower.tail = FALSE)); expect_equal(r$chisq, sum(x^2)); expect_equal(r$rdf, 3)
  expect_true(is.na(pd(x, 3, FALSE)$ratio)); expect_true(is.na(pd(x, 0, TRUE)$ratio)); expect_true(is.na(pd(numeric(), 3, TRUE)$ratio))
  expect_equal(pd(c(x, NA, Inf), 3, TRUE)$ratio, sum(x^2) / 3)                          # non-finite residuals are left out
  # by hand for a Poisson fit: Pearson residual = (y - mu_cond) / sqrt(mu_cond), residual df = n - fixed - covariance parameters
  fc <- d_pois$residuals$fitted_cond; y <- d_pois$residuals$observed
  chisq <- sum(((y - fc) / sqrt(fc))^2); rdf <- f_pois$nobs - f_pois$npar_fixed - f_pois$npar_cov
  t <- tv(d_pois, "conditional_dispersion")
  expect_equal(t$statistic, chisq / rdf, tolerance = 1e-6); expect_equal(t$p.value, stats::pchisq(chisq, rdf, lower.tail = FALSE), tolerance = 1e-6)
  expect_equal(d_pois$sim$pearson$rdf, rdf); expect_equal(rdf, 240 - 2 - 1)
  expect_match(t$note, "Pearson chi-square .* on 237 residual df; one-sided")
  # scope: count families only
  expect_true(is.na(tv(d_bin, "conditional_dispersion")$statistic)); expect_true(is.na(tv(d_bin, "conditional_dispersion")$p.value))
  expect_equal(tv(d_bin, "conditional_dispersion")$note, "only for count families")
  d_g <- diag_of(quiet(lmm_fit(lmm_spec(sleep_study(), family = "Gamma"), sleep_study(), "lme4")))
  expect_true(is.na(tv(d_g, "conditional_dispersion")$statistic))
  # known processes. A correct model: ratio below 1 (predicted random effects absorb variation), never flagged;
  # overdispersed counts fitted as Poisson: ratio far above 1; the right family is back in the correct band
  ok <- vapply(21:25, function(s) { st <- gen(s, "pois"); d <- diag_of(fit_of(st, "poisson")); unlist(tv(d, "conditional_dispersion")[c("statistic", "p.value")]) }, c(0, 0))
  expect_true(all(ok["statistic", ] > 0.6 & ok["statistic", ] < 1.1)); expect_true(all(ok["p.value", ] > 0.05))
  bad <- tv(d_nb_p, "conditional_dispersion"); good <- tv(d_nb_n, "conditional_dispersion")
  expect_gt(bad$statistic, 2); expect_lt(bad$p.value, 1e-10)
  expect_lt(good$statistic, 1.15); expect_gt(good$p.value, 0.05)
  expect_gt(bad$statistic / good$statistic, 3)                                          # the contrast that matters
  # it is sharper than the simulation check on the same fit
  expect_lt(bad$p.value, tv(d_nb_p, "dispersion")$p.value)
  # both engines give the same ratio
  e <- tv(diag_of(fit_of(st_pois, "poisson", "glmmTMB")), "conditional_dispersion")
  expect_equal(e$statistic, t$statistic, tolerance = 1e-3)
})

test_that("a correct model passes, a misspecified one is flagged", {
  # correct models over several seeds: no check below 0.001
  pv <- unlist(lapply(21:25, function(s) { st <- gen(s, "pois"); d <- diag_of(fit_of(st, "poisson")); d$tests$p.value[c(1, 3, 4)] }))
  expect_gt(min(pv), 0.001)
  expect_gt(min(d_pois$tests$p.value, na.rm = TRUE), 0.01)
  pb <- unlist(lapply(31:35, function(s) { st <- gen(s, "binary"); d <- diag_of(fit_of(st, "binomial")); d$tests$p.value[1:3] }))
  expect_gt(min(pb), 0.001)                                                            # binary: randomised ties keep the residuals uniform
  expect_gt(tv(d_bin, "uniformity")$p.value, 0.01)
  # overdispersed counts fitted as Poisson: dispersion and outliers flagged; the right family passes
  expect_gt(tv(d_nb_p, "dispersion")$statistic, 1.5); expect_lt(tv(d_nb_p, "dispersion")$p.value, 0.05)
  expect_lte(tv(d_nb_p, "uniformity")$p.value, 1 / 251); expect_lt(tv(d_nb_p, "zeros")$p.value, 0.01)
  expect_gt(tv(d_nb_n, "dispersion")$p.value, 0.01); expect_gt(tv(d_nb_n, "uniformity")$p.value, 0.01)
  expect_lt(abs(log(tv(d_nb_n, "dispersion")$statistic)), abs(log(tv(d_nb_p, "dispersion")$statistic)))
  # zero-inflated counts fitted as Poisson: too many zeros
  zz <- tv(d_zip, "zeros"); expect_lt(zz$statistic, 10); expect_gt(zz$statistic, 1.3); expect_lt(zz$p.value, 0.01)
  # a quadratic effect fitted as linear: calibration and binned residuals show it
  cal <- d_bq$calibration; expect_gt(max(abs(cal$observed - cal$predicted)), 0.1)
  expect_gt(sum(d_bq$binned$outside), 0L); expect_equal(sum(d_bin$binned$outside), 0L)
})

test_that("calibration, binned residuals and quantile bins by hand", {
  S <- lmmlab:::.simulate_matrix(f_bin, 250L); y <- f_bin$frame$observed; m <- rowMeans(S)
  b <- ceiling(rank(m, ties.method = "first") * 10 / length(m))
  cal <- d_bin$calibration
  expect_equal(cal$n, as.integer(table(b))); expect_equal(cal$predicted, as.numeric(tapply(m, b, mean)))
  expect_equal(cal$observed, as.numeric(tapply(y, b, mean)))
  expect_true(all(diff(cal$predicted) >= 0)); expect_true(all(cal$lower <= cal$observed & cal$observed <= cal$upper))
  i <- b == 1; z <- 1.96; n1 <- sum(i); x1 <- sum(y[i]); p1 <- x1 / n1; dd <- 1 + z^2 / n1
  expect_equal(cal$lower[1L], (p1 + z^2 / (2 * n1)) / dd - z * sqrt(p1 * (1 - p1) / n1 + z^2 / (4 * n1^2)) / dd, tolerance = 1e-10)   # Wilson
  bn <- d_bin$binned; k <- max(2L, min(50L, floor(sqrt(length(y))))); bb <- ceiling(rank(m, ties.method = "first") * k / length(m))
  j <- bb == 1; pj <- mean(m[j])
  expect_equal(bn$residual[1L], mean(y[j] - m[j]), tolerance = 1e-10); expect_equal(bn$bound[1L], 2 * sqrt(pj * (1 - pj) / sum(j)), tolerance = 1e-10)
  expect_equal(bn$outside, abs(bn$residual) > bn$bound)
  qb <- d_bin$qbins; u <- d_bin$residuals$quantile
  expect_equal(qb$q50[1L], stats::median(u[b == 1])); expect_equal(qb$n, as.integer(table(b)))
  # continuous responses: normal-approximation interval
  d_g <- diag_of(quiet(lmm_fit(lmm_spec(sleep_study(), family = "Gamma"), sleep_study(), "lme4")))
  expect_equal(nrow(d_g$calibration), 10L); expect_null(d_g$binned)
  expect_true(all(d_g$calibration$upper > d_g$calibration$lower))
})

test_that("engines agree on the simulation-based diagnostics", {
  st <- st_bin
  a <- d_bin; b <- diag_of(fit_of(st, "binomial", "glmmTMB"))
  expect_equal(a$calibration$predicted, b$calibration$predicted, tolerance = 0.06)
  expect_equal(a$calibration$observed, b$calibration$observed, tolerance = 0.2)
  expect_lt(abs(a$tests$statistic[1L] - b$tests$statistic[1L]), 0.12)
  expect_lt(abs(a$tests$statistic[3L] - b$tests$statistic[3L]), 0.25)
  ap <- d_pois; bp <- diag_of(fit_of(st_pois, "poisson", "glmmTMB"))
  expect_lt(abs(ap$tests$statistic[3L] - bp$tests$statistic[3L]), 0.4)
  expect_equal(ap$residuals$pred_pop, bp$residuals$pred_pop, tolerance = 0.08)
  # estimated random effects reproduce the subject means; new ones do not, in both engines
  sub_cor <- function(f, re) {
    S <- lmmlab:::.simulate_matrix(f, 120L, re)
    stats::cor(tapply(rowMeans(S), f$frame$subject, mean), tapply(f$frame$observed, f$frame$subject, mean))
  }
  fl <- fit_of(st_bin, "binomial", "lme4")
  expect_gt(sub_cor(fl, "fitted"), 0.8); expect_lt(abs(sub_cor(fl, "new")), 0.4)
  fb0 <- fit_of(st_bin, "binomial", "glmmTMB")
  expect_lt(abs(sub_cor(fb0, "new")), 0.4)
  expect_error(lmmlab:::.simulate_matrix(fb0, 50L, "fitted"), "cannot simulate conditionally", class = "lmmlab_not_available")
  expect_error(lmm_diagnose(fb0, re = "fitted"), class = "lmmlab_not_available")
  expect_equal(lmm_diagnose(fl, re = "fitted", influence = "no", nsim = 60L)$sim$re, "fitted")
  # binomial simulations from glmmTMB come as (successes, failures) pairs: mean must follow the fitted probabilities
  fb <- fit_of(st_bin, "binomial", "glmmTMB"); Sb <- lmmlab:::.simulate_matrix(fb, 100L)
  expect_true(all(Sb %in% c(0, 1)))
  expect_equal(unname(tapply(rowMeans(Sb), fb$frame$time, mean)), unname(tapply(fb$frame$fitted, fb$frame$time, mean)), tolerance = 0.12)
  expect_gt(diff(range(tapply(rowMeans(Sb), fb$frame$time, mean))), 0.2)
  expect_error(lmm_diagnose(f_pois, nsim = 10L), class = "lmmlab_bad_arg")
  expect_error(lmm_diagnose(f_pois, re = "other"))
})

test_that("shared parts: boundary, observations, random effects, influence", {
  b <- d_pois$boundary; expect_true(any(grepl("sd\\(\\(Intercept\\)\\)", b$component))); expect_false(any(grepl("residual", b$component)))
  gm <- diag_of(quiet(lmm_fit(lmm_spec(sleep_study(), family = "Gamma"), sleep_study(), "lme4")))
  expect_true("dispersion parameter (sigma)" %in% gm$boundary$component)
  expect_equal(nrow(d_pois$ranef), 40L); expect_equal(d_pois$missing$by_point$n_obs, rep(40L, 6L))
  # dense continuous time is summarised in ten intervals
  cs <- count_study(); fc <- quiet(lmm_fit(lmm_spec(cs, family = "poisson", fixed = ~ YEAR + HEIGHT), cs, "lme4"))
  dc <- quiet(lmm_diagnose(fc, cs, influence = "no")); expect_lte(nrow(dc$missing$by_point), 10L); expect_equal(sum(dc$missing$by_point$n_obs), 403L)
  # influence: refits go through the ladder; default cap for non-Gaussian models is lower
  d_inf <- quiet(lmm_diagnose(f_bin, st_bin, influence = "yes"))
  expect_equal(nrow(d_inf$influence), 40L); expect_true(all(d_inf$influence$cook_beta >= 0, na.rm = TRUE))
  expect_equal(is.na(d_inf$influence$cook_beta), !(d_inf$influence$status %in% c("ok", "warning", "singular")))
  expect_identical(quiet(lmm_diagnose(f_bin, st_bin, influence = "yes"))$influence, d_inf$influence)
  big <- gen(41, "pois", n = 70L)
  expect_null(quiet(lmm_diagnose(fit_of(big, "poisson"), big))$influence)             # auto: 70 subjects > 60: skipped, not failed
  expect_error(lmm_diagnose(fit_of(big, "poisson"), big, influence = "yes"), class = "lmmlab_plan_cap")
  expect_s3_class(quiet(lmm_diagnose(fit_of(big, "poisson"), big, influence = "yes", max_subjects = 80L)), "lmm_diagnosis") -> z
})

test_that("axis labels name the variables of the model", {
  lab <- function(d, nm) { p <- lmm_plot(d, nm); c(x = p$labels$x, y = p$labels$y) }
  expect_equal(lab(d_pois, "profiles"), c(x = "t", y = "y")); expect_equal(lab(d_pois, "q_visit")[["x"]], "t")
  qv <- lmm_plot(d_pois, "q_visit"); expect_equal(unname(vapply(qv$layers, function(l) class(l$geom)[1L], "")), c("GeomHline", "GeomBoxplot", "GeomPoint", "GeomPoint"))
  b1 <- ggplot2::ggplot_build(qv)
  expect_equal(nrow(b1$data[[3]]), nrow(d_pois$residuals)); expect_equal(b1$data[[3]]$x, ggplot2::ggplot_build(lmm_plot(d_pois, "q_visit"))$data[[3]]$x)
  expect_equal(b1$data[[4]]$y, as.numeric(tapply(d_pois$residuals$quantile, lmmlab:::.time_key(d_pois$residuals), mean)), tolerance = 1e-12)
  g <- quiet(lmm_diagnose(quiet(lmm_fit(lmm_spec(sleep_study()), sleep_study(), "lme4")), influence = "no"))
  expect_equal(lab(g, "profiles"), c(x = "Days", y = "Reaction")); expect_equal(lab(g, "resid_visit")[["x"]], "Days")
  expect_equal(lab(g, "obs_pred"), c(x = "Fitted Reaction", y = "Observed Reaction"))
  fv <- fev_study(); dv <- quiet(lmm_diagnose(quiet(lmm_fit(lmm_spec(fv, resid = "CS"), fv, "mmrm")), influence = "no"))
  expect_equal(lab(dv, "profiles"), c(x = "AVISIT", y = "FEV1")); expect_equal(lab(dv, "resid_visit")[["x"]], "AVISIT")
  expect_false(any(c("Time", "Response", "Visit") %in% c(lab(dv, "profiles"), lab(g, "profiles"))))
})

test_that("print reads the simulation checks", {
  o <- capture.output(print(d_pois))
  expect_true(any(grepl("Simulation-based residual checks \\(250 simulated data sets, new random effects, seed [0-9]+ from the specification hash\\)", o)))
  expect_true(any(grepl("uniformity", o))); expect_true(any(grepl("no check below 0.01", o)))
  expect_true(any(grepl("conditional_dispersion .*Pearson chi-square / residual df", o)))
  expect_true(any(grepl("conditional_dispersion .*only for count families", capture.output(print(d_bin)))))
  expect_true(any(grepl("^Calibration \\(10 bins", o))); expect_true(any(grepl("Quantile residuals: mean", o)))
  expect_false(any(grepl("Autocorrelation of decorrelated", o)))
  o2 <- capture.output(print(d_nb_p)); expect_true(any(grepl("p < 0.01: .*uniformity", o2)))
  expect_true(any(grepl("Binned residuals", capture.output(print(d_bin)))))
  expect_false(any(grepl("Binned residuals", o)))
  expect_true(any(grepl("poisson family, log link", o)))
})

test_that("plots of non-Gaussian diagnoses", {
  glmm_only <- c("q_qq", "q_hist", "q_fitted", "q_visit", "calibration", "binned", "dispersion", "zeros")
  reg <- lmmlab:::.diag_plots()
  expect_setequal(names(lmm_plots(d_pois)), c("q_qq", "q_hist", "q_fitted", "q_visit", "calibration", "dispersion", "zeros", "profiles", "blup_qq", "G_matrix"))
  expect_setequal(names(lmm_plots(d_bin)), c("q_qq", "q_hist", "q_fitted", "q_visit", "calibration", "binned", "dispersion", "profiles", "blup_qq", "G_matrix"))
  expect_error(lmm_plot(d_pois, "resid_fitted"), "not available for non-Gaussian models", class = "lmmlab_not_available")
  expect_error(lmm_plot(d_bin, "zeros"), class = "lmmlab_not_available"); expect_error(lmm_plot(d_pois, "binned"), class = "lmmlab_not_available")
  expect_error(lmm_plot(d_pois, "influence"), "influence was not run")
  expect_true(all(glmm_only %in% names(reg)) && all(vapply(reg[glmm_only], function(r) identical(r$kinds, "glmm"), NA)))
  b <- function(p, i = 1L) ggplot2::ggplot_build(p)$data[[i]]
  for (d in list(d_pois, d_bin, d_nb_p)) for (p in lmm_plots(d)) {
    expect_s3_class(p, "ggplot"); expect_silent(quiet(ggplot2::ggplot_build(p)))
    expect_match(p$labels$caption, "^lmmlab [0-9a-f]{8} \\| ")
  }
  P <- lmm_plots(d_bin)
  expect_equal(b(P$q_qq, 2L)$y, sort(d_bin$residuals$quantile)); expect_equal(b(P$q_qq, 2L)$x, stats::ppoints(nrow(d_bin$residuals)))
  expect_equal(b(P$calibration, 3L)$y, d_bin$calibration$observed); expect_equal(b(P$calibration, 3L)$x, d_bin$calibration$predicted)
  expect_equal(b(P$binned, 4L)$y, d_bin$binned$residual)
  expect_equal(b(P$q_fitted, 2L)$y, d_bin$residuals$quantile)
  expect_equal(length(unique(b(P$q_fitted, 3L)$group)), 3L)
  expect_equal(b(P$dispersion, 2L)$xintercept, d_bin$sim$dispersion$observed)
  expect_equal(b(lmm_plot(d_pois, "zeros"), 2L)$xintercept, d_pois$sim$zeros$observed)
  expect_equal(sum(b(P$q_hist, 1L)$count), nrow(d_bin$residuals))
  expect_equal(b(P$q_hist, 2L)$yintercept, 1)
  expect_identical(b(lmm_plot(d_bin, "q_qq"), 2L), b(P$q_qq, 2L))                     # deterministic
  expect_equal(nrow(P$profiles$data), nrow(d_bin$residuals)); expect_equal(nrow(P$G_matrix$data), 1L)
  # a plot says what it found
  expect_match(lmm_plot(d_nb_p, "dispersion")$labels$subtitle, "Dispersion ratio")
  flat <- function(p) gsub("\\s+", " ", p$labels$subtitle)                                 # the subtitle is wrapped over lines
  expect_match(flat(lmm_plot(d_nb_p, "dispersion")), "Conditional Pearson ratio [0-9.]+, p ")
  expect_false(grepl("Conditional Pearson", flat(lmm_plot(d_bin, "dispersion"))))
  expect_match(lmm_plot(d_pois, "q_qq")$labels$subtitle, "KS distance")
  expect_error(lmm_plot(d_pois, "q_qq") -> p1, NA)
})

test_that("no plot touches the edge of its image (text is not clipped)", {
  skip_if_not_installed("png")
  diags <- list(d_pois, d_bin, d_nb_p, d_bq)
  for (d in diags) for (nm in names(lmm_plots(d))) {
    f <- tempfile(fileext = ".png"); quiet(ggplot2::ggsave(f, lmm_plot(d, nm), width = 7.5, height = 4.8, dpi = 90))
    im <- png::readPNG(f); g <- if (length(dim(im)) == 3L) im[, , 1L] else im; h <- nrow(g); w <- ncol(g)
    edge <- c(g[, 1:2], g[, (w - 1L):w], g[1:2, ], g[(h - 1L):h, ])
    expect_false(any(edge < 0.78), info = paste(d$fit$family, nm))
    unlink(f)
  }
})

test_that("snapshots of the key GLMM plots", {
  skip_if_not_installed("vdiffr"); skip_if(identical(Sys.getenv("LMMLAB_SKIP_SNAPSHOTS"), "1"))
  vdiffr::expect_doppelganger("glmm-q-qq", lmm_plot(d_pois, "q_qq"))
  vdiffr::expect_doppelganger("glmm-q-fitted", lmm_plot(d_bin, "q_fitted"))
  vdiffr::expect_doppelganger("glmm-calibration", lmm_plot(d_bin, "calibration"))
  vdiffr::expect_doppelganger("glmm-binned", lmm_plot(d_bq, "binned"))
  vdiffr::expect_doppelganger("glmm-dispersion", lmm_plot(d_nb_p, "dispersion"))
  vdiffr::expect_doppelganger("glmm-zeros", lmm_plot(d_zip, "zeros"))
})
