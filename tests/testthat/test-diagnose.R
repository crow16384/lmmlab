skip_if_not_installed("lme4"); skip_if_not_installed("glmmTMB"); skip_if_not_installed("nlme"); skip_if_not_installed("ggplot2")

quiet <- function(x) suppressWarnings(suppressMessages(x))
fev <- fev_study(); sl <- sleep_study()
f_un <- quiet(lmm_fit(lmm_spec(fev), fev, "mmrm"))
f_sl <- lapply(c(nlme = "nlme", lme4 = "lme4", glmmTMB = "glmmTMB"), function(e) quiet(lmm_fit(lmm_spec(sl, ranef = "RI_SLOPE_UN"), sl, e)))
d_fev <- quiet(lmm_diagnose(f_un, fev))
d_sl <- lapply(f_sl, function(f) quiet(lmm_diagnose(f, sl)))

test_that("fixed-effect covariance and BLUPs: same numbers from every engine", {
  for (e in names(f_sl)) {
    v <- lmm_vcov(f_sl[[e]])
    expect_equal(rownames(v), f_sl[[e]]$coef$term, info = e)
    expect_equal(sqrt(diag(v)), setNames(f_sl[[e]]$coef$se, f_sl[[e]]$coef$term), tolerance = 1e-6, info = e)
  }
  expect_equal(lmm_vcov(f_sl$lme4), lmm_vcov(f_sl$nlme), tolerance = 5e-3, ignore_attr = TRUE)
  v <- lmm_vcov(f_un); expect_equal(dim(v), c(9L, 9L)); expect_equal(sqrt(diag(v)), setNames(f_un$coef$se, f_un$coef$term), tolerance = 1e-6)
  b <- lapply(f_sl, lmm_ranef)
  for (x in b) { expect_equal(dim(x), c(18L, 3L)); expect_equal(x$subject, sort(x$subject)) }
  ref <- lme4::ranef(quiet(lme4::lmer(Reaction ~ Days + (Days | Subject), lme4::sleepstudy)))$Subject
  expect_equal(b$lme4[["(Intercept)"]], unname(ref[b$lme4$subject, "(Intercept)"]), tolerance = 1e-4)
  expect_equal(b$nlme[["Days"]], b$lme4[["Days"]], tolerance = 5e-3)
  expect_equal(b$glmmTMB[["(Intercept)"]], b$lme4[["(Intercept)"]], tolerance = 5e-3)
  diag2 <- quiet(lmm_fit(lmm_spec(sl, ranef = "RI_SLOPE_DIAG"), sl, "lme4"))      # `||`: two lme4 components
  expect_equal(dim(lmm_ranef(diag2)), c(18L, 3L))
  expect_error(lmm_ranef(f_un), class = "lmmlab_not_available")
  expect_error(lmm_vcov("x"), class = "lmmlab_bad_arg")
})

test_that("diagnose: argument checks", {
  bs <- binary_study(); g <- quiet(lmm_fit(lmm_spec(bs), bs, "lme4"))
  expect_identical(quiet(lmm_diagnose(g, bs, influence = "no"))$kind, "glmm")  # non-Gaussian fits are diagnosed by simulation
  expect_identical(d_fev$kind, "lmm")
  expect_error(lmm_diagnose(f_un, sl), class = "lmmlab_hash_mismatch")
  expect_error(lmm_diagnose(f_un, influence = "yes"), class = "lmmlab_bad_arg")
  expect_error(lmm_diagnose(f_un, fev, max_subjects = 5L, influence = "yes"), class = "lmmlab_plan_cap")
  bad <- f_un; bad$status <- "error"; bad$native <- NULL
  expect_error(lmm_diagnose(bad), class = "lmmlab_bad_arg")
  d0 <- quiet(lmm_diagnose(f_un))                                              # no study: no influence, no group
  expect_null(d0$influence); expect_match(d0$influence_note, "needs `study`"); expect_false("group" %in% names(d0$residuals))
  expect_true("group" %in% names(d_fev$residuals))
  expect_null(quiet(lmm_diagnose(f_un, fev, max_subjects = 5L))$influence)    # auto: above the cap, skipped, not an error
})

