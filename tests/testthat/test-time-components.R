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

test_that("a common cohort is previewed, fitted on the stated IDs, and replayed", {
  d <- .time_components_data()
  d$ADY[c(2L, 11L)] <- NA_real_
  st <- .time_study(d)
  opts <- list(space = "marginal", resid = c("VC", "SP_EXP"), correlation_time = c(SP_EXP = "ADY"))
  cands <- do.call(lmm_candidates, c(list(st), opts))
  separate <- lmm_plan(cands, engines = "nlme", study = st)
  expect_equal(separate$jobs$n_obs, c(500L, 498L))
  expect_equal(separate$jobs$n_subjects, c(100L, 100L))
  expect_match(separate$jobs$cohort_reason[2L], "ADY")
  expect_setequal(setdiff(separate$eligible_rows[[1L]], separate$eligible_rows[[2L]]), c("2", "11"))
  expect_error(lmm_plan(cands, cohort = "common"), class = "lmmlab_bad_arg")

  session <- lmm_session(d)
  session <- lmm_session_do(session, "roles", response = "Y", subject = "ID", time_cat = "VISIT")
  session <- lmm_session_do(session, "model", time = "cat")
  session <- do.call(lmm_session_do, c(list(session, "structures"), opts))
  session <- lmm_session_do(session, "plan", engines = "nlme", cohort = "common")
  plan <- session$state$plan
  expect_equal(plan$jobs$n_eligible, c(500L, 498L))
  expect_equal(plan$jobs$n_obs, c(498L, 498L))
  expect_match(plan$jobs$cohort_reason[1L], "2 more rows excluded by the common cohort")
  expect_identical(plan$cohort_rows, setdiff(rownames(d), c("2", "11")))
  expect_identical(lmm_session_replay(session, d)$state$plan, plan)

  set <- lmm_fit_all(plan, st)
  for (fit in set$fits) {
    expect_true(is.finite(fit$logLik), info = paste(fit$reasons$text, collapse = " "))
    expect_setequal(fit$frame$.row, plan$cohort_rows)
    env <- list2env(list(data = d))
    eval(parse(text = fit$code), env)
    expect_equal(as.numeric(logLik(env$fit)), fit$logLik)
  }
  expect_equal(nrow(lmm_compare(set)$groups), 1L)
})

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

test_that("glmmTMB estimates grouped independent residual variances with or without random effects", {
  skip_if_not_installed("glmmTMB")
  d <- .time_components_data()
  d$VAR <- ifelse(d$VISIT %in% c("1", "3"), "early", "late")
  d$VAR[c(1, 2)] <- c("removed", NA)
  d$Y[1] <- NA
  d$WEEK[3] <- NA
  d <- d[sample(nrow(d)), ]
  st <- .time_study(d)
  for (mixed in c(FALSE, TRUE)) {
    spec <- lmm_spec(st, time = "cat", resid = "VC", variance_by = "VAR",
                     ranef = if (mixed) "RI_SLOPE_UN", random_time = if (mixed) "WEEK",
                     estimation = if (mixed) "ML" else "REML")
    expect_identical(spec$engines$engine[spec$engines$status != "unsupported"], c("nlme", "glmmTMB"))
    fit <- lmm_fit(spec, st, "glmmTMB")
    expect_identical(fit$status, "ok", info = paste(fit$reasons$text, collapse = " "))
    ref <- lmm_fit(spec, st, "nlme")
    expect_identical(ref$status, "ok", info = paste(ref$reasons$text, collapse = " "))
    expect_equal(fit$logLik, ref$logLik, tolerance = 1e-7)
    expect_equal(fit$coef$estimate, ref$coef$estimate, tolerance = 1e-4)
    expect_equal(fit$npar_cov, if (mixed) 5L else 2L)
    expect_equal(fit$npar_cov_registry, fit$npar_cov)
    expect_identical(fit$frame$.row, ref$frame$.row)
    expect_equal(fit$nobs, nrow(d) - if (mixed) 3L else 2L)
    expect_identical(names(fit$varcomp$residual_sd), c("early", "late"))

    exported <- list2env(list(data = d))
    eval(parse(text = fit$code), exported)
    expect_equal(as.numeric(logLik(exported$fit)), fit$logLik)
    m <- lmm_cov_matrices(fit, "1")[[1L]]
    n <- lmm_cov_matrices(ref, "1")[[1L]]
    expect_identical(m$rows, n$rows)
    expect_equal(m$R, n$R, tolerance = 1e-4)
    expect_equal(m$V, n$V, tolerance = 1e-4)
    if (mixed) expect_equal(m$Z[, "WEEK"], d[m$rows, "WEEK"])
    dg <- lmm_diagnose(fit, influence = "no")
    expect_true(all(is.finite(dg$residuals$cholesky)))
    expect_true(all(c("sd(residual: early)", "sd(residual: late)") %in% dg$boundary$component))
    if (mixed) {
      expect_true(all(dg$gr$subjects$valid))
      expect_equal(dg$gr$sensitivity$joint_rank, 5L)
      expect_equal(dg$gr$sensitivity$shared_directions, 0L)
    }
  }
})

