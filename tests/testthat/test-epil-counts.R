test_that("epil count models match direct fits and simulation diagnostics", {
  skip_if_not_installed("MASS")
  skip_if_not_installed("lme4")
  skip_if_not_installed("glmmTMB")

  epil <- MASS::epil
  epil$visit <- as.numeric(epil$period)
  epil$subject <- factor(epil$subject)
  study <- lmm_roles(epil, response = "y", subject = "subject", time_cont = "visit",
                     group = "trt", covariates = c("lbase", "lage"))
  formula <- y ~ trt + lbase + lage + visit + (1 | subject)
  engines <- c("lme4", "glmmTMB")
  aic <- matrix(NA_real_, 2L, 2L, dimnames = list(c("poisson", "nbinom2"), engines))
  for (family in rownames(aic)) {
    candidates <- lmm_candidates(study, family = family, space = "ranef", ranef = "RI",
                                 fixed = ~ trt + lbase + lage + visit)
    fits <- lmm_fit_all(lmm_plan(candidates, engines = engines, study = study), study)
    for (record in fits$fits) {
      engine <- record$engine
      info <- paste(engine, family)
      expect_true(record$status %in% c("ok", "warning"), info = paste(info, record$reasons$text))
      native <- if (engine == "lme4") {
        if (family == "poisson") lme4::glmer(formula, epil, family = stats::poisson()) else lme4::glmer.nb(formula, epil)
      } else {
        glmmTMB::glmmTMB(formula, epil, family = if (family == "poisson") stats::poisson() else glmmTMB::nbinom2())
      }

      ids <- rownames(stats::model.frame(native))
      expect_identical(record$frame$.row, ids, info = info)
      expect_identical(ids, rownames(epil), info = info)
      expect_equal(record$n_subjects, 59L, info = info)
      expect_equal(record$logLik, as.numeric(stats::logLik(native)), tolerance = 1e-7, info = info)
      expect_equal(unname(record$ic["AIC"]), stats::AIC(native), tolerance = 1e-7, info = info)

      coef <- summary(native)$coefficients
      if (engine == "glmmTMB") coef <- coef$cond
      expect_identical(record$coef$term, rownames(coef), info = info)
      expect_equal(record$coef$estimate, unname(coef[, "Estimate"]), tolerance = 1e-5, info = info)
      expect_equal(record$coef$se, unname(coef[, "Std. Error"]), tolerance = 1e-5, info = info)

      dg <- lmm_diagnose(record, study, influence = "no", nsim = 250L)
      expect_identical(dg$residuals$.row, ids, info = info)
      expect_equal(dg$residuals$pearson, as.numeric(stats::residuals(native, type = "pearson")),
                   tolerance = 1e-5, info = info)
      rdf <- stats::nobs(native) - attr(stats::logLik(native), "df")
      expect_equal(dg$sim$pearson$ratio, sum(stats::residuals(native, type = "pearson")^2) / rdf,
                   tolerance = 1e-5, info = info)

      sim <- if (engine == "lme4") {
        stats::simulate(native, nsim = 250L, seed = dg$sim$seed, use.u = FALSE)
      } else {
        stats::simulate(native, nsim = 250L, seed = dg$sim$seed)
      }
      sim <- as.matrix(sim[match(ids, rownames(sim)), , drop = FALSE])
      response <- epil[ids, "y"]
      expect_equal(dg$residuals$pred_pop, unname(rowMeans(sim)), info = info)
      expect_equal(dg$sim$zeros$observed, sum(response == 0L), info = info)
      expect_equal(dg$sim$zeros$simulated, unname(colSums(sim == 0L)), info = info)
      quantiles <- dg$residuals$quantile
      expect_true(all(quantiles >= rowMeans(sim < response) - 1e-12 &
                        quantiles <= rowMeans(sim <= response) + 1e-12), info = info)
      aic[family, engine] <- stats::AIC(native)
      message(sprintf("epil %s: %d rows, AIC %.2f, conditional Pearson dispersion %.3f",
                      info, length(ids), aic[family, engine], dg$sim$pearson$ratio))
    }
  }
  expect_true(all(aic["poisson", ] - aic["nbinom2", ] > 50))
})
