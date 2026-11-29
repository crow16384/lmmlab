# Atlas of diagnostics: scenarios, numbers and texts -------------------------------------------------------------
# A scenario is a simulated study with one known flaw (or none), the fit that suffers from it and its diagnosis. The
# atlas draws the plots of the package from these objects, so what the reader sees is what the package draws for
# real data. Scenarios are built on demand, cached for the session and fully determined by their seed.

.atlas_env <- new.env(parent = emptyenv())

# Gaussian scenarios --------------------------------------------------------------------------------------
.gauss_scn <- function(seed, time, spec, engine, influence = "no", ...) {
  force(seed); a <- list(...)
  function() {
    df <- do.call(.sim_gauss, c(list(seed), a))
    st <- .sim_study(df, time)
    .sim_diagnose(st, spec(st), engine, influence = influence)
  }
}

# A non-Gaussian scenario: data from `.sim_glmm()`, a generalized model fitted with `family` and `engine`
.glmm_scn <- function(seed, kind, family, engine = "lme4", ...) {
  force(seed); force(kind); force(family); force(engine); a <- list(...)
  function() {
    st <- .sim_study_glmm(do.call(.sim_glmm, c(list(seed, kind), a)))
    .sim_diagnose(st, lmm_spec(st, family = family), engine)
  }
}