test_that("residual table, missingness and boundary flags", {
  r <- d_fev$residuals
  expect_equal(r$marginal, r$observed - r$fitted, tolerance = 1e-8)
  expect_equal(r$conditional, r$marginal)                                      # marginal model
  expect_equal(mean(r$cholesky), 0, tolerance = 0.05); expect_equal(stats::var(r$cholesky), 1, tolerance = 0.05)
  s <- d_sl$lme4$residuals
  expect_equal(s$fitted_cond, s$observed - s$conditional)
  expect_gt(max(abs(s$conditional - s$marginal)), 1)                           # random effects matter
  # observations by visit equal an independent count over the complete cases
  d <- mmrm::fev_data; cc <- d[stats::complete.cases(d[, c("FEV1", "ARMCD", "AVISIT", "FEV1_BL")]), ]
  m <- d_fev$missing$by_point
  expect_equal(m$n_obs, as.integer(table(cc$AVISIT))); expect_equal(m$point, levels(cc$AVISIT))
  expect_equal(d_fev$missing$rows_dropped, nrow(d) - nrow(cc)); expect_equal(d_fev$missing$n_subjects, f_un$n_subjects)
  expect_true(all(m$n_subjects <= d_fev$missing$n_subjects))
  expect_equal(d_sl$lme4$missing$by_point$n_obs, rep(18L, 10L)); expect_equal(d_sl$lme4$missing$rows_dropped, 0L)
  # boundary: a random intercept without between-subject variance
  d2 <- do.call(rbind, lapply(seq_len(16), function(i) data.frame(id = i, t = 0:3, y = 10 + 2 * (0:3) + (1 + 0.15 * i) * c(1, -1, -1, 1))))
  d2$y <- d2$y + rep(c(0.3, -0.2, 0.1, -0.2), 16) * ((rep(1:16, each = 4) %% 2) * 2 - 1)
  st <- lmm_roles(d2, response = "y", subject = "id", time_cont = "t")
  bd <- quiet(lmm_diagnose(quiet(lmm_fit(lmm_spec(st, ranef = "RI"), st, "lme4"))))$boundary
  expect_match(bd$note[bd$component == "sd((Intercept))"], "boundary")
  ok <- d_sl$lme4$boundary
  expect_true(all(is.na(ok$note))); expect_equal(ok$estimate[ok$component == "sd(residual)"], f_sl$lme4$varcomp$sigma)
  expect_equal(d_sl$nlme$boundary$component, d_sl$lme4$boundary$component)     # engines name the terms alike
  mm <- d_fev$boundary; expect_equal(mm$component[1:4], paste0("sd(", levels(factor(mmrm::fev_data$AVISIT)), ")"))
})

test_that("model against empirical covariance: known answers and detection of misfit", {
  cc <- d_fev$cov_compare
  expect_equal(dim(cc$model), c(4L, 4L)); expect_equal(rownames(cc$model), levels(factor(mmrm::fev_data$AVISIT)))
  r <- d_fev$residuals; v1 <- r$marginal[r$visit == "VIS1"]
  expect_equal(cc$empirical["VIS1", "VIS1"], mean(v1^2), tolerance = 1e-10)           # by hand
  expect_equal(cc$n_pairs["VIS1", "VIS1"], length(v1))
  v12 <- merge(r[r$visit == "VIS1", c("subject", "marginal")], r[r$visit == "VIS2", c("subject", "marginal")], by = "subject")
  expect_equal(cc$empirical["VIS1", "VIS2"], mean(v12$marginal.x * v12$marginal.y), tolerance = 1e-10)
  expect_equal(cc$empirical, t(cc$empirical)); expect_equal(cc$model, t(cc$model))
  expect_lt(cc$rel_diff, 0.06)
  # complete, balanced data: the unstructured model reproduces the empirical covariance; compound symmetry does not
  d <- mmrm::fev_data; full <- names(which(table(d$USUBJID[!is.na(d$FEV1)]) == 4)); d <- d[d$USUBJID %in% full, ]
  st <- lmm_roles(lmm_propose_roles(d), response = "FEV1")
  un <- quiet(lmm_diagnose(quiet(lmm_fit(lmm_spec(st), st, "mmrm"))))$cov_compare
  cs <- quiet(lmm_diagnose(quiet(lmm_fit(lmm_spec(st, resid = "CS"), st, "mmrm"))))$cov_compare
  expect_lt(un$rel_diff, 0.08); expect_gt(cs$rel_diff, 10 * un$rel_diff)
  expect_true(all(un$n_pairs == length(full)))
  expect_null(d_sl$lme4$cov_compare)                                                  # continuous time: no visit matrix
})

