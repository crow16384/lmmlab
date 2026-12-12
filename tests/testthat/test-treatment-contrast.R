test_that("FEV visit contrasts preserve MMRM inference and adjust the requested family", {
  skip_if_not_installed("mmrm")
  skip_if_not_installed("emmeans")
  study <- fev_study()
  fit <- lmm_fit(lmm_spec(study, resid = "CS"), study, "mmrm")
  visits <- c("VIS4", "VIS1", "unknown", "VIS2")
  result <- lmm_treatment_contrast(fit, "TRT", "PBO", visits = visits, level = .90)
  reference <- lmm_visit_contrast(fit, "VIS4", "TRT", "PBO", level = .90)
  columns <- c("estimate", "se", "df", "lower", "upper", "p.value")
  expect_equal(result$contrast[1, columns], reference$contrast[columns])
  expect_identical(result$df_method, reference$df_method)
  expect_identical(result$contrast$visit, visits)
  expect_match(result$contrast$reason[3L], "did not occur")
  expect_equal(result$contrast$p.holm, p.adjust(result$contrast$p.value, "holm", n = 4L))
  expect_equal(result$numeric_covariates$FEV1_BL, mean(study$data_obj$data[fit$frame$.row, "FEV1_BL"]))

  gls <- lmm_fit(lmm_spec(study, resid = "CS"), study, "nlme")
  gls$contrast_data <- NULL # A fit record saved before treatment contrasts were introduced.
  older <- lmm_treatment_contrast(gls, "TRT", "PBO", visits = "VIS4", study = study)
  expect_equal(older$contrast$estimate, reference$contrast$estimate, tolerance = 1e-5)
  expect_identical(older$df_method, "residual (N - p)")
})

test_that("numeric contrasts use shared support and linear slope differences", {
  skip_if_not_installed("mmrm")
  skip_if_not_installed("emmeans")
  skip_if_not_installed("lme4")
  study <- fev_study()
  for (engine in c("nlme", "lme4")) {
    fit <- lmm_fit(lmm_spec(study, ranef = "RI", time = "cont"), study, engine)
    slopes <- lmm_treatment_contrast(fit, "TRT", "PBO", mode = "slopes")
    reverse <- lmm_treatment_contrast(fit, "PBO", "TRT", mode = "slopes")
    coef <- stats::setNames(fit$coef$estimate, fit$coef$term)
    expect_equal(slopes$contrast$estimate, unname(coef["ARMCDTRT:VISITN"]))
    expect_equal(reverse$contrast$estimate, -slopes$contrast$estimate)
    expect_equal(slopes$slopes$estimate[match(c("TRT", "PBO"), slopes$slopes$group)],
                 unname(coef["VISITN"] + c(coef["ARMCDTRT:VISITN"], 0)))

    times <- lmm_treatment_contrast(fit, "TRT", "PBO", mode = "times", times = c(3.2, 0, 2.5))
    expect_equal(times$contrast$estimate, unname(coef["ARMCDTRT"] + c(3.2, NA, 2.5) * coef["ARMCDTRT:VISITN"]))
    expect_match(times$contrast$reason[2L], "Outside the shared observed time range")
  }
  common <- lmm_fit(lmm_spec(study, ranef = "RI", time = "cont", interaction = FALSE), study, "nlme")
  expect_error(lmm_treatment_contrast(common, "TRT", "PBO", mode = "slopes"), "common slope")
  curved <- lmm_fit(lmm_spec(study, ranef = "RI", time = "cont",
                             fixed = FEV1 ~ ARMCD * (VISITN + I(VISITN^2)) + FEV1_BL), study, "nlme")
  expect_error(lmm_treatment_contrast(curved, "TRT", "PBO", mode = "slopes"), "nonlinear")
})