test_that("a Gaussian random intercept needs repeats among the retained observations", {
  d <- .time_components_data()
  d$Y[d$VISIT != "1"] <- NA_real_
  d$VAR <- as.integer(d$ID) %% 2L == 0L
  st <- .time_study(d)
  msg <- "Random-intercept variance and residual variance cannot be estimated separately"
  ordinary <- lmm_spec(st, fixed = ~ 1, ranef = "RI")
  grouped <- lmm_spec(st, fixed = ~ 1, ranef = "RI", resid = "VC", variance_by = "VAR")
  expect_match(lmm_fit(ordinary, st, "nlme")$reasons$text, msg, fixed = TRUE)
  expect_match(lmm_fit(grouped, st, "nlme")$reasons$text, msg, fixed = TRUE)
  if (requireNamespace("glmmTMB", quietly = TRUE)) {
    expect_match(lmm_fit(grouped, st, "glmmTMB")$reasons$text, msg, fixed = TRUE)
  }
  marginal <- lmm_spec(st, fixed = ~ 1, resid = "VC")
  expect_identical(lmm_fit(marginal, st, "nlme")$status, "ok")
})

test_that("two common slope times confound unrestricted G and independent R without replication", {
  d <- .time_components_data()
  d$Y[!d$VISIT %in% c("1", "5")] <- NA_real_
  st <- lmm_roles(d, response = "Y", subject = "ID", time_cont = "WEEK")
  ordinary <- lmm_spec(st, ranef = "RI_SLOPE_UN")
  msg <- "only two fitted slope times and no repeats"
  expect_match(lmm_fit(ordinary, st, "nlme")$reasons$text, msg, fixed = TRUE)

  st <- .time_study(d)
  grouped <- lmm_spec(st, fixed = ~ 1, ranef = "RI_SLOPE_UN", random_time = "WEEK",
                      resid = "VC", variance_by = "VISIT")
  expect_match(lmm_fit(grouped, st, "nlme")$reasons$text, msg, fixed = TRUE)
  if (requireNamespace("glmmTMB", quietly = TRUE)) {
    expect_match(lmm_fit(grouped, st, "glmmTMB")$reasons$text, msg, fixed = TRUE)
  }

  # Same-time replication gives an off-diagonal entry that a residual variance cannot change.
  d$WEEK[d$VISIT == "2"] <- 0
  d$Y[d$VISIT == "2"] <- d$Y[d$VISIT == "1"] + rnorm(100L)
  expect_no_error(.validate_fit_data(d, ordinary))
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
  s <- lmm_session(d)
  s <- lmm_session_do(s, "roles", response = "Y", subject = "ID", time_cat = "VISIT")
  s <- lmm_session_do(s, "model", time = "cat")
  s <- lmm_session_do(s, "structures", space = "mixed", ranef = "RI", resid = c("VC", "SP_EXP"),
                      correlation_time = c(SP_EXP = "ADY"))
  s <- lmm_session_do(s, "plan", engines = "nlme")
  s <- lmm_session_do(s, "fit")
  set <- s$state$set
  spatial_job <- set$table$job[set$table$resid == "SP_EXP"]
  fit <- set$fits[[spatial_job]]
  dg <- lmm_diagnose(fit, influence = "no")
  expect_true(all(dg$gr$subjects$valid))
  expect_identical(dg$gr$sensitivity$status, "rank_deficient")
  expect_equal(dg$gr$sensitivity$joint_rank, 2)
  expect_equal(dg$gr$sensitivity$shared_directions, 1)
  expect_lt(dg$gr$sensitivity$min_gr_angle_deg, 1e-4)

  baseline <- lmm_compare(set, corridor = 1e6, force = spatial_job)
  expect_null(baseline$gr)
  s <- lmm_session_do(s, "compare", corridor = 1e6, force = spatial_job, gr_diagnostics = TRUE)
  cmp <- s$state$cmp
  expect_identical(cmp$table[, names(baseline$table)], baseline$table)
  expect_identical(lmm_select(cmp)$selection, lmm_select(baseline)$selection)
  expect_equal(cmp$table$gr_joint_rank[cmp$table$job == spatial_job], 2L)
  expect_equal(cmp$gr$min_gr_angle_deg[cmp$gr$job == spatial_job], dg$gr$sensitivity$min_gr_angle_deg)
  expect_output(print(cmp), "rank_deficient")
  narrow <- lmm_compare(set, corridor = 0, gr_diagnostics = TRUE)
  expect_setequal(narrow$gr$job, narrow$table$job[narrow$table$in_corridor %in% TRUE])
  export <- tempfile()
  lmm_session_do(s, "export", dir = export, what = "tables")
  csv <- utils::read.csv(file.path(export, "tables", "comparison-gr-sensitivity.csv"))
  expect_equal(csv$joint_rank, cmp$gr$joint_rank)
  expect_identical(csv$status, cmp$gr$status)
})

