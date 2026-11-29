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
  c(w2, list(sd_ratio = unname(sdp[length(sdp)] / sdp[1L]), skew = mean(((z - m) / s)^3), ex_kurt = mean(((z - m) / s)^4) - 3,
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
.metric_keys <- c("sd_ratio", "skew", "ex_kurt", "curv_p", "max_mean", "top_z", "acf1", "acf_out", "vg_end", "vg_start", "rel_diff", "cor_gap",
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
