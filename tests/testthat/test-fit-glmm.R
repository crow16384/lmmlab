skip_if_not_installed("lme4"); skip_if_not_installed("glmmTMB"); skip_if_not_installed("nlme")

sl <- sleep_study(); sd <- sl$data_obj$data
bs <- binary_study()
fit1 <- function(spec, study, e) suppressWarnings(suppressMessages(lmm_fit(spec, study, e)))
rel_gap <- function(a, b) max(abs(a - b)) / max(abs(a))

test_that("LMM random effects: lme4, glmmTMB and nlme give one model (logLik, IC, V, G)", {
  for (g in c("RI", "RI_SLOPE_UN")) {
    sp <- lmm_spec(sl, ranef = g)
    f <- lapply(c(lme4 = "lme4", glmmTMB = "glmmTMB", nlme = "nlme"), function(e) fit1(sp, sl, e))
    for (e in names(f)) {
      expect_equal(f[[e]]$status, "ok", info = paste(g, e))
      expect_equal(f[[e]]$npar_cov, f[[e]]$npar_cov_registry, info = paste(g, e))
    }
    expect_equal(f$lme4$logLik, f$glmmTMB$logLik, tolerance = 1e-6)
    expect_equal(f$lme4$logLik, f$nlme$logLik, tolerance = 1e-6)
    expect_equal(f$lme4$ic, f$glmmTMB$ic, tolerance = 1e-6)
    expect_equal(f$lme4$ic, f$nlme$ic, tolerance = 1e-6)
    expect_equal(f$lme4$coef$estimate, f$nlme$coef$estimate, tolerance = 1e-4)
    expect_equal(f$glmmTMB$coef$estimate, f$nlme$coef$estimate, tolerance = 1e-4)
    mn <- lmm_cov_matrices(f$nlme)
    for (e in c("lme4", "glmmTMB")) {
      me <- lmm_cov_matrices(f[[e]])
      expect_equal(names(me), names(mn))
      expect_lt(max(vapply(names(me), function(s) rel_gap(me[[s]]$V, mn[[s]]$V), numeric(1))), 1e-4, label = paste(g, e, "V vs nlme"))
      expect_lt(max(vapply(me, function(m) max(abs(m$Z %*% m$G %*% t(m$Z) + m$R - m$V)), numeric(1))), 1e-8, label = paste(e, "ZGZ'+R"))
      expect_lt(rel_gap(me[[1L]]$G, mn[[1L]]$G), 1e-4, label = paste(g, e, "G"))
    }
    expect_true(all(is.na(f$lme4$coef$df)))
    expect_match(f$lme4$df_method, "no df"); expect_match(f$glmmTMB$df_method, "Wald")
  }
  # residuals: conditional equal across engines, marginal equal to y - X beta
  sp <- lmm_spec(sl, ranef = "RI_SLOPE_UN")
  rc <- lapply(c("lme4", "glmmTMB", "nlme"), function(e) lmm_residuals(fit1(sp, sl, e), "conditional")$residual)
  expect_equal(rc[[1L]], rc[[3L]], tolerance = 1e-3); expect_equal(rc[[2L]], rc[[3L]], tolerance = 1e-3)
})

test_that("uncorrelated slope: glmmTMB REML boundary fit is flagged, ML agrees everywhere", {
  sp <- lmm_spec(sl, ranef = "RI_SLOPE_DIAG")
  a <- fit1(sp, sl, "lme4"); n <- fit1(sp, sl, "nlme"); t <- fit1(sp, sl, "glmmTMB")
  expect_equal(c(a$status, n$status), c("ok", "ok"))
  expect_equal(a$logLik, n$logLik, tolerance = 1e-6)
  expect_equal(t$status, "nonconverged")
  expect_true(is.na(t$logLik)); expect_true(is.na(t$ic[["AIC"]]))
  expect_true(any(grepl("pdHess", t$reasons$text)))
  expect_equal(lmm_coef(t)$term, lmm_coef(a)$term)          # the record is still complete
  ml <- lmm_spec(sl, ranef = "RI_SLOPE_DIAG", estimation = "ML")
  f <- lapply(c("lme4", "glmmTMB", "nlme"), function(e) fit1(ml, sl, e))
  expect_equal(vapply(f, function(x) x$status, ""), rep("ok", 3))
  expect_equal(f[[1L]]$ic, f[[2L]]$ic, tolerance = 1e-6); expect_equal(f[[1L]]$ic, f[[3L]]$ic, tolerance = 1e-6)
  expect_equal(f[[1L]]$ic[["k"]], 2 + 3)                    # ML: fixed + covariance (2 variances + sigma)
  # G of `(x || g)` is assembled from two lme4 components; V must still equal nlme's
  mats <- lapply(f, lmm_cov_matrices)
  for (i in 1:2) {
    expect_lt(max(vapply(names(mats[[i]]), function(s) rel_gap(mats[[i]][[s]]$V, mats[[3L]][[s]]$V), numeric(1))), 1e-4)
    expect_equal(unname(mats[[i]][[1L]]$G[1L, 2L]), 0)
    expect_gt(mats[[i]][[1L]]$G[2L, 2L], 0)
  }
})