test_that("variogram and autocorrelation: independent recomputation", {
  rs <- quiet(lmm_diagnose(quiet(lmm_fit(lmm_spec(sl, ranef = "RI"), sl, "lme4"))))
  v <- rs$variogram; sig2 <- rs$fit$varcomp$sigma^2
  expect_equal(v$lag, 1:9); expect_equal(v$n, c(162, 144, 126, 108, 90, 72, 54, 36, 18))
  expect_equal(v$model, rep(sig2, 9), tolerance = 1e-6)                               # RI: 0.5 (V_ii + V_jj - 2 V_ij) = sigma^2
  r <- rs$residuals; one <- unlist(lapply(split(r$marginal[order(r$subject, r$time)], r$subject[order(r$subject, r$time)]),
                                          function(z) 0.5 * diff(z)^2))
  expect_equal(v$empirical[1L], mean(one), tolerance = 1e-8)                          # lag 1 by hand
  # random slope: the model semivariance grows with the lag
  v2 <- d_sl$lme4$variogram; expect_true(all(diff(v2$model) > 0)); expect_equal(v2$lag, 1:9)
  a <- d_sl$lme4$acf; rr <- d_sl$lme4$residuals; rr <- rr[order(rr$subject, rr$time), ]
  by <- split(rr$cholesky, rr$subject)
  x <- unlist(lapply(by, function(z) z[-length(z)])); y <- unlist(lapply(by, function(z) z[-1L]))
  expect_equal(a$acf[1L], sum(x * y) / sqrt(sum(x^2) * sum(y^2)), tolerance = 1e-10)
  expect_equal(a$bound, 1.96 / sqrt(a$n_pairs)); expect_equal(a$n_pairs[1L], 162L)
  expect_gt(a$acf[1L], a$bound[1L])                                                   # sleepstudy has serial correlation the model misses
  expect_lt(abs(d_fev$acf$acf[1L]), d_fev$acf$bound[1L])                              # fev UN: none
})

test_that("influence: hand-computed Cook's distance, engines agree, deterministic", {
  i <- d_sl$nlme$influence
  expect_equal(i$subject, sort(unique(as.character(sl$data_obj$data$Subject)))); expect_equal(nrow(i), 18L)
  # one refit by hand with nlme directly
  dd <- sl$data_obj$data; s <- "308"
  f <- nlme::lme(Reaction ~ Days, data = dd, random = ~ Days | Subject, method = "REML")
  fs <- nlme::lme(Reaction ~ Days, data = dd[dd$Subject != s, ], random = ~ Days | Subject, method = "REML")
  db <- nlme::fixef(f) - nlme::fixef(fs)
  cook <- as.numeric(t(db) %*% solve(vcov(f)) %*% db) / 2
  expect_equal(i$cook_beta[i$subject == s], cook, tolerance = 1e-5)
  expect_equal(i$dfbetas_max[i$subject == s], max(abs(db / sqrt(diag(vcov(f))))), tolerance = 1e-5)
  expect_equal(i$flag, i$cook_beta > 4 / 18)
  expect_true(all(i$cov_change >= 0, na.rm = TRUE))
  accepted <- c("ok", "warning", "singular")
  for (e in names(d_sl)) {                                                            # values exist exactly where the refit is trusted
    ie <- d_sl[[e]]$influence
    expect_equal(is.na(ie$cook_beta), !(ie$status %in% accepted), info = e)
    expect_equal(is.na(ie$cov_change), !(ie$status %in% accepted), info = e)
  }
  for (e in c("lme4", "glmmTMB")) {                                                   # engines agree wherever both refits are trusted
    ie <- d_sl[[e]]$influence; both <- !is.na(ie$cook_beta) & !is.na(i$cook_beta)
    expect_gte(sum(both), 15L)
    expect_equal(ie$cook_beta[both], i$cook_beta[both], tolerance = 5e-3, info = e)
    expect_equal(ie$cov_change[both], i$cov_change[both], tolerance = 5e-2, info = e)
  }
  expect_true(all(i$status == "ok"))                                                  # the ladder rescued the two refits nlminb leaves flagged
  again <- quiet(lmm_diagnose(f_sl$nlme, sl))$influence
  expect_identical(again, i)                                                          # nothing random
  expect_equal(nrow(d_fev$influence), f_un$n_subjects)
  expect_true(any(d_fev$influence$flag)); expect_true(all(d_fev$influence$cook_beta >= 0, na.rm = TRUE))
})