test_that("clustered visits and long residual correlation ranges can nearly confound G and R", {
  sensitivity <- function(schedule, range) {
    d <- do.call(rbind, lapply(seq_len(12L), function(i) {
      time <- switch(schedule,
        sparse = c(0, 1.8, 5.1, 10.6)[-((i %% 4L) + 1L)],
        clustered = c(0, 0.002 + i / 1e5, 10.6)[if (i %% 3L == 0L) c(1L, 3L) else 1:3])
      data.frame(ID = i, time = time)
    }))
    cor <- nlme::Initialize(nlme::corExp(value = range, form = ~ time | ID), data = d)
    mats <- lapply(split(d, d$ID), function(s) {
      list(subject = as.character(s$ID[1L]), rows = rownames(s),
           Z = cbind(1, s$time), R = exp(-abs(outer(s$time, s$time, "-")) / range))
    })
    fit <- list(engine = "nlme", native = list(modelStruct = list(corStruct = cor)),
                spec = list(ranef = "RI_SLOPE_UN"), frame = data.frame(.row = rownames(d)), npar_cov = 5L)
    .gr_sensitivity(fit, mats)
  }
  sparse <- sensitivity("sparse", 2)
  expect_identical(sparse$status, "full_rank")
  expect_gt(sparse$min_gr_angle_deg, 10)
  expect_true(is.na(sparse$detail))
  for (s in list(sensitivity("clustered", 2), sensitivity("sparse", 100))) {
    expect_identical(s$status, "near_dependent")
    expect_equal(s$joint_rank, 5)
    expect_equal(s$shared_directions, 0)
    expect_lt(s$min_gr_angle_deg, 0.06)
    expect_match(s$detail, "G and R can produce nearly the same covariance change", fixed = TRUE)
  }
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
    .complete_test_goal(session)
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

test_that("the GUI previews and shows the mean formulas used by candidates", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  d <- .time_components_data()
  d$GRP <- factor(as.integer(d$ID) %% 2L)
  d$BL <- as.integer(d$ID) / 100
  s <- lmm_session_do(lmm_session(d), "roles", response = "Y", subject = "ID",
                      time_cat = "VISIT", time_cont = "WEEK", group = "GRP", baseline = "BL")
  shiny::testServer(lmmlab:::.app_server(s), {
    .complete_test_goal(session)
    session$setInputs(m_family = "gaussian", m_est = "REML", m_inter = TRUE, m_bbt = TRUE,
                      m_time = "", apply_model = 1L)
    html <- output$model_out$html
    expect_match(html, "Y ~ GRP * VISIT + BL + BL:VISIT", fixed = TRUE)
    expect_match(html, "Y ~ GRP * WEEK + BL + BL:WEEK", fixed = TRUE)
    session$setInputs(m_time = "cat", m_fixed = "~ VISIT + BL", apply_model = 2L)
    expect_match(output$model_out$html, "Y ~ VISIT + BL", fixed = TRUE)
    expect_false(grepl("GRP *", output$model_out$html, fixed = TRUE))
    session$setInputs(s_space = "marginal", use_cov_VC = TRUE, apply_struct = 1L)
    expect_equal(st()$cands$specs[[1L]]$fixed$formula, "Y ~ VISIT + BL")
    expect_match(output$cands_out$html, "Y ~ VISIT + BL", fixed = TRUE)
  })
})

test_that("the FEV preview explains why Automatic changes the mean across designs", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  skip_if_not_installed("mmrm")
  s <- lmm_session(as.data.frame(mmrm::fev_data))
  s <- lmm_session_do(s, "roles", response = "FEV1", subject = "USUBJID",
                      time_cat = "AVISIT", time_cont = "VISITN", group = "ARMCD", baseline = "FEV1_BL")
  shiny::testServer(lmmlab:::.app_server(s), {
    .complete_test_goal(session)
    session$setInputs(m_family = "gaussian", m_est = "REML", m_inter = TRUE, m_time = "", apply_model = 1L)
    html <- output$model_out$html
    expect_match(html, "Fixed-effects formula", fixed = TRUE)
    expect_match(html, "FEV1 ~ ARMCD * AVISIT + FEV1_BL", fixed = TRUE)
    expect_match(html, "FEV1 ~ ARMCD * VISITN + FEV1_BL", fixed = TRUE)
    expect_match(html, "To keep visit-specific means across all designs, choose As a visit factor", fixed = TRUE)

    session$setInputs(m_time = "cat", apply_model = 2L)
    html <- output$model_out$html
    expect_match(html, "Fixed-effects formula", fixed = TRUE)
    expect_match(html, "FEV1 ~ ARMCD * AVISIT + FEV1_BL", fixed = TRUE)
    expect_false(grepl("FEV1 ~ ARMCD * VISITN", html, fixed = TRUE))
    expect_false(grepl("With Automatic", html, fixed = TRUE))
  })
})

