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
  list(sd_ratio = unname(sdp[length(sdp)] / sdp[1L]), skew = mean(((z - m) / s)^3), ex_kurt = mean(((z - m) / s)^4) - 3,
       curv_p = cp, max_mean = unname(vm[which.max(abs(vm))]), top_z = z[mx], top_subject = as.character(r$subject[is.finite(r$cholesky)][mx]),
       sd_first = unname(sdp[1L]), sd_last = unname(sdp[length(sdp)]))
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
    top_z = sprintf("The largest decorrelated residual is %.1f standard deviations from zero (subject %s).", abs(m$top_z), m$top_subject),
    .abort(paste0("Unknown metric `", key, "`."), "lmmlab_bad_arg"))
}
.metric_keys <- c("sd_ratio", "skew", "ex_kurt", "curv_p", "max_mean", "top_z")

# Texts: inst/app/help/diagnostics.md --------------------------------------------------------------------
# `## plot:<id>` opens a plot (fields title, checks, reading, cannot) and `### <pattern>` opens one of its patterns
# (fields title, scenario, see, cause, try, numbers). The pattern called `healthy` is the reference.

.atlas_keys <- c("title", "checks", "reading", "cannot", "scenario", "see", "cause", "try", "numbers")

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