.dscenarios <- function() {
  ri <- function(st) lmm_spec(st, ranef = "RI")
  list(
    lin_ok = list(title = "Straight trends, random intercept, normal residuals; fitted with a random intercept",
                  build = .gauss_scn(105, "continuous", ri, "nlme", n = 60, sd = 1.5, sd_b = c(2, 0))),
    curve = list(title = "The true trend bends; fitted with a straight line in time",
                 build = .gauss_scn(104, "continuous", ri, "nlme", n = 60, sd = 1.5, sd_b = c(2, 0),
                                    mean = function(t, arm) 10 + 3.2 * t - 0.62 * t^2 + 0.5 * arm * t)),
    het = list(title = "The residual spread grows from visit to visit; fitted with one common variance (compound symmetry)",
               build = .gauss_scn(103, "visit", function(st) lmm_spec(st, resid = "CS"), "mmrm", n = 60,
                                  sd = c(1, 1.6, 2.4, 3.4, 4.6), rho = 0.3, sd_b = c(0.01, 0))),
    slope = list(title = "Subjects differ in their slopes; fitted with a random intercept only",
                 build = .gauss_scn(108, "continuous", ri, "nlme", n = 60, sd = 1.2, sd_b = c(2, 1.1))),
    heavy = list(title = "Residuals with heavy tails (t distribution, 3 degrees of freedom); fitted as if normal",
                 build = .gauss_scn(106, "continuous", ri, "nlme", n = 80, sd = 1.5, sd_b = c(2, 0), noise = "t3")),
    skew = list(title = "Right-skewed residuals (log-normal); fitted as if normal",
                build = .gauss_scn(107, "continuous", ri, "nlme", n = 80, sd = 1.5, sd_b = c(2, 0), noise = "skew")),
    ar1_ok = list(title = "Correlation that fades with the distance between visits (AR1); fitted with an AR1 structure",
                  build = .gauss_scn(206, "visit", function(st) lmm_spec(st, resid = "AR1"), "mmrm", n = 150, times = 0:5, sd = 2, rho = 0.7, sd_b = c(0, 0))),
    cs_for_ar1 = list(title = "Correlation that fades with the distance between visits; fitted with one common correlation (compound symmetry)",
                      build = .gauss_scn(202, "visit", function(st) lmm_spec(st, resid = "CS"), "mmrm", n = 150, times = 0:5, sd = 2, rho = 0.85, sd_b = c(0, 0))),
    ar1_for_cs = list(title = "One common correlation between all visits; fitted with a correlation that fades with the distance (AR1)",
                      build = .gauss_scn(203, "visit", function(st) lmm_spec(st, resid = "AR1"), "mmrm", n = 150, times = 0:5, sd = 2, rho = 0.5, sd_b = c(0, 0), lag_cor = "cs")),
    spacing = list(title = "Visits at times 0, 1, 2, 4 and 8, correlation fading with the time between them; fitted with AR1, which counts visits, not time",
                   build = .gauss_scn(204, "visit", function(st) lmm_spec(st, resid = "AR1"), "mmrm", n = 150, times = c(0, 1, 2, 4, 8), sd = 2, rho = 0.8, sd_b = c(0, 0), cor_time = TRUE)),
    sparse = list(title = "Only 40 subjects, half of them dropping out early, so that some pairs of visits are seen in a handful of subjects; fitted with AR1",
                  build = .gauss_scn(301, "visit", function(st) lmm_spec(st, resid = "AR1"), "mmrm", n = 40, times = 0:6, sd = 2, rho = 0.6, sd_b = c(0, 0), dropout = 0.5)),
    ar1_ri = list(title = "A random intercept plus residuals whose correlation fades with the distance; fitted as such",
                  build = .gauss_scn(207, "visit", function(st) lmm_spec(st, ranef = "RI", resid = "AR1"), "nlme", n = 60, times = 0:5, sd = 1.5, rho = 0.6, sd_b = c(1.5, 0))),
    slope_ok = list(title = "Subjects differ in intercept and slope; fitted with a random intercept and a random slope",
                    build = .gauss_scn(208, "continuous", function(st) lmm_spec(st, ranef = "RI_SLOPE_UN"), "nlme", n = 60, sd = 1.2, sd_b = c(2, 1.1))),
    subj_out = list(title = "One subject lies far above all the others over the whole study; fitted with a random intercept",
                    build = .gauss_scn(401, "continuous", ri, "nlme", influence = "yes", n = 60, sd = 1.5, sd_b = c(2, 0), shift = list(subject = 12, by = 14))),
    subj_out_sl = list(title = "One subject lies far above all the others over the whole study; fitted with a random intercept and a random slope",
                       build = .gauss_scn(409, "continuous", function(st) lmm_spec(st, ranef = "RI_SLOPE_UN"), "nlme", n = 60, sd = 1.2, sd_b = c(2, 1.1), shift = list(subject = 12, by = 14))),
    infl_ok = list(title = "Straight trends, random intercept, normal residuals; influence from leaving each subject out in turn",
                   build = .gauss_scn(406, "continuous", ri, "nlme", influence = "yes", n = 60, sd = 1.5, sd_b = c(2, 0))),
    infl_group = list(title = "Four subjects lie far above the others over the whole study; fitted with a random intercept",
                      build = .gauss_scn(406, "continuous", ri, "nlme", influence = "yes", n = 60, sd = 1.5, sd_b = c(2, 0), shift = list(subject = c(2, 4, 6, 8), by = 14))),
    q_ok = list(title = "Counts from a Poisson model with a random intercept; fitted with a Poisson model",
                build = .glmm_scn(501, "pois", "poisson")),
    q_over = list(title = "Overdispersed counts (negative binomial); fitted with a Poisson model",
                  build = .glmm_scn(502, "nb", "poisson", n = 80L)),
    q_zero = list(title = "A third of the counts are structural zeros; fitted with a Poisson model",
                  build = .glmm_scn(503, "zip", "poisson")),
    q_under = list(title = "Counts that vary less than a Poisson model allows (binomial with 5 trials); fitted with a Poisson model",
                   build = .glmm_scn(504, "under", "poisson", n = 100L)),
    q_arch = list(title = "The log-mean of the counts rises and falls in time; fitted with a straight line in time",
                  build = .glmm_scn(505, "arch", "poisson")),
    cal_arch = list(title = "The log-mean of the counts rises and falls in time (150 subjects); fitted with a straight line in time",
                    build = .glmm_scn(505, "arch", "poisson", n = 150L)),
    b_ok = list(title = "Binary responses, a logistic trend in time and a random intercept; fitted with a logistic model",
                build = .glmm_scn(601, "bin", "binomial", n = 120L)),
    b_jump = list(title = "The probability jumps at the last visit; fitted with a straight line in time on the logit scale",
                  build = .glmm_scn(701, "bin_jump", "binomial", n = 120L)),
    b_arch = list(title = "The logit of the probability rises and falls in time; fitted with a straight line in time",
                  build = .glmm_scn(702, "bin_arch", "binomial", n = 120L)),
    re_heavy = list(title = "The subject intercepts have heavy tails (t distribution, 3 degrees of freedom); fitted as if normal",
                    build = .gauss_scn(402, "continuous", ri, "nlme", n = 80, sd = 1.5, sd_b = c(2.5, 0), re_noise = "t3")),
    re_mix = list(title = "Two kinds of subjects: 40% start about 6 units higher for a reason that is not in the model; fitted with one random intercept",
                  build = .gauss_scn(403, "continuous", ri, "nlme", n = 80, sd = 1.2, sd_b = c(1, 0), re_mix = list(frac = 0.4, by = 6))),
    re_corr = list(title = "Subjects who start higher also rise faster (true correlation 0.7); fitted with an unstructured intercept-slope matrix",
                   build = .gauss_scn(404, "continuous", function(st) lmm_spec(st, ranef = "RI_SLOPE_UN"), "nlme", n = 80, sd = 1.2, sd_b = c(2, 1.1), corr_b = 0.7)),
    re_flat = list(title = "Subjects hardly differ in their slopes (SD 0.1); fitted with a random slope anyway",
                   build = .gauss_scn(405, "continuous", function(st) lmm_spec(st, ranef = "RI_SLOPE_UN"), "nlme", n = 40, sd = 1.5, sd_b = c(2, 0.1))),
    spike = list(title = "One recorded value is far too high (a recording error); fitted as if all values were reliable",
                 build = .gauss_scn(109, "continuous", ri, "nlme", n = 60, sd = 1.5, sd_b = c(2, 0),
                                    spike = list(subject = 7, time = 2, by = 9)))
  )
}