test_that("the starter uses spacing evidence and proposes only eligible structures", {
  d <- .time_components_data()
  study <- function(data, numeric = TRUE) {
    lmm_roles(data, response = "Y", subject = "ID", time_cat = "VISIT",
              time_cont = if (numeric) "WEEK" else NULL)
  }
  starter <- function(study, component = list()) {
    lmmlab:::.app_starter_sets(study, list(), "marginal", component)
  }
  uneven <- starter(study(d), list(correlation_time = "ADY"))
  expect_match(uneven$profile, "uneven", fixed = TRUE)
  expect_true("SP_EXP" %in% uneven$current$resid)
  expect_false("AR1" %in% uneven$current$resid)

  d$WEEK <- as.numeric(d$VISIT)
  equal <- starter(study(d))
  expect_match(equal$profile, "Equal spacing confirmed", fixed = TRUE)
  expect_true("AR1" %in% equal$current$resid)

  unknown <- starter(study(d, numeric = FALSE))
  expect_match(unknown$profile, "could not be confirmed", fixed = TRUE)
  expect_false(any(c("AR1", "SP_EXP") %in% unknown$current$resid))
})

test_that("applying a starter alternative updates editable controls without building candidates", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  s <- lmm_session_do(lmm_session(.time_components_data()), "roles", response = "Y",
                      subject = "ID", time_cont = "WEEK")
  s <- lmm_session_do(s, "model", family = "gaussian")
  shiny::testServer(lmmlab:::.app_server(s), {
    .complete_test_goal(session)
    updates <- list()
    session$sendInputMessage <- function(inputId, message) updates[[inputId]] <<- message$value
    session$setInputs(s_space = "marginal", use_cov_VC = TRUE)
    expect_match(output$structure_starter$html, "Alternative with random effects", fixed = TRUE)
    session$setInputs(apply_starter_alternative = 1L)
    expect_identical(updates$s_space, "ranef")
    expect_true(updates$use_ranef_RI)
    expect_true(updates$use_ranef_RI_SLOPE_DIAG)
    expect_null(st()$cands)

    # Apply the browser updates, with the suggested slope deselected by the user.
    session$setInputs(s_space = updates$s_space, use_ranef_RI = updates$use_ranef_RI,
                      use_ranef_RI_SLOPE_DIAG = FALSE, apply_struct = 1L)
    expect_identical(st()$cands$table$ranef, "RI")
    expect_identical(st()$cands$table$design, "ranef")
    expect_match(output$cands_out$html, "Y ~ WEEK", fixed = TRUE)
  })
})

