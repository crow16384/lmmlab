# Repeated-sampling assessment of covariance recommendations.
# Run from the repository root after loading the development package:
#   devtools::load_all(); source("scripts/assess-recommendation.R")
# Optional environment variables: LMMLAB_REPS, LMMLAB_N, LMMLAB_SEED,
# and LMMLAB_OUTDIR.

if (!"package:lmmlab" %in% search()) library(lmmlab)
if (!requireNamespace("nlme", quietly = TRUE)) stop("Install nlme first.")

reps <- as.integer(Sys.getenv("LMMLAB_REPS", "100"))
n <- as.integer(Sys.getenv("LMMLAB_N", "220"))
seed <- as.integer(Sys.getenv("LMMLAB_SEED", "20261210"))
out_dir <- Sys.getenv("LMMLAB_OUTDIR", "project-docs")
if (is.na(reps) || reps < 1L || is.na(n) || n < 20L || n %% 2L != 0L || is.na(seed)) {
  stop("Use positive LMMLAB_REPS, even LMMLAB_N >= 20, and integer LMMLAB_SEED.")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

visits <- c(4, 8, 12, 24, 48)
benefit <- c(0.7, 1.5, 2.4, 2.9, 3.0)
visit_levels <- as.character(visits)

simulate_trial <- function(trial_seed, truth) {
  set.seed(trial_seed)
  one_subject <- function(id) {
    arm <- if (id <= n / 2) "Control" else "Active"
    baseline <- rnorm(1, 50, 7)
    day <- visits * 7 + sample(-9:9, length(visits), replace = TRUE)
    day_dev <- day - visits * 7
    time <- (day - 84) / 84
    if (truth == "AR1") {
      R <- 4 * 0.65^abs(outer(seq_along(visits), seq_along(visits), "-"))
    } else {
      R <- 4 * exp(-abs(outer(day, day, "-")) / 55)
    }
    error <- drop(t(chol(R)) %*% rnorm(length(visits)))
    visit_mean <- c(0.2, 0.5, 0.7, 0.9, 1.0)
    outcome <- visit_mean + 0.10 * (baseline - 50) + 0.045 * day_dev +
      (arm == "Active") * benefit + error
    if (truth == "SP_EXP") {
      intercept <- rnorm(1, sd = 1.4)
      slope <- 0.20 * intercept + rnorm(1, sd = 0.65)
      outcome <- outcome + intercept + slope * time
    }
    data.frame(id = id, arm, baseline, visit = visits, day, day_dev,
               outcome, observed = runif(length(visits)) > 0.08)
  }
  dat <- do.call(rbind, lapply(seq_len(n), one_subject))
  dat <- dat[dat$observed, , drop = FALSE]
  dat$id <- factor(dat$id)
  dat$arm <- factor(dat$arm, levels = c("Control", "Active"))
  dat$ARM <- dat$arm
  dat$VISIT <- factor(dat$visit, levels = visits)
  dat$ID <- dat$id
  dat$BASE <- dat$baseline
  dat$ADY <- dat$day
  dat$TIMEDEV <- dat$day_dev
  dat$Y <- dat$outcome
  dat
}

contrast_at_last_visit <- function(fit) {
  native <- fit$native
  beta <- stats::coef(native)
  V <- stats::vcov(native)
  newdata <- data.frame(
    ARM = factor(c("Control", "Active"), levels = c("Control", "Active")),
    VISIT = factor(rep(tail(visit_levels, 1L), 2L), levels = visit_levels),
    BASE = 50, TIMEDEV = 0
  )
  fixed <- stats::as.formula(fit$spec$fixed$formula)
  X <- stats::model.matrix(stats::delete.response(stats::terms(fixed)), newdata)
  L <- X[2L, names(beta), drop = TRUE] - X[1L, names(beta), drop = TRUE]
  estimate <- sum(L * beta)
  variance <- drop(t(L) %*% V[names(beta), names(beta), drop = FALSE] %*% L)
  se <- sqrt(variance)
  c(estimate = estimate, se = se,
    lower = estimate - stats::qnorm(0.975) * se,
    upper = estimate + stats::qnorm(0.975) * se)
}

one_trial <- function(truth, trial) {
  dat <- simulate_trial(seed + (match(truth, c("AR1", "SP_EXP")) - 1L) * 100000L + trial, truth)
  study <- lmm_roles(dat, response = "Y", subject = "ID", time_cat = "VISIT",
                     time_cont = "ADY")
  candidates <- lmm_candidates(
    study, time = "cat", fixed = Y ~ ARM * VISIT + BASE + TIMEDEV,
    space = "marginal", resid = c("AR1", "SP_EXP", "UN"), include = "AR1",
    correlation_time = c(SP_EXP = "ADY")
  )
  plan <- lmm_plan(candidates, engines = "nlme", study = study, cohort = "common")
  fits <- suppressWarnings(suppressMessages(lmm_fit_all(plan, study)))
  bic <- lmm_compare(fits, criterion = "BIC")
  aic <- lmm_compare(fits, criterion = "AIC")
  tab <- bic$table
  recommended_bic <- tab$job[tab$recommended %in% TRUE]
  recommended_aic <- aic$table$job[aic$table$recommended %in% TRUE]
  chosen_bic <- if (length(recommended_bic)) recommended_bic[[1L]] else NA_character_
  chosen_aic <- if (length(recommended_aic)) recommended_aic[[1L]] else NA_character_
  records <- lapply(tab$job, function(job) {
    fit <- fits$fits[[job]]
    usable <- fit$status %in% c("ok", "warning")
    no_contrast <- c(estimate = NA_real_, se = NA_real_, lower = NA_real_, upper = NA_real_)
    contrast_error <- NA_character_
    contrast <- if (usable) tryCatch(contrast_at_last_visit(fit), error = function(e) {
      contrast_error <<- conditionMessage(e)
      no_contrast
    }) else no_contrast
    structure <- tab$structure[match(job, tab$job)]
    data.frame(
      truth = truth, trial = trial, job, structure, status = fit$status,
      recommended_BIC = identical(job, chosen_bic),
      recommended_AIC = identical(job, chosen_aic),
      estimate = unname(contrast[["estimate"]]), se = unname(contrast[["se"]]),
      lower = unname(contrast[["lower"]]), upper = unname(contrast[["upper"]]),
      contrast_error,
      covered = is.finite(contrast[["lower"]]) && contrast[["lower"]] <= 3 &&
        contrast[["upper"]] >= 3,
      stringsAsFactors = FALSE
    )
  })
  list(models = do.call(rbind, records))
}

message(sprintf("Running %d trials per generating covariance (n = %d)...", reps, n))
all <- vector("list", 2L * reps)
k <- 0L
for (truth in c("AR1", "SP_EXP")) {
  for (trial in seq_len(reps)) {
    k <- k + 1L
    one <- one_trial(truth, trial)
    all[[k]] <- one$models
    if (trial %% 10L == 0L || trial == reps) {
      message(sprintf("  %s: %d / %d", truth, trial, reps))
    }
  }
}
results <- do.call(rbind, all)

rate_ci <- function(success, total) {
  if (!total) return(c(rate = NA_real_, lower = NA_real_, upper = NA_real_))
  ci <- stats::binom.test(success, total)$conf.int
  c(rate = success / total, lower = ci[[1L]], upper = ci[[2L]])
}

selection <- do.call(rbind, lapply(c("AR1", "SP_EXP"), function(truth) {
  d <- results[results$truth == truth, , drop = FALSE]
  by_criterion <- lapply(c("BIC", "AIC"), function(criterion) {
    by_model <- lapply(c("AR1", "SP_EXP", "UN"), function(model) {
      selected <- unique(d$trial[d[[paste0("recommended_", criterion)]] & d$structure == model])
      ci <- rate_ci(length(selected), reps)
      data.frame(truth, criterion, model, selected = length(selected), trials = reps,
                 rate = ci[["rate"]], lower = ci[["lower"]], upper = ci[["upper"]])
    })
    do.call(rbind, by_model)
  })
  do.call(rbind, by_criterion)
}))

performance <- do.call(rbind, lapply(split(results, interaction(results$truth, results$structure)), function(d) {
  fitted <- d$status %in% c("ok", "warning")
  usable <- fitted & is.finite(d$lower) & is.finite(d$upper)
  ci_cond <- rate_ci(sum(d$covered[usable]), sum(usable))
  ci_all <- rate_ci(sum(d$covered[usable]), reps)
  data.frame(
    truth = d$truth[[1L]], model = d$structure[[1L]], trials = reps,
    fitted = sum(fitted), fit_rate = sum(fitted) / reps,
    contrast_available = sum(usable), contrast_rate = sum(usable) / reps,
    coverage_usable = ci_cond[["rate"]], coverage_usable_lower = ci_cond[["lower"]],
    coverage_usable_upper = ci_cond[["upper"]],
    coverage_all_trials = ci_all[["rate"]],
    mean_ci_width = if (any(usable)) mean(d$upper[usable] - d$lower[usable]) else NA_real_
  )
}))

chosen_summary <- do.call(rbind, lapply(c("BIC", "AIC"), function(criterion) {
  do.call(rbind, lapply(c("AR1", "SP_EXP"), function(truth) {
    chosen <- results[results$truth == truth & results[[paste0("recommended_", criterion)]], , drop = FALSE]
    usable <- is.finite(chosen$lower) & is.finite(chosen$upper)
    selected <- selection[selection$truth == truth & selection$criterion == criterion, ]
    ci <- rate_ci(sum(chosen$covered[usable]), sum(usable))
    data.frame(
      truth, criterion, trials = reps, recommendations = length(unique(chosen$trial)),
      no_recommendation = reps - length(unique(chosen$trial)),
      generating_component_selected = selected$selected[selected$model == truth],
      component_selection_rate = selected$rate[selected$model == truth],
      chosen_coverage_usable = ci[["rate"]],
      chosen_coverage_lower = ci[["lower"]], chosen_coverage_upper = ci[["upper"]],
      chosen_coverage_all_trials = sum(chosen$covered[usable]) / reps,
      mean_chosen_ci_width = if (any(usable)) mean(chosen$upper[usable] - chosen$lower[usable]) else NA_real_
    )
  }))
}))

stamp <- format(Sys.Date(), "%Y%m%d")
utils::write.csv(selection, file.path(out_dir, paste0("recommendation-selection-", stamp, ".csv")), row.names = FALSE)
utils::write.csv(performance, file.path(out_dir, paste0("recommendation-performance-", stamp, ".csv")), row.names = FALSE)
utils::write.csv(results, file.path(out_dir, paste0("recommendation-trials-", stamp, ".csv")), row.names = FALSE)

report <- c(
  "# Simulation assessment of covariance recommendations",
  "",
  sprintf("Generated %s; seed %d; %d trials per scenario; %d subjects per trial.", Sys.Date(), seed, reps, n),
  "",
  "## Design",
  "",
  "Two data-generating scenarios from the companion article were simulated: visit-order AR(1) errors with correlation 0.65 per scheduled step, and continuous-time exponential errors with a 55-day range plus random intercepts and slopes. Both use five unequally spaced visits (Weeks 4, 8, 12, 24 and 48), patient-specific measurement-day deviations, a visit-specific treatment effect, baseline adjustment, and independent 8% outcome missingness.",
  "",
  "Each trial fit AR1, SP_EXP and UN with `lmmlab`/`nlme`, using the same fixed-effects formula and common analysis rows. AR1 was explicitly included despite unequal visit intervals. Both BIC (the package default) and AIC (used in the article) selected recommendations. The Week 48 treatment contrast was evaluated for each candidate and for the selected model with a two-sided normal 95% interval, matching the article's interval convention.",
  "",
  "## Selection frequency",
  "",
  "Selection rates use all simulated trials as the denominator. The exact binomial 95% interval reflects Monte Carlo uncertainty.",
  "",
  "| Generating component | Criterion | Candidate | Selected | Rate | Exact 95% interval |",
  "|---|---|---:|---:|---:|---:|",
  apply(selection, 1L, function(x) sprintf("| %s | %s | %s | %s/%s | %.3f | %.3f–%.3f |", x[["truth"]], x[["criterion"]], x[["model"]], x[["selected"]], x[["trials"]], as.numeric(x[["rate"]]), as.numeric(x[["lower"]]), as.numeric(x[["upper"]]))),
  "",
  "## Treatment-effect interval performance",
  "",
  "Coverage conditional on a successful fitted interval is reported with its exact Monte Carlo interval. Coverage over all trials treats an unusable fit or missing recommendation as not covered; it is an operational summary, not a conditional coverage probability.",
  "",
  "| Generating component | Fitted model | Fit rate | Contrast available | Coverage (usable) | Exact 95% interval | Coverage (all trials) | Mean interval width |",
  "|---|---|---:|---:|---:|---:|---:|---:|",
  apply(performance, 1L, function(x) sprintf("| %s | %s | %.3f | %.3f | %.3f | %.3f–%.3f | %.3f | %.3f |", x[["truth"]], x[["model"]], as.numeric(x[["fit_rate"]]), as.numeric(x[["contrast_rate"]]), as.numeric(x[["coverage_usable"]]), as.numeric(x[["coverage_usable_lower"]]), as.numeric(x[["coverage_usable_upper"]]), as.numeric(x[["coverage_all_trials"]]), as.numeric(x[["mean_ci_width"]]))),
  "",
  "| Generating component | Criterion | Recommendation count | No recommendation | Component-matching model selected | Chosen-model coverage (usable) | Coverage (all trials) | Mean chosen interval width |",
  "|---|---|---:|---:|---:|---:|---:|---:|",
  apply(chosen_summary, 1L, function(x) sprintf("| %s | %s | %s/%s | %s | %s/%s (%.3f) | %.3f (%.3f–%.3f) | %.3f | %.3f |", x[["truth"]], x[["criterion"]], x[["recommendations"]], x[["trials"]], x[["no_recommendation"]], x[["generating_component_selected"]], x[["trials"]], as.numeric(x[["component_selection_rate"]]), as.numeric(x[["chosen_coverage_usable"]]), as.numeric(x[["chosen_coverage_lower"]]), as.numeric(x[["chosen_coverage_upper"]]), as.numeric(x[["chosen_coverage_all_trials"]]), as.numeric(x[["mean_chosen_ci_width"]]))),
  "",
  "## Interpretation and limits",
  "",
  "This is a finite simulation under two specified data-generating processes. In the exponential scenario, the true marginal covariance also includes random intercepts and slopes, so SP_EXP identifies the generating residual component but is not the true total covariance; selection of UN can be reasonable. In the AR1 scenario, AR1 is the generating residual covariance. Selection frequency is not a universal probability that a recommendation is correct. Exact intervals quantify Monte Carlo error only; they do not capture uncertainty about whether these scenarios resemble a particular trial. Review fit status, diagnostics, and scientific plausibility alongside the criterion.",
  "",
  "The CSV files beside this report contain the selection, candidate-level performance, and per-trial results. Reproduce with `devtools::load_all(); source(\"scripts/assess-recommendation.R\")`; set `LMMLAB_REPS`, `LMMLAB_N`, `LMMLAB_SEED`, or `LMMLAB_OUTDIR` to change the run."
)
report_path <- file.path(out_dir, paste0("recommendation-simulation-", stamp, ".md"))
writeLines(report, report_path)
cat(paste0("Wrote ", report_path, "\n"))
print(selection, row.names = FALSE)
print(chosen_summary, row.names = FALSE)