.dsc_get <- function(id) {
  if (!is.null(.atlas_env[[id]])) return(.atlas_env[[id]])
  sc <- .dscenarios()[[id]]
  if (is.null(sc)) .abort(paste0("Unknown scenario `", id, "`."), "lmmlab_bad_arg")
  x <- sc$build(); x$id <- id; x$title <- sc$title
  assign(id, x, envir = .atlas_env)
  x
}

# Numbers that go with an example -------------------------------------------------------------------------
# Every number is computed from the diagnosis of the scenario, so the sentence under a plot is as true as the plot.
.dsc_metrics <- function(x) {
  d <- x$diag; r <- d$residuals
  if (identical(d$kind, "glmm")) return(.dsc_metrics_q(d))
  k <- .time_key(r)
  sdp <- tapply(r$pearson, k, stats::sd)
  z <- r$cholesky; z <- z[is.finite(z)]; m <- mean(z); s <- stats::sd(z)
  fit <- r$fitted; q <- stats::lm(r$marginal ~ fit + I(fit^2))
  cp <- summary(q)$coefficients["I(fit^2)", 4L]
  vm <- tapply(r$pearson, k, mean)
  mx <- which.max(abs(z))
  a <- d$acf; vg <- d$variogram; cc <- d$cov_compare
  w2 <- list()
  if (nrow(a)) w2 <- list(acf1 = a$acf[1L], acf1_bound = a$bound[1L], acf_out = sum(abs(a$acf) > a$bound, na.rm = TRUE), acf_n = nrow(a))
  if (nrow(vg)) w2$vg_end <- vg$empirical[nrow(vg)] / vg$model[nrow(vg)]
  if (nrow(vg)) w2$vg_start <- vg$empirical[1L] / vg$model[1L]
  if (!is.null(cc)) {
    ce <- stats::cov2cor(ifelse(is.na(cc$empirical), 0, cc$empirical)); cm <- stats::cov2cor(cc$model); df <- abs(ce - cm); df[row(df) == col(df)] <- NA
    w <- which(df == max(df, na.rm = TRUE), arr.ind = TRUE)[1L, ]
    vr <- diag(cc$empirical) / diag(cc$model)
    w2 <- c(w2, list(rel_diff = cc$rel_diff, cor_gap = max(df, na.rm = TRUE), cor_gap_pair = paste(rownames(cc$model)[sort(w)], collapse = " and "),
                     var_lo = min(vr), var_hi = max(vr), min_eig = cc$pd$empirical$min_eig, n_min = cc$pd$n_min, n_max = cc$pd$n_max, n_low = sum(cc$pd$low) / 2))
  }
  m2 <- tryCatch(.subject_mats(d, NULL), error = function(e) NULL)
  if (!is.null(m2)) { V <- m2$z$V; k <- nrow(V); w2$v_cor_ends <- stats::cov2cor(V)[1L, k]; w2$v_var_ratio <- V[k, k] / V[1L, 1L]; w2$v_subject <- m2$subject }
  w3 <- .dsc_metrics3(d, r, .time_key(r))
  c(w2, w3, list(sd_ratio = unname(sdp[length(sdp)] / sdp[1L]), skew = mean(((z - m) / s)^3), ex_kurt = mean(((z - m) / s)^4) - 3,
       curv_p = cp, max_mean = unname(vm[which.max(abs(vm))]), top_z = z[mx], top_subject = as.character(r$subject[is.finite(r$cholesky)][mx]),
       sd_first = unname(sdp[1L]), sd_last = unname(sdp[length(sdp)])))
}