test_that("natural boundary fit: random intercept without between-subject variance", {
  d <- do.call(rbind, lapply(seq_len(16), function(i) data.frame(id = i, t = 0:3, y = 10 + 2 * (0:3) + (1 + 0.15 * i) * c(1, -1, -1, 1))))
  d$y <- d$y + rep(c(0.3, -0.2, 0.1, -0.2), 16) * ((rep(1:16, each = 4) %% 2) * 2 - 1)
  st <- lmm_roles(d, response = "y", subject = "id", time_cont = "t")
  sp <- lmm_spec(st, ranef = "RI")
  tm <- fit1(sp, st, "glmmTMB")
  expect_equal(tm$status, "singular")
  expect_true(any(grepl("boundary", tm$reasons$text)))
  expect_true(is.finite(tm$logLik))                          # a singular fit is still a fit with numbers
  lm <- fit1(sp, st, "lme4")
  expect_true(any(lm$reasons$level == "singular"))
  expect_false(any(grepl("^optimizer", lm$reasons$text[lm$reasons$level == "singular"])))
  expect_equal(lm$logLik, tm$logLik, tolerance = 1e-5)
})

test_that("binary GLMM (binomial, logit): lme4 and glmmTMB agree; response-scale outputs", {
  sp <- lmm_spec(bs)
  a <- fit1(sp, bs, "lme4"); b <- fit1(sp, bs, "glmmTMB")
  for (f in list(a, b)) {
    expect_equal(f$status, "ok"); expect_equal(f$npar_cov, 1L); expect_equal(f$npar_cov_registry, 1L)
    expect_match(f$ic_rule, "^ML")
    expect_equal(unname(c(f$ic[["k"]], f$ic[["n"]])), c(3, 180))
    expect_equal(f$ic[["AIC"]], -2 * f$logLik + 2 * 3)
  }
  expect_equal(a$logLik, b$logLik, tolerance = 1e-5); expect_equal(a$coef$estimate, b$coef$estimate, tolerance = 5e-3)
  d <- bs$data_obj$data
  for (f in list(a, b)) {
    xb <- f$coef$estimate[1L] + f$coef$estimate[2L] * d$Days[match(f$frame$.row, rownames(d))]
    expect_equal(f$frame$fitted, stats::plogis(xb), tolerance = 1e-8)              # population-level mean, response scale
    expect_equal(lmm_residuals(f, "marginal")$residual, f$frame$observed - stats::plogis(xb), tolerance = 1e-8)
    rc <- lmm_residuals(f, "conditional")$residual
    expect_equal(rc, as.numeric(stats::residuals(f$native, type = "response")))
    expect_equal(lmm_residuals(f, "pearson")$residual, as.numeric(stats::residuals(f$native, type = "pearson")))
    expect_error(lmm_residuals(f, "cholesky"), class = "lmmlab_not_available")
    m <- lmm_cov_matrices(f, "308")[[1L]]
    expect_null(m$V); expect_null(m$R); expect_equal(dim(m$G), c(1L, 1L)); expect_equal(dim(m$Z), c(10L, 1L))
    expect_true(all(is.na(f$coef$df))); expect_match(f$df_method, "Wald z")
  }
  # adaptive quadrature changes the likelihood and is recorded as ML with the same k
  a10 <- fit1(lmm_spec(bs, nagq = 10), bs, "lme4")
  expect_false(isTRUE(all.equal(a10$logLik, a$logLik, tolerance = 1e-8)))
  expect_equal(a10$ic[["k"]], a$ic[["k"]])
  # link function is honoured
  pr <- fit1(lmm_spec(bs, link = "probit"), bs, "lme4")
  expect_equal(pr$status, "ok")
  expect_equal(pr$frame$fitted[1L], stats::pnorm(pr$coef$estimate[1L] + pr$coef$estimate[2L] * d$Days[match(pr$frame$.row[1L], rownames(d))]), tolerance = 1e-8)
})