test_that("binary mixed model contrasts agree with direct emmeans on the logit scale", {
  skip_if_not_installed("emmeans")
  skip_if_not_installed("lme4")
  skip_if_not_installed("glmmTMB")
  set.seed(601)
  d <- expand.grid(visit = factor(c("Baseline", "Follow-up")), id = factor(seq_len(160)))
  d$arm <- factor(ifelse(as.integer(d$id) %% 2L, "Treatment", "Control"))
  eta <- -.9 + .55 * (d$arm == "Treatment") + .3 * (d$visit == "Follow-up") +
    rnorm(nlevels(d$id), sd = 1.1)[d$id]
  d$event <- rbinom(nrow(d), 1L, plogis(eta))
  study <- lmm_roles(d, response = "event", subject = "id", group = "arm", time_cat = "visit")
  spec <- lmm_spec(study, family = "binomial", link = "logit", ranef = "RI")
  for (engine in c("lme4", "glmmTMB")) {
    fit <- suppressWarnings(lmm_fit(spec, study, engine))
    actual <- lmm_treatment_contrast(fit, "Treatment", "Control", visits = "Follow-up")
    means <- emmeans::emmeans(fit$native, "arm", by = "visit", at = list(visit = "Follow-up"))
    direct <- summary(pairs(means, reverse = TRUE), infer = c(TRUE, TRUE), type = "link")
    expect_identical(actual$scale, "log odds")
    expect_true(actual$conditional)
    expect_equal(actual$contrast$estimate, direct$estimate)
    expect_equal(actual$contrast$se, direct$SE)
    expect_equal(actual$contrast$lower, direct$asymp.LCL)
    expect_equal(actual$contrast$upper, direct$asymp.UCL)
    expect_equal(actual$contrast$p.value, direct$p.value)
  }
})

test_that("Treatment contrast controls use the selected fit and clear stale results", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  skip_if_not_installed("mmrm")
  skip_if_not_installed("emmeans")
  data <- as.data.frame(mmrm::fev_data)
  data$FEV1[data$ARMCD == "TRT" & data$AVISIT == "VIS3"] <- NA
  app <- lmm_session(data)
  app <- lmm_session_do(app, "roles", response = "FEV1", subject = "USUBJID", group = "ARMCD",
                        time_cat = "AVISIT", time_cont = "VISITN", baseline = "FEV1_BL")
  study <- app$state$study
  cat <- lmm_fit(lmm_spec(study, resid = "CS", interaction = FALSE), study, "mmrm")
  num <- lmm_fit(lmm_spec(study, ranef = "RI", time = "cont", interaction = FALSE), study, "nlme")
  app$state$sel <- list(fit = list(categorical = cat, numeric = num))
  shiny::testServer(lmmlab:::.app_server(app), {
    expect_match(output$treatment_contrasts_gate$html, "Treatment contrasts")
    expect_match(output$tc_controls$html, "TRT")
    expect_match(output$tc_controls$html, "PBO")
    session$setInputs(tc_model = "categorical", tc_mode = "visits", tc_treatment = "TRT",
                      tc_reference = "PBO", tc_visits = c("VIS3", "VIS4"), tc_level = 95)
    expect_match(output$tc_points$html, "VIS3")
    expect_null(tc_result())
    journal <- S()$journal
    session$setInputs(tc_run = 1)
    expect_match(output$tc_table, "No fitted observations for TRT")
    expect_equal(tc_result()$contrast$p.holm[2L], 2 * tc_result()$contrast$p.value[2L])
    expect_identical(S()$journal, journal)
    session$setInputs(tc_visits = "VIS4")
    expect_null(tc_result())
    session$setInputs(tc_run = 2)
    expect_true(is.finite(tc_result()$contrast$estimate))
    session$setInputs(tc_model = "numeric")
    expect_null(tc_result())
    session$setInputs(tc_mode = "times", tc_times = "2.5, 0")
    expect_match(output$tc_points$html, "model estimate")
    expect_match(output$tc_range, "[1, 4]", fixed = TRUE)
    session$setInputs(tc_run = 3)
    expect_match(output$tc_table, "Outside the shared observed time range")
    session$setInputs(tc_mode = "slopes")
    expect_null(tc_result())
    expect_match(output$tc_points$html, "common slope")
  })
})