.fmt_p_text <- function(p) if (p < 1e-4) "below 0.0001" else sprintf("%.4f", p)

.metric_text <- function(key, m) {
  switch(key,
    sd_ratio = sprintf("The spread of the standardised residuals at the last visit is %.1f times that at the first (1 means equal spread).", m$sd_ratio),
    skew = sprintf("Skewness of the decorrelated residuals: %.2f (0 for a symmetric distribution).", m$skew),
    ex_kurt = sprintf("Excess kurtosis of the decorrelated residuals: %.2f (0 for a normal distribution; positive values mean heavier tails).", m$ex_kurt),
    curv_p = sprintf("Adding the square of the fitted values to the residuals gives p %s (a small p-value means that the residuals bend).",
                     if (m$curv_p < 1e-4) "below 0.0001" else sprintf("= %.4f", m$curv_p)),
    max_mean = sprintf("The mean standardised residual at the visit with the largest mean is %.2f (0 for a correct mean).", m$max_mean),
    acf1 = sprintf("Autocorrelation at lag 1: %.2f (the dashed bounds are at +/-%.2f).", m$acf1, m$acf1_bound),
    acf_out = sprintf("%d of the %d lags %s outside the dashed bounds; with a correct model about one in twenty does by chance.", m$acf_out, m$acf_n, if (m$acf_out == 1L) "lies" else "lie"),
    vg_end = sprintf("At the longest lag the empirical semivariance is %.1f times the model value (1 means agreement).", m$vg_end),
    vg_start = sprintf("At the shortest lag the empirical semivariance is %.1f times the model value (1 means agreement).", m$vg_start),
    q_ks = sprintf("Kolmogorov-Smirnov distance of the quantile residuals from the uniform distribution: %.3f (%s).", m$q_ks,
                   if (m$q_ks_p < 1e-4) "p below 0.0001" else sprintf("p = %.3f", m$q_ks_p)),
    q_tails = sprintf("Share of the quantile residuals below 0.1: %.0f%%; above 0.9: %.0f%% (10%% each under a correct model).", 100 * m$q_low, 100 * m$q_high),
    q_mid = sprintf("Share of the quantile residuals between 0.4 and 0.6: %.0f%% (20%% under a correct model).", 100 * m$q_mid),
    q_iqr = sprintf("Share of the quantile residuals between the quartiles 0.25 and 0.75: %.0f%% (50%% under a correct model).", 100 * m$q_iqr),
    q_bins = sprintf("Quartiles of the quantile residuals in the lowest tenth of the predicted means: %.2f and %.2f; in the highest tenth: %.2f and %.2f (0.25 and 0.75 under a correct model).",
                     m$q_bin_lo[1L], m$q_bin_lo[2L], m$q_bin_hi[1L], m$q_bin_hi[2L]),
    q_visit = sprintf("The mean quantile residual by visit runs from %.2f (visit %s) to %.2f (visit %s); 0.5 under a correct model.", m$q_visit_lo, m$q_visit_lo_at, m$q_visit_hi, m$q_visit_hi_at),
    q_disp = sprintf("Dispersion ratio %.2f (1 for a correct model, above 1 for overdispersion), simulation %s.", m$q_disp,
                     if (m$q_disp_p < 1e-4) "p below 0.0001" else sprintf("p = %.3f", m$q_disp_p)),
    q_cal = sprintf("%d of the %d bins have an interval of the observed mean that does not contain the predicted mean; the largest gap between the observed and the predicted mean is %.2f.", m$cal_out, m$cal_n, m$cal_gap),
    q_binned = sprintf("%d of the %d bins lie outside the dashed lines (about one in twenty does by chance in a correct model).", m$bin_out, m$bin_n),
    q_cdisp = sprintf("Conditional dispersion ratio %.2f (1 for a correct model), %s.", m$cdisp, if (m$cdisp_p < 1e-4) "p below 0.0001" else sprintf("p = %.3f", m$cdisp_p)),
    q_zeros = sprintf("Observed zeros: %d; the average over the simulated data sets: %.0f (%s).", as.integer(m$z_obs), m$z_sim, if (m$z_p < 1e-4) "p below 0.0001" else sprintf("p = %.3f", m$z_p)),
    mean_gap = sprintf("The largest gap between an observed mean and the model mean at a visit is %.1f, which is %.0f%% of the residual SD (%.1f).", m$mean_gap, 100 * m$mean_gap / m$res_sd, m$res_sd),
    obs_spread = sprintf("The spread of the observed values at the last visit is %.1f times that at the first.", m$obs_spread),
    re_shape = sprintf("Predicted %s: skewness %.2f, excess kurtosis %.2f (both 0 for a normal distribution).", m$re_term, m$re_skew, m$re_exkurt),
    re_top = sprintf("The most extreme predicted %s lies %.1f standard deviations from the mean (subject %s); among %d normal values the largest is typically near %.1f.", m$re_term, abs(m$re_top_z), m$re_top_subject, m$re_n, stats::qnorm((1 + 0.5^(1 / m$re_n)) / 2)),
    re_cor = sprintf("Correlation of the predicted %s and %s: %.2f.", m$g_names[1L], m$g_names[2L], m$re_cor),
    g_sd = sprintf("Estimated standard deviation of %s: %.2f; of %s: %.2f.", m$g_names[1L], m$g_sd1, m$g_names[2L], m$g_sd2),
    g_cor = sprintf("Estimated correlation of %s and %s: %s.", m$g_names[1L], m$g_names[2L], if (is.na(m$g_cor)) "not defined (a variance is zero)" else sprintf("%.2f", m$g_cor)),
    infl_top = sprintf("The largest Cook's distance is %.2f (subject %s), %.1f times the dashed line at %.3f.", m$infl_top, m$infl_subject, m$infl_top / m$infl_thr, m$infl_thr),
    infl_n = sprintf("%d of %d subjects lie above the dashed line.", m$infl_n, m$infl_total),
    rel_diff = sprintf("The largest difference between the empirical and the model covariance is %.0f%% of the largest model covariance.", 100 * m$rel_diff),
    cor_gap = sprintf("The largest difference between the empirical and the model correlation is %.2f, between visits %s.", m$cor_gap, m$cor_gap_pair),
    var_range = sprintf("The empirical variance is %.1f to %.1f times the model variance, depending on the visit.", m$var_lo, m$var_hi),
    min_eig = sprintf("The smallest eigenvalue of the empirical correlation matrix is %.2f (it must be above zero for a matrix that can be a covariance matrix).", m$min_eig),
    n_range = sprintf("Between %d and %d subjects stand behind a pair of visits; %d pair(s) have fewer than 30%% of the largest count.", m$n_min, m$n_max, m$n_low),
    v_cor_ends = sprintf("In the matrix V of subject %s the correlation between the first and the last observation is %.2f.", m$v_subject, m$v_cor_ends),
    v_var_ratio = sprintf("In V the variance of the last observation is %.1f times that of the first.", m$v_var_ratio),
    top_z = sprintf("The largest decorrelated residual is %.1f standard deviations from zero (subject %s).", abs(m$top_z), m$top_subject),
    .abort(paste0("Unknown metric `", key, "`."), "lmmlab_bad_arg"))
}
# Non-Gaussian models: numbers read off the quantile residuals, which are uniform on (0, 1) under a correct model
.dsc_metrics_q <- function(d) {
  r <- d$residuals; u <- r$quantile; k <- .time_key(r); tt <- d$tests
  mv <- tapply(u, k, mean); b <- .bins(r$pred_pop, 10L); qs <- function(z) stats::quantile(z, c(0.25, 0.75), names = FALSE)
  lo <- qs(u[b == min(b)]); hi <- qs(u[b == max(b)])
  ca <- d$calibration; bi <- d$binned; zr <- d$sim$zeros
  list(cal_out = if (!is.null(ca)) sum(ca$predicted < ca$lower | ca$predicted > ca$upper) else NA_integer_, cal_n = if (!is.null(ca)) nrow(ca) else NA_integer_,
       cal_gap = if (!is.null(ca)) max(abs(ca$observed - ca$predicted)) else NA_real_,
       bin_out = if (!is.null(bi)) sum(bi$outside) else NA_integer_, bin_n = if (!is.null(bi)) nrow(bi) else NA_integer_,
       cdisp = tt$statistic[tt$test == "conditional_dispersion"], cdisp_p = tt$p.value[tt$test == "conditional_dispersion"],
       z_obs = if (!is.null(zr)) zr$observed else NA_real_, z_sim = if (!is.null(zr)) mean(zr$simulated) else NA_real_,
       z_p = if (any(tt$test == "zeros")) tt$p.value[tt$test == "zeros"] else NA_real_,
       q_ks = tt$statistic[tt$test == "uniformity"], q_ks_p = tt$p.value[tt$test == "uniformity"],
       q_low = mean(u < 0.1), q_high = mean(u > 0.9), q_mid = mean(u > 0.4 & u < 0.6), q_iqr = mean(u > 0.25 & u < 0.75),
       q_visit_lo = min(mv), q_visit_hi = max(mv), q_visit_lo_at = names(mv)[which.min(mv)], q_visit_hi_at = names(mv)[which.max(mv)],
       q_bin_lo = lo, q_bin_hi = hi, q_bin_n = length(unique(b)),
       q_disp = tt$statistic[tt$test == "dispersion"], q_disp_p = tt$p.value[tt$test == "dispersion"],
       q_zero = if (any(tt$test == "zeros")) tt$statistic[tt$test == "zeros"] else NA_real_)
}

