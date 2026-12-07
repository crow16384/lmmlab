test_that("comparison uses fitted row identities and selection handles an empty group", {
  d <- datasets::Loblolly
  st <- lmm_roles(d, subject = "Seed", response = "height", time_cont = "age")
  plan <- lmm_plan(lmm_candidates(st, space = "marginal", resid = c("VC", "SP_EXP")), engines = "nlme")
  set <- lmm_fit_all(plan, st)
  expect_length(unique(lmm_compare(set)$table$group), 1L)
  jobs <- names(set$fits)
  set$fits[[jobs[2]]]$frame$.row[1] <- "other row"
  cmp <- lmm_compare(set)
  expect_length(unique(cmp$table$group), 2L)
  expect_equal(set$fits[[1]]$nobs, set$fits[[2]]$nobs)
  expect_equal(nrow(cmp$lrt), 0L)
  set$table$status[2] <- "error"
  sel <- lmm_select(lmm_compare(set))
  expect_length(sel$fit, 1L)
  expect_true(is.na(sel$selection$chosen[2]))
  expect_match(sel$selection$note[2], "no eligible")
  set$table$status[] <- "error"
  expect_length(lmm_select(lmm_compare(set))$fit, 0L)
})

test_that("fitted covariance uses fitted visit levels and compressed lags are not pooled", {
  skip_if_not_installed("mmrm"); skip_if_not_installed("glmmTMB")
  set.seed(902)
  d <- expand.grid(t = 0:4, id = factor(1:80))
  d$v <- factor(d$t); d$z <- rnorm(nrow(d))
  d$y <- as.vector(replicate(80, as.numeric(arima.sim(list(ar = .75), n = 5)))) + .3 * d$t
  d$z[d$t == 1] <- NA
  s <- lmm_roles(d, response = "y", subject = "id", time_cont = "t", time_cat = "v")
  plan <- lmm_plan(lmm_candidates(s, fixed = ~ t + z, space = "marginal", resid = "AR1"),
                   engines = c("mmrm", "nlme", "glmmTMB"))
  set <- lmm_fit_all(plan, s)
  expect_length(unique(lmm_compare(set, pool_engines = TRUE)$table$group), 3L)
  legacy_set <- set
  legacy_set$fits <- lapply(legacy_set$fits, function(f) { f$compressed_visit_grid <- NULL; f })
  expect_identical(lmm_compare(legacy_set, pool_engines = TRUE)$table$group,
                   lmm_compare(set, pool_engines = TRUE)$table$group)
  for (engine in c("mmrm", "glmmTMB")) {
    f <- lmm_fit(lmm_spec(s, fixed = ~ t + z, resid = "UN"), s, engine)
    expect_identical(f$time_levels, c("0", "2", "3", "4"))
    v <- lmm_cov_matrices(f, subjects = "1")[[1L]]$V
    expect_identical(rownames(v), f$time_levels)
    expect_true(all(is.finite(v)))
    legacy <- f; legacy$time_levels <- f$spec$time$levels
    expect_identical(lmm_cov_matrices(legacy, subjects = "1")[[1L]]$V, v)
    expect_s3_class(lmm_diagnose(f, influence = "no"), "lmm_diagnosis")
    ar <- set$fits[[which(set$table$engine == engine)]]
    expect_true(ar$compressed_visit_grid)
    expect_true(any(grepl("Cross-engine pooling is disabled", ar$reasons$text)))
  }
})

test_that("engine predictions retain count exposure offsets", {
  skip_if_not_installed("lme4"); skip_if_not_installed("glmmTMB")
  set.seed(70)
  d <- expand.grid(t = 0:3, id = factor(1:40))
  d$exposure <- runif(nrow(d), .3, 5)
  d$y <- rpois(nrow(d), d$exposure * exp(.1 * d$t + rep(rnorm(40, sd = .6), each = 4)))
  s <- lmm_roles(d, response = "y", subject = "id", time_cont = "t")
  for (engine in c("lme4", "glmmTMB")) {
    f <- lmm_fit(lmm_spec(s, family = "poisson", fixed = ~ t + offset(log(exposure))), s, engine)
    expect_true(f$status %in% c("ok", "warning"), info = engine)
    expect_equal(f$frame$fitted, unname(predict(f$native, re.form = NA, type = "response")), tolerance = 1e-7)
  }
})

test_that("spatial diagnostics retain plots that do not need fitted covariance", {
  d <- datasets::Loblolly
  s <- lmm_roles(d, response = "height", subject = "Seed", time_cont = "age")
  for (e in c("mmrm", "glmmTMB")) {
    skip_if_not_installed(e)
    f <- lmm_fit_ladder(lmm_spec(s, resid = "SP_EXP"), s, e)
    dg <- lmm_diagnose(f, influence = "no")
    expect_output(print(dg), "Per-subject covariance is unavailable")
    expect_true(all(is.finite(dg$residuals$marginal)))
    expect_true(all(is.na(dg$residuals$cholesky)))
    expect_true("resid_fitted" %in% names(lmm_plots(dg)))
    expect_error(lmm_plot(dg, "matrices"), "unavailable")
  }
})

test_that("visit-only independent fit reports zero co-observations without breaking plots", {
  set.seed(313)
  d <- expand.grid(t = 0:3, id = factor(1:24))
  d <- subset(d, (as.integer(id) <= 12 & t < 2) | (as.integer(id) > 12 & t >= 2))
  d$v <- factor(d$t)
  d$y <- d$t + rnorm(nrow(d))
  s <- lmm_roles(d, response = "y", subject = "id", time_cat = "v")
  f <- lmm_fit(lmm_spec(s, resid = "VC"), s, "nlme")
  expect_equal(f$status, "ok")
  dg <- lmm_diagnose(f, influence = "no")
  expect_equal(dg$cov_compare$n_pairs["0", "2"], 0L)
  expect_true(is.na(dg$cov_compare$empirical["0", "2"]))
  expect_output(print(dg), "subjects behind a pair of visits: 0 to 12")
  expect_s3_class(lmm_plot(dg, "cov_heatmap"), "ggplot")
})

test_that("standalone session output retains the optimizer used by the selected fit", {
  skip_if_not_installed("glmmTMB"); skip_if_not_installed("mmrm")
  s <- lmm_session(mmrm::fev_data, "fev")
  s <- lmm_session_do(s, "roles", response = "FEV1", subject = "USUBJID", time_cat = "AVISIT",
                     group = "ARMCD", baseline = "FEV1_BL", covariates = c("RACE", "SEX"))
  s <- lmm_session_do(s, "model", family = "gaussian")
  s <- lmm_session_do(s, "structures", space = "marginal", resid = "UN")
  s <- lmm_session_do(s, "plan", engines = "glmmTMB")
  for (action in c("fit", "compare", "select")) s <- lmm_session_do(s, action)
  fit <- s$state$sel$fit[[1L]]
  script <- unclass(lmm_session_script(s))
  i <- match("# Standalone code of the selected model (needs the modelling packages, not lmmlab):", script)
  expect_identical(sub("^# ?", "", script[seq.int(i + 1L, length(script))]), as.character(fit$code))
})