test_that("print shows every section", {
  o <- capture.output(print(d_fev))
  for (h in c("Convergence", "Variance components", "Observations by visit", "Model against empirical covariance",
              "Autocorrelation", "Influence of subjects")) expect_true(any(grepl(h, o, fixed = TRUE)), info = h)
  expect_true(any(grepl("flagged:", o)))
  expect_true(any(grepl("rows in the data 800, used 537, dropped 263", o)))
  o2 <- capture.output(print(d_sl$lme4)); expect_true(any(grepl("not available \\(continuous time", o2)))
  expect_true(any(grepl("cor\\(\\(Intercept\\), Days\\)", o2)))
  expect_output(print(quiet(lmm_diagnose(f_un))), "not run: needs `study`")
})

test_that("plots: every applicable plot builds from the diagnosis tables", {
  P1 <- lmm_plots(d_fev); P2 <- lmm_plots(d_sl$lme4)
  glmm_only <- c("q_qq", "q_hist", "q_fitted", "q_visit", "calibration", "binned", "dispersion", "zeros")
  shared <- c("profiles", "blup_qq", "blup_pairs", "G_matrix", "influence")
  lmm_names <- setdiff(names(lmmlab:::.diag_plots()), glmm_only)
  expect_setequal(names(P1), setdiff(lmm_names, c("blup_qq", "blup_pairs", "G_matrix")))
  expect_setequal(names(P2), setdiff(lmm_names, c("cov_heatmap", "cor_heatmap", "cov_diff")))
  expect_error(lmm_plot(d_fev, "q_qq"), "not available for Gaussian models", class = "lmmlab_not_available")
  for (p in c(P1, P2)) {
    expect_s3_class(p, "ggplot"); expect_silent(quiet(ggplot2::ggplot_build(p)))
    expect_identical(p$theme$legend.position, "bottom"); expect_match(p$labels$caption, "^lmmlab [0-9a-f]{8} \\| ")
  }
  b <- function(p, i = 1L) ggplot2::ggplot_build(p)$data[[i]]
  # data in the plots are the diagnosis tables
  q <- P1$qq; expect_equal(sort(b(q, 2L)$y), sort(d_fev$residuals$cholesky)); expect_equal(b(q, 2L)$x, stats::qnorm(stats::ppoints(nrow(d_fev$residuals))), tolerance = 1e-10) -> z
  expect_equal(b(P1$obs_pred, 2L)$y, d_fev$residuals$observed)
  rf <- P2$resid_fitted; expect_equal(levels(rf$data$type), c("marginal (y - X beta)", "conditional (y - X beta - Z b)"))
  expect_equal(nrow(rf$data), 360L)
  expect_equal(b(P1$influence, 3L)$y, d_fev$influence$cook_beta)
  expect_equal(b(P1$influence, 1L)$yintercept, 4 / nrow(d_fev$influence))
  v <- P2$variogram; expect_equal(v$data$empirical, d_sl$lme4$variogram$empirical)
  expect_equal(P2$acf$data$acf, d_sl$lme4$acf$acf)
  ph <- P1$cov_heatmap$data; expect_equal(levels(ph$panel), c("model", "empirical")); expect_equal(nrow(ph), 32L)
  expect_equal(range(P1$cor_heatmap$data$value, na.rm = TRUE) <= 1, c(TRUE, TRUE))
  dd <- P1$cov_diff$data; expect_equal(dd$value, as.numeric(d_fev$cov_compare$empirical - d_fev$cov_compare$model))
  expect_equal(nrow(P2$blup_qq$data), 36L); expect_equal(nrow(P2$blup_pairs$data), 18L)
  expect_equal(sort(unique(as.character(P1$profiles$data$group))), c("PBO", "TRT"))
  expect_true("FacetWrap" %in% class(P1$profiles$facet))
  expect_equal(levels(P1$matrices$data$panel), "V = R (marginal)"); expect_equal(levels(P2$matrices$data$panel), c("R (residual)", "V = Z G Z' + R"))
  expect_equal(dim(d_sl$lme4$fit$varcomp$G), c(2L, 2L)); expect_equal(nrow(P2$G_matrix$data), 4L)
  # deterministic
  expect_identical(b(lmm_plot(d_fev, "qq"), 2L), b(q, 2L))
})