test_that("count and positive families: parameter counts follow the dispersion rule", {
  cs <- count_study()
  fx <- ~ YEAR + HEIGHT
  p <- lapply(c("lme4", "glmmTMB"), function(e) fit1(lmm_spec(cs, family = "poisson", fixed = fx), cs, e))
  expect_equal(vapply(p, function(x) x$npar_cov, 0L), c(1L, 1L))
  expect_equal(p[[1L]]$logLik, p[[2L]]$logLik, tolerance = 1e-5)
  nb <- lapply(c("lme4", "glmmTMB"), function(e) fit1(lmm_spec(cs, family = "nbinom2", fixed = fx), cs, e))
  expect_equal(vapply(nb, function(x) x$npar_cov, 0L), c(2L, 2L))                    # random-intercept variance + theta
  expect_equal(vapply(nb, function(x) x$npar_cov_registry, 0L), c(2L, 2L))
  expect_lt(abs(nb[[1L]]$logLik - nb[[2L]]$logLik), 0.5)
  gm <- lapply(c("lme4", "glmmTMB"), function(e) fit1(lmm_spec(sl, family = "Gamma", ranef = "RI_SLOPE_UN"), sl, e))
  expect_equal(vapply(gm, function(x) x$npar_cov, 0L), c(4L, 4L))
  expect_equal(gm[[1L]]$coef$estimate, gm[[2L]]$coef$estimate, tolerance = 5e-3)
  expect_gt(abs(gm[[1L]]$logLik - gm[[2L]]$logLik), 1)                                # not comparable across engines
  d <- lme4::cbpp; d$prop <- (d$incidence + 0.5) / (d$size + 1); d$per <- as.numeric(d$period)
  bst <- lmm_roles(d, response = "prop", subject = "herd", time_cont = "per")
  b <- fit1(lmm_spec(bst), bst, "glmmTMB")
  expect_equal(b$npar_cov, 2L); expect_equal(b$npar_cov, b$npar_cov_registry)
  expect_true(is.finite(b$logLik))
  expect_equal(lmm_fit(lmm_spec(bst), bst)$engine, "glmmTMB")                         # the only engine for beta: default
})

test_that("glmmTMB marginal fit on fev_data: false convergence is flagged, numbers equal mmrm", {
  fev <- fev_study(); sp <- lmm_spec(fev, resid = "CS")
  tm <- fit1(sp, fev, "glmmTMB"); mm <- fit1(sp, fev, "mmrm")
  expect_equal(mm$status, "ok")
  expect_true(tm$status %in% c("ok", "nonconverged"))
  expect_equal(tm$logLik, mm$logLik, tolerance = 1e-6)
  expect_equal(tm$ic, mm$ic, tolerance = 1e-6)
  expect_equal(tm$coef$estimate, mm$coef$estimate, tolerance = 1e-3)
  expect_equal(tm$npar_cov, 2L)
  a <- lmm_cov_matrices(tm, c("PT1", "PT2")); b <- lmm_cov_matrices(mm, c("PT1", "PT2"))
  expect_lt(max(vapply(names(a), function(s) rel_gap(a[[s]]$V, b[[s]]$V), numeric(1))), 1e-3)
  fr <- tm$frame; expect_equal(fr$fitted, mm$frame$fitted, tolerance = 1e-3)
  sp2 <- lmm_spec(lmm_roles(fev, time_cat = "AVISIT"), resid = "SP_EXP")
  tp <- fit1(sp2, fev, "glmmTMB")
  expect_error(lmm_cov_matrices(tp), class = "lmmlab_not_available")
})

test_that("a flagged glmmTMB fit keeps usable numbers and says why", {
  fev <- fev_study()
  tm <- fit1(lmm_spec(fev), fev, "glmmTMB")                 # UN: false convergence (8) at stage 0
  expect_equal(tm$status, "nonconverged")
  expect_true(any(grepl("false convergence", tm$reasons$text)))
  expect_false(any(duplicated(tm$reasons)))
  expect_equal(tm$logLik, -1715.0411, tolerance = 1e-6)
  expect_equal(tm$npar_cov, 10L)
})

test_that("glmmTMB marginal on numeric time only: pseudo-visit keeps V and Cholesky finite", {
  # 2026-12 Loblolly defect: frame$visit stayed NA, .cov_tmb matched all rows to NA block entries
  lob <- as.data.frame(datasets::Loblolly); lob$Seed <- as.character(lob$Seed)
  st <- lmm_roles(lmm_data(lob, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
  f <- fit1(lmm_spec(st, resid = "VC"), st, "glmmTMB")
  expect_equal(f$status, "ok")
  expect_identical(f$time_levels, as.character(sort(unique(lob$age))))
  expect_false(any(vapply(lmm_cov_matrices(f), function(m) anyNA(m$V), TRUE)))
  expect_true(all(is.finite(lmm_residuals(f, "cholesky")$residual)))
})

test_that("pool_engines=TRUE compares Gaussian fits across engines and dedups duplicates", {
  lob <- as.data.frame(datasets::Loblolly); lob$Seed <- as.character(lob$Seed)
  st <- lmm_roles(lmm_data(lob, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
  plan <- lmm_plan(lmm_candidates(st, space = "marginal", resid = "VC"), engines = c("nlme", "glmmTMB"))
  cmp <- lmm_compare(lmm_fit_all(plan, st), pool_engines = TRUE)   # crashed: missing value where TRUE/FALSE needed
  tb <- cmp$table
  expect_equal(nrow(cmp$groups), 1L)
  expect_equal(sum(!is.na(tb$equivalent_to)), 1L)
  expect_equal(unique(tb$equivalent_to[!is.na(tb$equivalent_to)]), tb$job[tb$recommended])
  expect_equal(sum(!is.na(tb$rank)), 1L)
})