test_that("design checks show support on planned rows and losses to the common cohort", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  d <- .time_components_data()
  d$GRP <- factor(ifelse(d$ID == "1", "B", "A"))
  d$ADY[d$VISIT == "2"] <- NA_real_
  s <- lmm_session_do(lmm_session(d), "roles", response = "Y", subject = "ID",
                      time_cat = "VISIT", group = "GRP")
  s <- lmm_session_do(s, "model", time = "cat")
  s <- lmm_session_do(s, "structures", space = "marginal", resid = c("AR1", "SP_EXP"),
                      correlation_time = c(SP_EXP = "ADY"), variance_by = "VISIT")
  shiny::testServer(lmmlab:::.app_server(s), {
    .complete_test_goal(session)
    session$setInputs(p_mode = "choose", p_engines = "nlme", p_max = 200,
                      p_common_cohort = FALSE, apply_plan = 1L)
    session$setInputs(design_job = "j001", design_reference_visit = "1")
    expect_match(output$plan_out$html, "Expected covariance parameters", fixed = TRUE)
    expect_match(output$plan_design_gate$html, "Reference visit for pair counts", fixed = TRUE)
    html <- output$plan_design$html
    expect_match(html, "<td>B</td>\\s*<td>1</td>\\s*<td>1</td>", perl = TRUE)
    expect_match(html, "<td>1</td>\\s*<td>2</td>\\s*<td>100</td>", perl = TRUE)

    session$setInputs(p_common_cohort = TRUE, apply_plan = 2L)
    html <- output$plan_design$html
    expect_match(html, "Own cohort", fixed = TRUE)
    expect_match(html, "<td>1</td>\\s*<td>2</td>\\s*<td>100</td>\\s*<td class=\"table-warning fw-bold\">0</td>", perl = TRUE)
    expect_match(html, "Interior visits missing from the planned rows: 2", fixed = TRUE)
    plan <- st()$plan
    spec <- plan$cands$specs[[1L]]
    expect_equal(lmmlab:::.app_expected_covariance(spec, d, plan$cohort_rows), 5L)

    session$setInputs(design_job = "j002", design_reference_visit = "3")
    html <- output$plan_design$html
    expect_match(html, "Support for spatial correlation", fixed = TRUE)
    expect_match(html, "Positive within-participant distances", fixed = TRUE)
    expect_match(html, "<td>ADY</td>\\s*<td>100</td>\\s*<td>0</td>", perl = TRUE)

    plan$eligible_rows["j002"] <- list(NULL)
    html <- as.character(lmmlab:::.app_plan_design(plan, st()$study, "j002", "3"))
    expect_match(html, "planned rows could not be previewed", fixed = TRUE)
  })
})