# Subjects and random effects: profiles, predicted random effects, their matrix, influence
.dsc_metrics3 <- function(d, r, k) {
  w <- list()
  g <- if ("group" %in% names(r)) as.character(r$group) else "all"
  mm <- stats::aggregate(cbind(observed, fitted) ~ g + time, data = data.frame(g = g, time = r$time, observed = r$observed, fitted = r$fitted), FUN = mean)
  w$mean_gap <- max(abs(mm$observed - mm$fitted)); w$res_sd <- stats::sd(r$marginal, na.rm = TRUE)
  so <- tapply(r$observed, k, stats::sd); w$obs_spread <- unname(so[length(so)] / so[1L])
  b <- d$ranef; tm <- setdiff(names(b), "subject")
  if (length(tm)) {
    u <- b[[tm[1L]]]; z <- (u - mean(u)) / stats::sd(u); j <- which.max(abs(z))
    w$re_skew <- mean(z^3); w$re_exkurt <- mean(z^4) - 3; w$re_top_z <- z[j]; w$re_top_subject <- as.character(b$subject[j]); w$re_term <- tm[1L]; w$re_n <- length(u)
    if (length(tm) > 1L) w$re_cor <- stats::cor(b[[tm[1L]]], b[[tm[2L]]])
  }
  G <- d$fit$varcomp$G
  if (is.matrix(G) && nrow(G) > 1L) {
    w$g_names <- rownames(G)[1:2]; w$g_sd1 <- sqrt(G[1L, 1L]); w$g_sd2 <- sqrt(G[2L, 2L])
    w$g_cor <- if (G[2L, 2L] > 0) G[1L, 2L] / sqrt(G[1L, 1L] * G[2L, 2L]) else NA_real_
  }
  i <- d$influence
  if (is.data.frame(i) && nrow(i)) {
    j <- which.max(i$cook_beta); w$infl_top <- i$cook_beta[j]; w$infl_subject <- as.character(i$subject[j]); w$infl_thr <- 4 / nrow(i)
    w$infl_n <- sum(i$flag %in% TRUE); w$infl_total <- nrow(i)
  }
  w
}

