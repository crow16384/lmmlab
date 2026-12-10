skip_if_not_installed("nlme")

.simulate_recommendation_trial <- function(seed, covariance, n = 120L) {
  set.seed(seed)
  visits <- c(0, 1, 2, 4, 8)
  dat <- expand.grid(visit_index = seq_along(visits), id = seq_len(n))
  dat <- dat[order(dat$id, dat$visit_index), ]
  dat$VISIT <- factor(visits[dat$visit_index], levels = visits)
  dat$ID <- factor(dat$id)
  dat$ARM <- factor(ifelse(dat$id <= n / 2, "Control", "Active"),
                    levels = c("Control", "Active"))
  dat$BASE <- rep(rnorm(n, 50, 7), each = length(visits))
  planned_day <- visits[dat$visit_index] * 7
  dat$ADY <- planned_day + sample(-3:3, nrow(dat), replace = TRUE)
  dat$TIMEDEV <- dat$ADY - planned_day
  benefit <- c(0.7, 1.5, 2.4, 2.9, 3.0)
  mean <- 0.1 * (dat$BASE - 50) + 0.045 * dat$TIMEDEV +
    (dat$ARM == "Active") * benefit[dat$visit_index]

  if (!covariance %in% c("AR1", "SP_EXP")) {
    stop("Unknown covariance scenario.")
  }
  errors <- vapply(seq_len(n), function(i) {
    ix <- which(dat$id == i)
    if (identical(covariance, "AR1")) {
      V <- 4 * 0.65^abs(outer(seq_along(visits), seq_along(visits), "-"))
    } else {
      actual_day <- dat$ADY[ix]
      V <- 4 * exp(-abs(outer(actual_day, actual_day, "-")) / 28)
    }
    drop(t(chol(V)) %*% rnorm(length(ix)))
  }, numeric(length(visits)))
  dat$Y <- mean + as.vector(errors)
  dat
}

.fit_recommendation_trial <- function(dat) {
  study <- lmm_roles(dat, response = "Y", subject = "ID", time_cat = "VISIT",
                     time_cont = "ADY")
  candidates <- lmm_candidates(
    study, time = "cat", fixed = Y ~ ARM * VISIT + BASE + TIMEDEV,
    space = "marginal", resid = c("AR1", "SP_EXP", "UN"), include = "AR1",
    correlation_time = c(SP_EXP = "ADY")
  )
  plan <- lmm_plan(candidates, engines = "nlme", study = study, cohort = "common")
  fits <- suppressWarnings(suppressMessages(lmm_fit_all(plan, study)))
  comparison <- lmm_compare(fits, criterion = "BIC")
  tab <- comparison$table
  expect_equal(length(unique(tab$group)), 1L)
  expect_equal(sum(tab$recommended), 1L)
  expect_true(all(tab$status %in% c("ok", "warning")),
              info = paste(tab$job, tab$status, tab$reason, collapse = "; "))
  tab$structure[tab$recommended]
}

test_that("recommendations recover visit-order and elapsed-time covariance in repeated trials", {
  # This is a fixed-seed operating-characteristic check, not an assertion that
  # every individual data set must select its generating covariance.
  # Keep the regular test suite short; the fixed seeds make this an integration
  # smoke test; broader operating-characteristic estimates should be reported
  # separately rather than inferred from this small package check.
  reps <- 10L
  selected <- lapply(c("AR1", "SP_EXP"), function(truth) {
    vapply(seq_len(reps), function(i) {
      dat <- .simulate_recommendation_trial(61000L + i +
        if (truth == "SP_EXP") 1000L else 0L, truth)
      .fit_recommendation_trial(dat)
    }, character(1))
  })
  names(selected) <- c("AR1", "SP_EXP")
  rates <- vapply(names(selected), function(truth) {
    mean(selected[[truth]] == truth)
  }, numeric(1))

  expect_true(all(rates >= 0.50),
              info = paste("Correct-selection rates:", paste(names(rates),
                sprintf("%.2f", rates), collapse = "; ")))
})
