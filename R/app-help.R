# Help texts of the app ---------------------------------------------------------------------
# inst/app/help/structures.md holds one block per covariance structure, random-effects structure
# and model space. A block starts with `## <kind>:<id>`, continues with `key: value` lines and ends
# with one free paragraph. Parsing is plain data handling, so the texts can be tested against the
# registry without Shiny.

.help_keys <- c("title", "short", "formula", "params", "npar", "use", "watch")

.parse_help <- function(lines) {
  lines <- lines[!grepl("^# ", lines)]
  at <- grep("^## ", lines)
  if (!length(at)) return(list())
  end <- c(at[-1L] - 1L, length(lines))
  out <- lapply(seq_along(at), function(i) {
    id <- sub("^## +", "", lines[at[i]])
    body <- if (end[i] > at[i]) lines[(at[i] + 1L):end[i]] else character()
    key <- grepl(paste0("^(", paste(.help_keys, collapse = "|"), "): "), body)
    kv <- body[key]
    h <- stats::setNames(as.list(sub("^[a-z]+: +", "", kv)), sub(": .*$", "", kv))
    txt <- trimws(body[!key])
    h$body <- paste(txt[nzchar(txt)], collapse = " ")
    h$id <- id
    h
  })
  stats::setNames(out, vapply(out, function(h) h$id, ""))
}

.app_help_all <- function() {
  f <- system.file("app", "help", "structures.md", package = "lmmlab")
  if (!nzchar(f)) .abort("The help texts of the app are missing from the installation.", "lmmlab_bad_install")
  .parse_help(readLines(f, warn = FALSE, encoding = "UTF-8"))
}

# One help entry; `kind` is "cov", "ranef" or "space"
.app_help <- function(kind, id) {
  h <- .app_help_all()[[paste0(kind, ":", id)]]
  if (is.null(h)) .abort(paste0("No help text for ", kind, ":", id, "."), "lmmlab_bad_arg")
  h
}

# Number of parameters as written in the help text, evaluated for p visits
.help_npar <- function(h, p) eval(parse(text = h$npar), list(p = p))

# How to read each diagnostic plot. The wording follows the subtitle of the plot itself.
.plot_notes <- c(
  resid_fitted = "Marginal residuals (observed minus the population-level fit) and, when the model has random effects, conditional residuals. Under a correct mean model the smooth stays flat near zero. A curve points to a missing term such as a nonlinear time effect or an interaction; a funnel points to a variance that changes with the level.",
  qq = "The residuals are decorrelated with the covariance matrix of the model, so under a correct mean and covariance model they are independent standard normal values. Points on the line mean a good fit; heavy tails or an S shape mean outliers or skewness.",
  hist = "The same decorrelated residuals as a histogram, with the standard normal density as a curve. It shows skewness and heavy tails directly.",
  resid_visit = "Marginal residuals divided by the model standard deviation of their observation, shown by visit, every point being one observation and the diamond the mean of the visit. Under a correct variance model every visit has a median and a mean near zero and a spread near one. Individual points show what a box hides: a few extreme subjects, or two clusters at one visit. A visit with a clearly wider spread means that the variances are modelled too rigidly; try a heterogeneous structure.",
  variogram = "Half the mean squared difference of two residuals of one subject, against the time between them, with the value implied by the model over the same pairs. Points that leave the model curve show that the correlation pattern does not fit.",
  acf = "Pooled within-subject correlation of the decorrelated residuals by lag. With a correct covariance model all lags stay inside the dashed approximate 95% bounds. A bar outside them at lag 1 suggests remaining serial correlation.",
  obs_pred = "Observed values against the population-level fit (random effects at zero). The points should scatter around the diagonal; a systematic bend means that the mean model misses a pattern.",
  cov_heatmap = "Covariance between visits: the model matrix next to the empirical one (mean product of marginal residuals). The structure fits when the patterns agree. Each cell also gives n, the number of subjects with both visits; pale cells rest on fewer than 30% of the largest count and deserve less trust. The empirical matrix is estimated pair by pair, so with incomplete data it need not be positive definite; the plot then says so, because a comparison with a matrix that cannot be a covariance matrix is only indicative.",
  cor_heatmap = "The same comparison on the correlation scale, which removes the effect of different variances and shows the pattern of the correlation alone. The counts and the pale cells are the same as in the covariance plot, and a warning appears when the empirical matrix is not positive definite (smallest eigenvalue below zero).",
  cov_diff = "Empirical minus model covariance on a colour scale of its own. Look for a pattern, such as a band along the diagonal, rather than for single cells. The subtitle gives the largest difference as a share of the largest model covariance.",
  matrices = "Covariance matrices implied by the model for one subject: the residual part and the total matrix. They show what the chosen structure means for this subject's visits.",
  q_qq = "Quantile residuals are uniform on (0, 1) under a correct model. Points on the diagonal mean a good fit; an S shape means a wrong distribution or variance, a shift means a wrong mean.",
  q_hist = "The quantile residuals as a histogram. A correct model gives a flat histogram at density 1; a U shape means too little spread in the model, a hump means too much.",
  q_fitted = "Quantile residuals against the predicted mean. The orange quartiles should follow the dashed expected quartiles (0.25, 0.5, 0.75); a drift shows a wrong mean or variance function.",
  q_visit = "Quantile residuals by visit. Under a correct model the median is 0.5 and the quartiles are 0.25 and 0.75 at every visit; a visit that departs from this has a mean or variance problem at that time.",
  calibration = "Observed mean against the simulated mean of the model in ten equal-count bins, with 95% intervals of the observed mean. Bins that fall off the diagonal show where the mean is predicted badly.",
  binned = "Mean of observed minus predicted probability by bin. About 95% of the bins should lie within the dashed two-standard-error lines; many bins outside show a poor mean model.",
  dispersion = "The simulated distribution of the sum of squared standardised deviations, with the observed value in orange. For counts the conditional Pearson ratio is shown too: it is sharper for overdispersion, one-sided, and below 1 for a correct model.",
  zeros = "The number of zeros in simulated data sets against the observed number. Too many observed zeros point to a zero-inflated process or to missing overdispersion.",
  profiles = "Individual profiles of the observed values with the model mean. It shows whether subjects differ in level or slope beyond what the model allows.",
  blup_qq = "Predicted random effects against the normal distribution. The model assumes normal random effects; strong departures, especially of single subjects, deserve a look.",
  blup_pairs = "Predicted random effects of each subject plotted against each other. A tilt shows correlation between intercept and slope; isolated points are subjects with unusual trajectories.",
  G_matrix = "The estimated covariance matrix of the random effects (G): variances on the diagonal and covariances off it. A correlation near plus or minus one means that the model is close to singular and can be simplified.",
  influence = "Cook's distance from leaving one subject out and refitting. Subjects above the dashed line (4 divided by the number of subjects) change the fixed effects noticeably."
)
