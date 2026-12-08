.time_components_data <- function() {
  set.seed(184)
  d <- expand.grid(VISIT = factor(1:5), ID = factor(1:100))
  j <- as.integer(d$VISIT)
  d$WEEK <- c(0, 1, 2, 4, 8)[j]
  d$ADY <- 7 * d$WEEK + runif(nrow(d), -1.6, 1.6)
  sdv <- c(.7, 1.1, .9, 1.4, 1.2)
  d$Y <- unlist(lapply(split(d, d$ID), function(x) {
    D <- diag(sdv[as.integer(x$VISIT)])
    C <- .82^abs(outer(x$ADY, x$ADY, "-"))
    .4 * x$WEEK + rnorm(1) + rnorm(1, sd = .2) * x$WEEK +
      drop(t(chol(D %*% C %*% D)) %*% rnorm(nrow(x)))
  }), use.names = FALSE)
  d
}

.time_study <- function(d) lmm_roles(d, response = "Y", subject = "ID", time_cat = "VISIT")

test_that("independent G/R coordinates and variance groups match native nlme", {
  d <- .time_components_data()
  d$WEEK[2] <- NA
  d$ADY[6] <- NA
  d$VAR <- d$VISIT
  d$VAR[11] <- NA
  d <- d[sample(nrow(d)), ]
  st <- .time_study(d)
  spec <- lmm_spec(st, time = "cat", ranef = "RI_SLOPE_UN", random_time = "WEEK",
                   resid = "SP_EXP", correlation_time = "ADY", variance_by = "VAR")
  expect_identical(lmm_spec_engines(spec, installed = FALSE)$engine[spec$engines$status != "unsupported"], "nlme")
  fit <- lmm_fit(spec, st, "nlme")
  expect_identical(fit$status, "ok", info = paste(fit$reasons$text, collapse = " "))
  native_data <- d[order(d$ID, d$ADY), ]
  direct <- nlme::lme(Y ~ VISIT, data = native_data, random = ~ WEEK | ID,
                      correlation = nlme::corExp(form = ~ ADY | ID),
                      weights = nlme::varIdent(form = ~ 1 | VAR),
                      na.action = stats::na.omit)
  expect_equal(fit$logLik, as.numeric(logLik(direct)))
  expect_equal(fit$coef$estimate, unname(nlme::fixef(direct)))
  expect_equal(fit$nobs, nrow(d) - 3L)
  expect_equal(fit$npar_cov, 9L)
  expect_equal(fit$npar_cov_registry, fit$npar_cov)
  expect_equal(fit$frame$random_time, d[fit$frame$.row, "WEEK"])
  expect_equal(fit$frame$correlation_time, d[fit$frame$.row, "ADY"])
  m <- lmm_cov_matrices(fit, "1")[[1L]]
  expect_equal(unname(m$R), unname(as.matrix(nlme::getVarCov(direct, individuals = "1", type = "conditional")[[1L]])))
  expect_equal(unname(m$V), unname(m$Z %*% m$G %*% t(m$Z) + m$R))
  expect_equal(m$Z[, "WEEK"], d[m$rows, "WEEK"])
  dg <- lmm_diagnose(fit, influence = "no")
  expect_true(all(is.finite(dg$variogram$lag)))
  expect_lt(min(dg$variogram$lag), 7)
  expect_identical(lmm_plot(dg, "variogram")$labels$x, "Time lag in ADY")
  expect_equal(dg$gr$sensitivity$joint_rank, 9L)
  expect_equal(dg$gr$sensitivity$shared_directions, 0L)
  expect_true(all(dg$gr$subjects$valid))

  exported <- list2env(list(data = d))
  eval(parse(text = fit$code), exported)
  expect_equal(as.numeric(logLik(exported$fit)), fit$logLik)
})

test_that("component validation uses the fitted observations", {
  d <- .time_components_data()
  d$ADY[2] <- d$ADY[1]
  st <- .time_study(d)
  expect_error(lmm_spec(st, resid = "UN", variance_by = "VISIT"), class = "lmmlab_spec_variance_by")
  expect_error(lmm_spec(st, resid = "AR1", correlation_time = "ADY"), class = "lmmlab_spec_correlation_time")
  expect_error(lmm_spec(st, ranef = "RI", random_time = "WEEK"), class = "lmmlab_spec_random_time")
  expect_error(lmm_spec(st, ranef = "RI", resid = "CS"), class = "lmmlab_spec_redundant_covariance")
  expect_error(lmm_spec(st, ranef = "RI_SLOPE_UN", random_time = "WEEK", resid = "UN"),
               class = "lmmlab_spec_redundant_covariance")
  fit <- lmm_fit(lmm_spec(st, resid = "SP_EXP", correlation_time = "ADY"), st, "nlme")
  expect_identical(fit$status, "error")
  expect_match(fit$reasons$text, "duplicate coordinates")
  fit <- lmm_fit(lmm_spec(st, fixed = ~ VISIT + WEEK, resid = "VC", variance_by = "VISIT"), st, "nlme")
  expect_match(fit$reasons$text, "rank deficient")
  g <- lmm_candidates(st, space = "mixed", ranef = "RI_SLOPE_UN", resid = "SP_EXP",
                      random_time = "WEEK", correlation_time = "ADY", variance_by = "VISIT")
  expect_identical(g$table$status, "kept")
  expect_identical(g$specs[[1L]]$time$random_var, "WEEK")
})