test_that("the GUI explains how a common cohort makes fitted observation sets comparable", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  d <- .time_components_data()
  d$ADY[2L] <- NA
  s <- lmm_session(d)
  s <- lmm_session_do(s, "roles", response = "Y", subject = "ID", time_cat = "VISIT")
  s <- lmm_session_do(s, "model", time = "cat")
  s <- lmm_session_do(s, "structures", space = "marginal", resid = c("AR1", "SP_EXP"),
                      correlation_time = c(SP_EXP = "ADY"), variance_by = "VISIT")

  shiny::testServer(lmmlab:::.app_server(s), {
    .complete_test_goal(session)
    session$setInputs(p_mode = "choose", p_engines = "nlme", p_max = 200,
                      p_common_cohort = FALSE, apply_plan = 1L)
    expect_match(output$plan_out$html, "Some planned fits use different observations", fixed = TRUE)
    expect_match(output$plan_out$html, "ADY", fixed = TRUE)

    plan <- st()$plan
    plan$eligible_rows[[1L]] <- setdiff(plan$eligible_rows[[1L]], "1")
    plan$jobs$n_obs[1L] <- plan$jobs$n_obs[2L]
    html <- as.character(lmmlab:::.app_plan_preview(plan, st()$study))
    expect_match(html, "Some planned fits use different observations", fixed = TRUE)

    session$setInputs(run_fit = 1L, c_crit = "BIC", c_corr = 2)
    session$setInputs(apply_compare = 1L)
    expect_equal(nrow(st()$cmp$groups), 2L)
    expect_match(output$cmp_table$html, "The fitted observation sets differ", fixed = TRUE)

    session$setInputs(p_common_cohort = TRUE, apply_plan = 2L)
    expect_match(output$plan_out$html, "Observations lost to intersection", fixed = TRUE)
    expect_match(output$plan_out$html, "1 (0.2%)", fixed = TRUE)
    expect_match(output$plan_out$html, "Participants lost to intersection", fixed = TRUE)
    expect_false(grepl("Some planned fits use different observations", output$plan_out$html, fixed = TRUE))
    session$setInputs(run_fit = 2L)
    session$setInputs(apply_compare = 2L)
    expect_equal(nrow(st()$cmp$groups), 1L)
    expect_false(grepl("Comparison groups", output$cmp_table$html, fixed = TRUE))

    set <- st()$set
    j <- set$table$job[2L]
    set$fits[[j]]$frame$.row[1L] <- "2"
    cmp <- lmm_compare(set)
    expect_equal(nrow(cmp$groups), 2L)
    expect_equal(length(unique(cmp$groups$nobs)), 1L)
    html <- as.character(lmmlab:::.app_comparison_groups(cmp))
    expect_match(html, "The fitted observation sets differ", fixed = TRUE)

    set$fits[[j]]$frame$.row <- NULL
    html <- as.character(lmmlab:::.app_comparison_groups(lmm_compare(set)))
    expect_match(html, "Their sample match cannot be verified", fixed = TRUE)
    expect_false(grepl("The fitted observation sets differ", html, fixed = TRUE))
  })
})

test_that("the GUI walkthrough contains a standalone guide for each model and the comparison", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  guide <- htmltools::tagQuery(lmmlab:::.app_ui())$find(".lmm-component-walkthrough")$selectedTags()
  expect_length(guide, 1L)
  html <- as.character(guide[[1L]])
  expect_match(html, "Step-by-step examples: visit and time", fixed = TRUE)
  sections <- strsplit(html, '<details class="mb-3" name="component-time-models"', fixed = TRUE)[[1L]][-1L]
  expect_length(sections, 6L)
  fields <- c("1 Data", "2 Roles", "3 Model", "4 Structures", "5 Plan and fit", "6 Compare and select",
              "Use these data", "Apply roles", "Apply model", "Model spaces to search",
              "Random slope time", "Spatial correlation time", "Residual variance by (nlme)",
              "Build the candidate list", "Make the plan")
  for (section in sections) {
    missing <- fields[!vapply(fields, grepl, logical(1), x = section, fixed = TRUE)]
    expect_identical(missing, character())
  }
})