test_that("plots: refusals, selection, drawing", {
  expect_error(lmm_plot(d_fev, "blup_qq"), class = "lmmlab_not_available")
  expect_error(lmm_plot(d_sl$lme4, "cov_heatmap"), class = "lmmlab_not_available")
  expect_error(lmm_plot(d_fev, "nope"), class = "lmmlab_bad_arg")
  expect_error(lmm_plot(d_fev, c("qq", "hist")), class = "lmmlab_bad_arg"); expect_error(lmm_plot("x", "qq"), class = "lmmlab_bad_arg")
  nin <- quiet(lmm_diagnose(f_un)); expect_error(lmm_plot(nin, "influence"), "influence was not run")
  expect_match(lmm_plot(d_fev, "matrices", subject = "PT2")$labels$title, "subject PT2")
  expect_error(lmm_plot(d_fev, "matrices", subject = "nobody"), class = "lmmlab_bad_arg")
  grDevices::pdf(NULL); on.exit(grDevices::dev.off(), add = TRUE)
  expect_silent(res <- quiet(plot(d_sl$lme4, which = c("qq", "acf")))); expect_named(res, c("qq", "acf"))
  expect_s3_class(quiet(theme_lmmlab()), "theme")
})

test_that("comparison dot plot", {
  set <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(fev, space = "marginal")), fev))
  cmp <- lmm_compare(set, pool_engines = TRUE); p <- plot(cmp)
  expect_s3_class(p, "ggplot"); expect_silent(quiet(ggplot2::ggplot_build(p)))
  ranked <- cmp$table[!is.na(cmp$table$rank), ]
  expect_equal(sort(p$data$delta), sort(ranked$delta)); expect_equal(sum(p$data$recommended), 1L)
  expect_equal(as.character(p$data$job[p$data$recommended]), cmp$table$job[cmp$table$recommended])
  expect_equal(levels(p$data$label)[length(levels(p$data$label))], paste("g1", ranked$job[ranked$rank == 1L], ranked$structure[ranked$rank == 1L], sep = " ") |> sub(pattern = "^(g1 j[0-9]+) ", replacement = "\\1  "))
  expect_equal(ggplot2::ggplot_build(p)$layout$layout$group, "g1" -> z)
  empty <- cmp; empty$table$rank <- NA_integer_
  expect_error(plot(empty), class = "lmmlab_not_available")
  expect_equal(nrow(plot(lmm_compare(set))$data), 14L)                                  # two groups when not pooled: still ranked rows only
})

test_that("snapshots of the key plots", {
  skip_if_not_installed("vdiffr"); skip_if(identical(Sys.getenv("LMMLAB_SKIP_SNAPSHOTS"), "1"))
  vdiffr::expect_doppelganger("qq", lmm_plot(d_fev, "qq"))
  vdiffr::expect_doppelganger("resid-fitted-ranef", lmm_plot(d_sl$lme4, "resid_fitted"))
  vdiffr::expect_doppelganger("variogram", lmm_plot(d_sl$lme4, "variogram"))
  vdiffr::expect_doppelganger("acf", lmm_plot(d_sl$lme4, "acf"))
  vdiffr::expect_doppelganger("cov-heatmap", lmm_plot(d_fev, "cov_heatmap"))
  vdiffr::expect_doppelganger("matrices-ranef", lmm_plot(d_sl$lme4, "matrices"))
  vdiffr::expect_doppelganger("influence", lmm_plot(d_fev, "influence"))
})