test_that("covariance nesting respects component coordinates and variance groups", {
  d <- .time_components_data()
  d$WEEK2 <- d$WEEK + d$ADY / 7
  d$VAR <- d$VISIT
  s <- .time_study(d)
  spec <- function(ranef, random_time, variance_by) {
    lmm_spec(s, time = "cat", ranef = ranef, random_time = random_time,
             resid = "SP_EXP", correlation_time = "ADY", variance_by = variance_by)
  }
  small <- spec("RI_SLOPE_DIAG", "WEEK", "VISIT")
  expect_true(lmmlab:::.is_nested(small, spec("RI_SLOPE_UN", "WEEK", "VISIT")))
  expect_false(lmmlab:::.is_nested(small, spec("RI_SLOPE_UN", "WEEK2", "VISIT")))
  expect_false(lmmlab:::.is_nested(small, spec("RI_SLOPE_UN", "WEEK", "VAR")))
})

test_that("a positive definite covariance can still have confounded G/R parameters", {
  d <- subset(.time_components_data(), VISIT %in% c(1, 2))
  d$VISIT <- droplevels(d$VISIT)
  d$ADY <- 7 * d$WEEK
  st <- .time_study(d)
  fit <- lmm_fit_ladder(lmm_spec(st, ranef = "RI", resid = "SP_EXP",
                                 time = "cat", correlation_time = "ADY"), st, "nlme")
  dg <- lmm_diagnose(fit, influence = "no")
  expect_true(all(dg$gr$subjects$valid))
  expect_identical(dg$gr$sensitivity$status, "rank_deficient")
  expect_equal(dg$gr$sensitivity$joint_rank, 2)
  expect_equal(dg$gr$sensitivity$shared_directions, 1)
})

test_that("wizard and app pass component options to the same candidate specifications", {
  s <- lmm_session(.time_components_data())
  s <- lmm_session_do(s, "roles", response = "Y", subject = "ID", time_cat = "VISIT")
  s <- lmm_session_do(s, "model", time = "cat")
  opts <- list(random_time = "WEEK", correlation_time = "ADY", variance_by = "VISIT")
  answers <- c(list(structures.space = "mixed", structures.restrict = TRUE,
                    structures.resid = "SP_EXP", structures.ranef = "RI_SLOPE_UN"),
               setNames(opts, paste0("structures.", names(opts))))
  w <- lmm_wizard(session = s, start = "structures", stop_after = "structures",
                   prompt = lmm_prompt_preset(answers), advanced_times = TRUE,
                   out = function(x) invisible(NULL))
  expected <- w$state$cands$specs[[1L]]$time
  expect_identical(expected$random_var, "WEEK")
  expect_identical(expected$correlation_var, "ADY")
  expect_identical(expected$variance_by, "VISIT")
  expect_true(any(grepl('variance_by = "VISIT"', lmm_session_script(w), fixed = TRUE)))

  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  shiny::testServer(lmmlab:::.app_server(s), {
    expect_match(as.character(output$structures_gate$html), "Spatial correlation time")
    session$setInputs(s_space = "mixed", use_cov_SP_EXP = TRUE, use_ranef_RI_SLOPE_UN = TRUE,
                       s_random_time = "WEEK", s_correlation_time = "ADY", s_variance_by = "VISIT",
                       apply_struct = 1L)
    expect_identical(st()$cands$specs[[1L]]$time, expected)
    expect_match(as.character(output$cands_out$html), "variance_by = VISIT", fixed = TRUE)
  })
})

test_that("a candidate-specific time map keeps discrete and spatial fits comparable only on common rows", {
  d <- .time_components_data()
  d$ADY[2] <- NA
  run_grid <- function(data) {
    study <- .time_study(data)
    gr <- lmm_candidates(study, time = "cat", space = "marginal", resid = c("AR1", "SP_EXP"),
                         correlation_time = c(SP_EXP = "ADY"), variance_by = "VISIT")
    expect_identical(gr$table$status, c("kept", "kept"))
    expect_null(gr$specs[[1L]]$time$correlation_var)
    expect_identical(gr$specs[[2L]]$time$correlation_var, "ADY")
    lmm_fit_all(lmm_plan(gr, engines = "nlme"), study)
  }
  unequal <- run_grid(d)
  expect_equal(length(unique(lmm_compare(unequal)$table$group)), 2L)
  same <- run_grid(d[!is.na(d$ADY), ])
  expect_setequal(same$fits[[1L]]$frame$.row, same$fits[[2L]]$frame$.row)
  expect_equal(length(unique(lmm_compare(same)$table$group)), 1L)
  expect_equal(nrow(lmm_compare(same)$lrt), 0L)
  expect_error(lmm_candidates(.time_study(d), space = "marginal", resid = "AR1",
                             correlation_time = c(AR1 = "ADY")), class = "lmmlab_bad_arg")
})

test_that("deviations preserve missing rows and identify visits without within-visit variation", {
  d <- data.frame(visit = factor(c("B", "B", "A", "A", "C", NA), levels = c("B", "A", "C")),
                  actual = c(8, 8, 13, 16, NA, 4), planned = c(7, 7, 14, 14, 21, 5))
  out <- lmm_time_deviation(d, "actual", "planned", "visit")
  expect_equal(out$data$TIMEDEV, c(1, 1, -1, 2, NA, -1))
  expect_equal(out$by_visit$visit, c("B", "A", "C"))
  expect_equal(out$by_visit$varies, c(FALSE, TRUE, FALSE))
  expect_equal(out$by_visit$n_missing, c(0L, 0L, 1L))
  expect_true(is.na(out$by_visit$min[3L]))
  expect_false("TIMEDEV" %in% names(d))
})