test_that("each GUI recipe produces the stated candidates and fit plan", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  example <- lmmlab:::.example_data("component_times")
  expect_equal(example$data$TIMEDEV, example$data$ADY - example$data$PLANNED_DAY)
  shiny::testServer(lmmlab:::.app_server(), {
    .complete_test_goal(session)
    session$setInputs(src = "example", df_example = "component_times", use_data = 1L)
    session$setInputs(r_response = "Y", r_subject = "ID", r_kind = "visit",
                      r_time_cat = "VISIT", apply_roles = 1L)
    session$setInputs(m_family = "gaussian", m_est = "REML", m_fixed = "Y ~ VISIT", apply_model = 1L)
    session$setInputs(s_space = "ranef", use_ranef_RI = TRUE, s_random_time = "WEEK", apply_struct = 1L)
    expect_match(as.character(output$cands_out$html), "Candidates kept: 0 of 1", fixed = TRUE)
    expect_match(as.character(output$cands_out$html), "requires a random slope", fixed = TRUE)
    expect_match(as.character(output$fit_gate$html), "Go to Structures", fixed = TRUE)

    check <- function(step, formula, space, g = character(), r = character(),
                      week = "", actual = "", variance = "") {
      session$setInputs(m_fixed = formula, apply_model = step)
      session$setInputs(s_space = space, use_ranef_RI = "RI" %in% g,
                        use_ranef_RI_SLOPE_UN = "RI_SLOPE_UN" %in% g,
                        use_cov_AR1 = "AR1" %in% r, use_cov_SP_EXP = "SP_EXP" %in% r,
                        s_random_time = week, s_correlation_time = actual,
                        s_variance_by = variance, apply_struct = step)
      candidates <- st()$cands
      expect_true(all(candidates$table$status == "kept"))
      expect_setequal(stats::na.omit(candidates$table$ranef), g)
      expect_setequal(stats::na.omit(candidates$table$resid), r)
      session$setInputs(p_mode = "choose", p_engines = "nlme", p_max = 200, apply_plan = step)
      expect_equal(st()$plan$n_fits, max(1L, length(r)))
      candidates
    }

    slope <- check(2L, "Y ~ BASE + ACTARM * VISIT", "ranef", g = "RI_SLOPE_UN", week = "WEEK")
    expect_identical(slope$specs[[1L]]$time$random_var, "WEEK")
    check(3L, "Y ~ BASE * VISIT + ACTARM * VISIT + TIMEDEV", "ranef", g = "RI")
    marginal <- "Y ~ BASE * VISIT + ACTARM * VISIT"
    check(4L, marginal, "marginal", r = "AR1", variance = "VISIT")
    check(5L, marginal, "marginal", r = "SP_EXP", actual = "ADY", variance = "VISIT")
    mixed <- check(6L, "Y ~ VISIT", "mixed", g = "RI_SLOPE_UN", r = "SP_EXP",
                   week = "WEEK", actual = "ADY", variance = "VISIT")
    expect_identical(mixed$specs[[1L]]$time$random_var, "WEEK")
    expect_identical(mixed$specs[[1L]]$time$correlation_var, "ADY")
    candidates <- check(7L, marginal, "marginal", r = c("AR1", "SP_EXP"), actual = "ADY", variance = "VISIT")
    times <- setNames(lapply(candidates$specs, function(spec) spec$time), candidates$table$resid)
    expect_null(times$AR1$correlation_var)
    expect_identical(times$SP_EXP$correlation_var, "ADY")
    expect_true(all(vapply(times, function(time) identical(time$variance_by, "VISIT"), TRUE)))
    expect_match(as.character(output$structures_gate$html), 'value="ADY" selected', fixed = TRUE)
  })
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