test_that("influence refits use the optimizer ladder and never report untrusted numbers", {
  # glmmTMB leaving out subject 337 lands on a degenerate boundary solution (logLik NA, correlation ~ 1)
  dd <- sl$data_obj$data; s <- "337"; sp <- lmm_spec(sl, ranef = "RI_SLOPE_UN")
  raw <- lmmlab:::.run_fit(sp, dd[as.character(dd$Subject) != s, ], "glmmTMB", FALSE, NULL)
  expect_false(raw$status %in% c("ok", "warning", "singular"))
  lad <- lmmlab:::.ladder_core(sp, dd[as.character(dd$Subject) != s, ], "glmmTMB", FALSE, raw)
  expect_equal(nrow(lad$attempts), 2L); expect_identical(lad$engine_default, FALSE)
  ie <- d_sl$glmmTMB$influence
  if (!(lad$status %in% c("ok", "warning", "singular"))) {
    expect_true(is.na(ie$cook_beta[ie$subject == s])); expect_equal(ie$status[ie$subject == s], lad$status)
    expect_output(print(d_sl$glmmTMB), "did not converge even after the optimizer ladder")
  } else expect_false(is.na(ie$cook_beta[ie$subject == s]))
  # the same call path as lmm_fit_ladder(): identical result
  a <- quiet(lmm_fit_ladder(sp, sl, "nlme")); b <- quiet(lmmlab:::.ladder_core(sp, sl$data_obj$data, "nlme", FALSE, lmm_fit(sp, sl, "nlme")))
  expect_identical(a$attempts, b$attempts); expect_equal(a$logLik, b$logLik)
})

test_that("a model with the visit factor as its only time role is diagnosed (time coordinate = visit index)", {
  st <- lmm_roles(mmrm::fev_data, response = "FEV1", subject = "USUBJID", time_cat = "AVISIT", group = "ARMCD", baseline = "FEV1_BL")
  expect_true(is.na(st$roles$time_cont))
  f <- quiet(lmm_fit(lmm_spec(st, resid = "CS"), st, "mmrm"))
  expect_equal(sort(unique(f$frame$time)), 1:4)
  expect_equal(f$frame$time, match(f$frame$visit, c("VIS1", "VIS2", "VIS3", "VIS4")))
  d <- quiet(lmm_diagnose(f, st, influence = "no"))
  expect_equal(d$variogram$lag, 1:3)                                  # lags in visit-index units
  expect_gt(min(d$variogram$n), 0L)
  expect_equal(d$variogram$model, rep(d$variogram$model[1L], 3L), tolerance = 1e-6)   # compound symmetry: the same semivariance at every lag
  expect_equal(levels(lmmlab:::.time_key(f$frame)), c("VIS1", "VIS2", "VIS3", "VIS4"))
  for (nm in c("variogram", "acf", "resid_visit", "profiles", "obs_pred")) expect_s3_class(quiet(lmm_plot(d, nm)), "ggplot")
  expect_equal(nrow(d$missing$by_point), 4L)
})