.metric_keys <- c("q_cal", "q_binned", "q_cdisp", "q_zeros", "q_ks", "q_tails", "q_mid", "q_iqr", "q_bins", "q_visit", "q_disp", "mean_gap", "obs_spread", "re_shape", "re_top", "re_cor", "g_sd", "g_cor", "infl_top", "infl_n", "sd_ratio", "skew", "ex_kurt", "curv_p", "max_mean", "top_z", "acf1", "acf_out", "vg_end", "vg_start", "rel_diff", "cor_gap",
                  "var_range", "min_eig", "n_range", "v_cor_ends", "v_var_ratio")

# Texts: inst/app/help/diagnostics.md --------------------------------------------------------------------
# `## plot:<id>` opens a plot (fields title, checks, reading, cannot) and `### <pattern>` opens one of its patterns
# (fields title, scenario, see, cause, try, numbers). The pattern called `healthy` is the reference.

.atlas_keys <- c("title", "checks", "reading", "cannot", "wide", "scenario", "see", "cause", "try", "numbers")

.parse_atlas <- function(lines) {
  lines <- lines[!grepl("^# ", lines) & nzchar(trimws(lines))]
  out <- list(); plot <- NULL; pat <- NULL
  keyre <- paste0("^(", paste(.atlas_keys, collapse = "|"), "): +")
  for (l in lines) {
    if (grepl("^## ", l)) {
      plot <- sub("^## +plot: *", "", l); out[[plot]] <- list(id = plot, patterns = list()); pat <- NULL
    } else if (grepl("^### ", l)) {
      pat <- sub("^### +", "", l); out[[plot]]$patterns[[pat]] <- list(id = pat)
    } else if (grepl(keyre, l)) {
      k <- sub(": .*$", "", l); v <- sub(keyre, "", l)
      if (is.null(pat)) out[[plot]][[k]] <- v else out[[plot]]$patterns[[pat]][[k]] <- v
    } else stop("Unparsable line in diagnostics.md: ", substr(l, 1L, 60L))
  }
  out
}

.atlas_diag_all <- function() {
  f <- system.file("app", "help", "diagnostics.md", package = "lmmlab")
  if (!nzchar(f)) .abort("The help texts of the app are missing from the installation.", "lmmlab_bad_install")
  .parse_atlas(readLines(f, warn = FALSE, encoding = "UTF-8"))
}

# One example: the plot of the scenario and the sentences with its numbers
.atlas_example <- function(plot, pattern) {
  tx <- .atlas_diag_all()[[plot]]$patterns[[pattern]]
  if (is.null(tx)) .abort(paste0("No pattern `", pattern, "` for plot `", plot, "`."), "lmmlab_bad_arg")
  x <- .dsc_get(tx$scenario)
  keys <- if (is.null(tx$numbers)) character() else trimws(strsplit(tx$numbers, ",")[[1L]])
  m <- .dsc_metrics(x)
  list(plot = lmm_plot(x$diag, plot), scenario = x$title, numbers = vapply(keys, .metric_text, "", m = m, USE.NAMES = FALSE), text = tx)
}