test_that("pairs of visits: counts equal a hand count, positive definiteness is checked, thin pairs are flagged", {
  cc <- d_fev$cov_compare
  fd <- mmrm::fev_data; v <- table(fd$USUBJID[!is.na(fd$FEV1)], fd$AVISIT[!is.na(fd$FEV1)])
  expect_equal(as.numeric(cc$n_pairs), as.numeric(crossprod(v > 0)))         # subjects with both visits
  expect_equal(cc$pd$n_min, min(cc$n_pairs[row(cc$n_pairs) != col(cc$n_pairs)]))
  expect_true(cc$pd$empirical$pd); expect_true(cc$pd$model$pd); expect_false(cc$pd$any_low)
  expect_equal(cc$pd$empirical$min_eig, min(eigen(stats::cov2cor(cc$empirical), symmetric = TRUE)$values))
  txt <- paste(capture.output(print(d_fev)), collapse = "\n")
  expect_match(txt, "subjects behind a pair of visits: 83 to 96", fixed = TRUE)
  expect_match(txt, "positive definiteness (smallest eigenvalue of the correlation matrix): model", fixed = TRUE)
  # a correlation matrix that cannot exist: eigenvalues 1.9, 1.9, -0.8
  E <- matrix(c(1, .9, -.9, .9, 1, .9, -.9, .9, 1), 3, dimnames = list(LETTERS[1:3], LETTERS[1:3]))
  N <- matrix(c(200, 200, 50, 200, 200, 150, 50, 150, 200), 3, dimnames = dimnames(E))
  pd <- lmmlab:::.pd_check(E * 10, diag(3) * 10 + 2, N)
  expect_equal(pd$empirical$min_eig, -0.8, tolerance = 1e-12); expect_false(pd$empirical$pd); expect_true(pd$model$pd)
  expect_equal(which(pd$low), c(3L, 7L)); expect_true(pd$any_low); expect_equal(c(pd$n_min, pd$n_max), c(50, 200))
  expect_false(lmmlab:::.pd_check(E, E, N, frac = 0.2)$any_low)                              # 50 >= 0.2 * 200
  E2 <- E; E2[1, 3] <- E2[3, 1] <- NA
  expect_true(is.na(lmmlab:::.pd_check(E2, E, N)$empirical$pd)); expect_match(lmmlab:::.fmt_eig(lmmlab:::.pd_check(E2, E, N)$empirical), "never observed")
  expect_match(lmmlab:::.fmt_eig(pd$empirical), "NOT positive definite")
  # the plots carry the counts, shade the thin pairs and say when the empirical matrix is impossible
  d2 <- d_fev; d2$cov_compare <- list(empirical = E * 10, model = diag(3) * 10 + 2, n_pairs = N, max_abs_diff = 1, rel_diff = 0.1, pd = pd)
  dimnames(d2$cov_compare$model) <- dimnames(E)
  h <- lmmlab:::.p_cor_heatmap(d2)
  expect_equal(sum(h$data$low), 4L)                                                           # 2 cells in each of the 2 panels
  expect_true(all(grepl("\nn=[0-9]+$", h$data$label)))
  expect_match(gsub("\\s+", " ", h$labels$subtitle), "Pale cells: fewer than 30% of the largest pair count (200 subjects)", fixed = TRUE)
  expect_match(gsub("\\s+", " ", h$labels$subtitle), "not positive definite (smallest eigenvalue of its correlation matrix -0.800)", fixed = TRUE)
  emp_lab <- h$data$label[h$data$panel == "empirical"]
  expect_equal(sort(sub("^.*\\nn=", "", emp_lab)), sort(as.character(as.numeric(N))))            # the counts of the cells
  al <- ggplot2::ggplot_build(h)$data[[1]]$alpha; expect_equal(sort(unique(al)), c(0.4, 1)); expect_equal(sum(al == 0.4), 4L)
  txt2 <- paste(capture.output(print(d2)), collapse = "\n")
  expect_match(txt2, "50 to 200; 1 pair(s) below 30% of the largest count", fixed = TRUE)
  expect_match(txt2, "empirical -0.8000  <- NOT positive definite", fixed = TRUE)
  ok <- lmmlab:::.p_cov_heatmap(d_fev)
  expect_false(grepl("Pale|positive definite", ok$labels$subtitle)); expect_equal(sum(ok$data$low), 0L)
})

test_that("residuals by visit show every observation and the mean, with a fixed jitter", {
  for (nm in c("resid_visit")) {
    p <- lmm_plot(d_fev, nm)
    cls <- unname(vapply(p$layers, function(l) class(l$geom)[1L], ""))
    expect_equal(cls, c("GeomHline", "GeomBoxplot", "GeomPoint", "GeomPoint"))
    b1 <- ggplot2::ggplot_build(p); b2 <- ggplot2::ggplot_build(lmm_plot(d_fev, nm))
    expect_equal(nrow(b1$data[[3]]), nrow(d_fev$residuals))                                    # one point per observation
    expect_equal(b1$data[[3]]$x, b2$data[[3]]$x)                                               # jitter is deterministic
    expect_true(all(abs(b1$data[[3]]$x - round(b1$data[[3]]$x)) <= 0.18 + 1e-12))
    mu <- tapply(d_fev$residuals$pearson, lmmlab:::.time_key(d_fev$residuals), mean)
    expect_equal(b1$data[[4]]$y, as.numeric(mu), tolerance = 1e-12)                            # the diamond is the visit mean
  }
})
