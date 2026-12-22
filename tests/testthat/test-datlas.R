# Atlas of diagnostics: texts against the registry, scenarios that really contain their flaw, the app tab ----------

skip_if_not_installed("nlme"); skip_if_not_installed("mmrm"); skip_if_not_installed("ggplot2")
A <- lmmlab:::.atlas_diag_all()
SC <- lmmlab:::.dscenarios()
reg <- lmmlab:::.diag_plots()
M <- function(id) lmmlab:::.dsc_metrics(lmmlab:::.dsc_get(id))
# plots whose page is still to be written (shrinks wave by wave; empty when the atlas is complete)
pending <- character()

test_that("the texts cover the registry of plots, except the pages still pending", {
  expect_true(all(names(A) %in% names(reg)))
  expect_setequal(setdiff(names(reg), names(A)), pending)
  for (pl in names(A)) {
    a <- A[[pl]]
    for (k in c("title", "checks", "reading", "cannot")) expect_true(is.character(a[[k]]) && nzchar(a[[k]]), info = paste(pl, k))
    expect_gt(nchar(a$reading), 200)
    p <- a$patterns
    expect_equal(names(p)[1L], "healthy", info = pl)                                         # the reference comes first
    expect_gte(length(p), 3L)                                                                # healthy and at least two patterns
    for (nm in names(p)) {
      z <- p[[nm]]
      for (k in c("title", "scenario", "see", "cause", "try")) expect_true(is.character(z[[k]]) && nzchar(z[[k]]), info = paste(pl, nm, k))
      expect_true(z$scenario %in% names(SC), info = paste(pl, nm))
      expect_true(all(trimws(strsplit(z$numbers %||% "", ",")[[1L]]) %in% c("", lmmlab:::.metric_keys)), info = paste(pl, nm))
    }
  }
})

test_that("pages whose plots carry labels in the cells are laid out at full width", {
  wide <- names(A)[vapply(A, function(a) identical(a$wide, "yes"), NA)]
  expect_setequal(wide, c("cov_heatmap", "cor_heatmap", "cov_diff", "matrices"))
  expect_true(all(is.null(unlist(lapply(A[setdiff(names(A), wide)], `[[`, "wide")))))
  x <- c("## plot:a", "title: A", "wide: yes", "### healthy", "scenario: s"); expect_equal(lmmlab:::.parse_atlas(x)$a$wide, "yes")
  skip_if_not_installed("shiny"); skip_if_not_installed("bslib"); skip_on_cran()
  shiny::testServer(lmmlab:::.app_server(NULL), {
    session$setInputs(da_plot = "cov_heatmap", da_pattern = "thin")
    expect_match(as.character(output$da_examples$html), 'col-widths-sm="12,12"', fixed = TRUE)
    session$setInputs(da_plot = "qq", da_pattern = "heavy")
    expect_match(as.character(output$da_examples$html), 'col-widths-sm="6,6"', fixed = TRUE)
  })
  expect_match(lmmlab:::.metric_text("acf_out", list(acf_out = 1L, acf_n = 4L)), "1 of the 4 lags lies", fixed = TRUE)
  expect_match(lmmlab:::.metric_text("acf_out", list(acf_out = 3L, acf_n = 5L)), "3 of the 5 lags lie", fixed = TRUE)
})

test_that("the text parser reads plots and patterns and refuses what it cannot read", {
  x <- c("# comment", "", "## plot:a", "title: A", "checks: c", "### healthy", "scenario: s", "see: one", "### bad", "title: B", "", "## plot:b", "title: C")
  p <- lmmlab:::.parse_atlas(x)
  expect_equal(names(p), c("a", "b")); expect_equal(p$a$title, "A"); expect_equal(names(p$a$patterns), c("healthy", "bad"))
  expect_equal(p$a$patterns$healthy$see, "one"); expect_equal(p$a$patterns$bad$title, "B"); expect_length(p$b$patterns, 0L)
  expect_error(lmmlab:::.parse_atlas(c("## plot:a", "this line has no key")), "Unparsable")
  expect_error(lmmlab:::.atlas_example("resid_fitted", "nope"), class = "lmmlab_bad_arg")
  expect_error(lmmlab:::.dsc_get("nope"), class = "lmmlab_bad_arg")
  expect_error(lmmlab:::.metric_text("nope", list()), class = "lmmlab_bad_arg")
})

test_that("scenarios are deterministic and leave the random-number state alone", {
  s0 <- if (exists(".Random.seed", globalenv())) get(".Random.seed", globalenv()) else NULL
  d1 <- lmmlab:::.sim_gauss(105, n = 20, sd = 1.5); d2 <- lmmlab:::.sim_gauss(105, n = 20, sd = 1.5)
  expect_identical(d1, d2)
  expect_false(identical(d1$Y, lmmlab:::.sim_gauss(106, n = 20, sd = 1.5)$Y))
  s1 <- if (exists(".Random.seed", globalenv())) get(".Random.seed", globalenv()) else NULL
  expect_identical(s0, s1)
  x <- lmmlab:::.dsc_get("lin_ok"); expect_identical(x, lmmlab:::.dsc_get("lin_ok"))      # cached
  expect_true(exists("lin_ok", envir = lmmlab:::.atlas_env, inherits = FALSE))
  y <- lmmlab:::.gauss_scn(105, "continuous", function(st) lmm_spec(st, ranef = "RI"), "nlme", n = 60, sd = 1.5, sd_b = c(2, 0))()
  expect_equal(y$diag$residuals$cholesky, x$diag$residuals$cholesky)                         # rebuilt from the seed: the same numbers
})

test_that("every scenario contains the flaw its texts describe, and the healthy one does not", {
  ok <- M("lin_ok"); het <- M("het"); sl <- M("slope"); cu <- M("curve"); hv <- M("heavy"); sk <- M("skew"); sp <- M("spike")
  # spread by visit
  expect_lt(ok$sd_ratio, 1.6); expect_gt(het$sd_ratio, 3); expect_gt(sl$sd_ratio, 1.6); expect_lt(sl$sd_ratio, het$sd_ratio)
  # a bent mean
  expect_gt(ok$curv_p, 0.05); expect_lt(cu$curv_p, 1e-4); expect_gt(abs(cu$max_mean), 0.3); expect_lt(abs(ok$max_mean), 0.3)
  # tails and skewness
  expect_lt(abs(ok$ex_kurt), 1); expect_gt(hv$ex_kurt, 2); expect_lt(abs(ok$skew), 0.4); expect_gt(sk$skew, 1)
  # one wrong value
  expect_lt(abs(ok$top_z), 3.5); expect_gt(abs(sp$top_z), 4); expect_equal(sp$top_subject, "S007")
  # shapes described in words
  qd <- function(id) { z <- sort(lmmlab:::.dsc_get(id)$diag$residuals$cholesky); n <- length(z); th <- stats::qnorm(stats::ppoints(n)); k <- max(3L, round(0.02 * n))
    c(lo = mean(utils::head(z, k) - utils::head(th, k)), hi = mean(utils::tail(z, k) - utils::tail(th, k))) }
  expect_lt(qd("heavy")[["lo"]], -0.2); expect_gt(qd("heavy")[["hi"]], 0.2)                    # S shape: the lowest below the line, the highest above
  expect_gt(qd("skew")[["lo"]], -0.1); expect_gt(qd("skew")[["hi"]], 1)                        # bow: the upper end far above, the lower on or above the line
  r <- lmmlab:::.dsc_get("skew")$diag$residuals$cholesky; expect_lt(stats::median(r), mean(r)) # peak to the left of the mean, tail to the right
  r <- lmmlab:::.dsc_get("curve")$diag$residuals; tt <- cut(r$fitted, stats::quantile(r$fitted, 0:3 / 3), include.lowest = TRUE)
  mm <- tapply(r$marginal, tt, mean); expect_gt(mm[[2L]], max(mm[[1L]], mm[[3L]]))             # an arch: positive in the middle
  r <- lmmlab:::.dsc_get("het")$diag$residuals; tt <- cut(r$fitted, stats::quantile(r$fitted, 0:3 / 3), include.lowest = TRUE)
  ss <- tapply(r$marginal, tt, stats::sd); expect_gt(ss[[3L]], 2 * ss[[1L]])                   # a fan: longer strips on the right
  r <- lmmlab:::.dsc_get("lin_ok")$diag$residuals
  expect_lt(stats::sd(r$conditional), stats::sd(r$marginal))                                  # the conditional panel is the narrower one
})

test_that("the covariance scenarios contain the structure their texts describe", {
  ok <- M("ar1_ok"); cs <- M("cs_for_ar1"); ac <- M("ar1_for_cs"); sp <- M("spacing"); he <- M("het"); sa <- M("sparse")
  # the healthy model: bars inside the bounds, points on the line, small differences
  expect_lte(ok$acf_out, 1L); expect_true(abs(ok$vg_start - 1) < 0.15 && abs(ok$vg_end - 1) < 0.15); expect_lt(ok$rel_diff, 0.2); expect_lt(ok$cor_gap, 0.2)
  # one common correlation for data that fade: tall bar at lag 1, a flat line under rising points
  expect_gt(cs$acf1, 3 * cs$acf1_bound); expect_gt(cs$vg_end, 1.5); expect_lt(cs$vg_start, 0.7); expect_gt(cs$rel_diff, 0.25)
  # a correlation that fades for data that do not fade: negative at lag 1, positive later, a rising line over level points
  expect_lt(ac$acf1, -ac$acf1_bound); expect_lt(ac$vg_end, 0.7); expect_gt(ac$cor_gap, 0.4)
  d <- lmmlab:::.dsc_get("ar1_for_cs")$diag$acf; expect_true(all(d$acf[d$lag >= 3] > d$bound[d$lag >= 3]))
  # unequal spacing: the structure counts visits
  expect_gt(sp$acf_out, 0L); expect_gt(sp$cor_gap, 0.2)
  a1 <- lmmlab:::.dsc_get("cs_for_ar1")$diag$acf                                       # tall at lag 1, smaller at lag 2, negative and outside at the long lags
  expect_gt(a1$acf[1L], a1$acf[2L]); expect_gt(a1$acf[2L], a1$bound[2L]); expect_true(all(a1$acf[4:5] < -a1$bound[4:5]))
  a2 <- lmmlab:::.dsc_get("spacing")$diag$acf                                          # lag 3 below the bound, lag 4 negative but inside
  expect_lt(a2$acf[3L], -a2$bound[3L]); expect_lt(a2$acf[4L], 0); expect_gt(a2$acf[4L], -a2$bound[4L]); expect_true(all(abs(a2$acf[1:2]) < a2$bound[1:2]))
  cs <- lmmlab:::.dsc_get("spacing")$diag$cov_compare; ce <- stats::cov2cor(cs$empirical); cm <- stats::cov2cor(cs$model)
  expect_gt(ce[1, 2], cm[1, 2]); expect_lt(ce[4, 5], cm[4, 5] - 0.15); expect_equal(cm[1, 2], cm[4, 5], tolerance = 1e-8)   # the model has one correlation for every step
  sv <- lmmlab:::.dsc_get("sparse")$diag; expect_lt(tail(sv$variogram$empirical, 1), 0.2 * tail(sv$variogram$model, 1)); expect_lte(tail(sv$variogram$n, 1), 4L)
  expect_equal(sv$cov_compare$pd$n_min, 2); expect_gt(sum(sign(sv$cov_compare$empirical[upper.tri(sv$cov_compare$empirical)]) != sign(sv$cov_compare$model[upper.tri(sv$cov_compare$model)])), 0L)
  cd <- lmmlab:::.dsc_get("cs_for_ar1")$diag$cov_compare; df <- cd$empirical - cd$model; pp <- nrow(df)
  expect_gt(mean(df[cbind(seq_len(pp - 1L), 2:pp)]), 0); expect_lt(df[1L, pp], 0)                                               # a band: positive next to the diagonal, negative in the corner
  hd <- lmmlab:::.dsc_get("het")$diag$cov_compare; dd <- diag(hd$empirical - hd$model); expect_true(dd[1L] < 0 && dd[length(dd)] > 0 && which.max(abs(dd)) == length(dd))
  expect_length(unique(as.vector(lmmlab:::.dsc_get("ar1_ok")$diag$cov_compare$n_pairs)), 1L)                                   # healthy: no pale cell
  tm <- lmmlab:::.dsc_get("spacing")$study$data_obj$data$TIME; expect_equal(sort(unique(tm)), c(0, 1, 2, 4, 8))
  # one variance per visit missing
  expect_lt(he$var_lo, 0.3); expect_gt(he$var_hi, 2)
  # few subjects: pale pairs and a matrix that cannot be a correlation matrix
  expect_lte(sa$n_min, 5L); expect_gt(sa$n_low, 0L); expect_lt(sa$min_eig, 0)
  # the matrices of the model
  mm <- function(id) lmmlab:::.subject_mats(lmmlab:::.dsc_get(id)$diag, NULL)$z
  V <- mm("lin_ok")$V; off <- V[row(V) != col(V)]; expect_equal(max(off) - min(off), 0, tolerance = 1e-8); expect_equal(max(diag(V)) - min(diag(V)), 0, tolerance = 1e-8)
  R <- mm("lin_ok")$R; expect_true(all(R[row(R) != col(R)] == 0))
  V <- mm("ar1_ri")$V; R <- mm("ar1_ri")$R; expect_true(all(diff(V[1, ]) < 0)); expect_true(all(V[row(V) != col(V)] - R[row(R) != col(R)] > 0)) # a fading band on a floor
  expect_gt(min(V[row(V) != col(V)] - R[row(R) != col(R)]), 1)                                                                # a real floor, from the random intercept
  nn <- lmmlab:::.dsc_get("sparse")$diag$cov_compare$n_pairs; off <- row(nn) != col(nn)
  expect_equal(sa$n_low, sum(nn[upper.tri(nn)] < 0.3 * max(nn[off])))                                                          # pale pairs, counted once
  expect_equal(max(V - R) - min(V - R), 0, tolerance = 1e-8)                                                                                           # the floor is the same everywhere
  V <- mm("slope_ok")$V; expect_true(all(diff(diag(V)) > 0)); expect_gt(M("slope_ok")$v_var_ratio, 3)
})

test_that("the subject and random-effect scenarios contain the flaw their texts describe", {
  g <- function(id) lmmlab:::.dsc_get(id)$diag
  zs <- function(x) (x - mean(x)) / stats::sd(x)
  # profiles: an arch of gaps for the bent trend, a widening fan for random slopes, one line far above for a whole subject
  ok <- M("lin_ok"); cu <- M("curve"); fa <- M("slope"); su <- M("subj_out")
  expect_lt(ok$mean_gap / ok$res_sd, 0.25); expect_gt(cu$mean_gap / cu$res_sd, 0.4)
  r <- g("curve")$residuals; gp <- stats::aggregate(observed - fitted ~ time, r, mean)[[2L]]
  expect_true(all(gp[c(1L, 5L)] < -0.8) && all(gp[2:4] > 0.4))                                          # below at both ends, above in the middle
  expect_lt(ok$obs_spread, 1.5); expect_gt(fa$obs_spread, 1.8); expect_lt(su$mean_gap / su$res_sd, 0.25)
  rs <- g("subj_out")$residuals; mn <- tapply(rs$observed, rs$subject, mean)
  expect_gt(mn[["S012"]], max(mn[names(mn) != "S012"]) + 5)                                              # far above every other subject
  # random-effect QQ: heavy tails, a staircase for two groups, one extreme point
  he <- M("re_heavy"); mx <- M("re_mix")
  expect_gt(he$re_exkurt, 3); expect_gt(he$re_top_z, 3.5); expect_lt(ok$re_top_z, 3); expect_gt(he$re_skew, 0.5)
  b <- sort(g("re_mix")$ranef[["(Intercept)"]]); expect_lt(mx$re_exkurt, -1); expect_gt(max(diff(b)), 3 * stats::median(diff(b)))
  expect_gt(abs(su$re_top_z), 4); expect_identical(su$re_top_subject, "S012")
  bz <- sort(abs(zs(g("subj_out")$ranef[["(Intercept)"]])), decreasing = TRUE); expect_lt(bz[2L], 2.6)
  # scatter and G: a slant that is real, a variance near zero, one subject beyond the cloud
  sl <- M("slope_ok"); co <- M("re_corr"); fl <- M("re_flat")
  expect_lt(abs(sl$g_cor), 0.3); expect_gt(co$g_cor, 0.6); expect_gt(co$re_cor, co$g_cor)               # shrinkage inflates the correlation of predictions
  expect_lt(fl$g_sd2, 0.15); expect_gt(fl$re_cor, 0.6)                                                   # the correlation of predictions is an artefact next to a variance near zero
  expect_lt(stats::sd(g("re_flat")$ranef$TIME), 0.05 * stats::sd(g("re_flat")$ranef[["(Intercept)"]]))
  Gf <- g("re_flat")$fit$varcomp$G; expect_lt(Gf[2L, 2L], 0.05); Gc <- g("re_corr")$fit$varcomp$G; expect_gt(abs(Gc[1L, 2L]), 0.9 * Gc[2L, 2L])
  bo <- g("subj_out_sl")$ranef; j <- which(bo$subject == "S012")
  expect_gt(zs(bo[["(Intercept)"]])[j], 4); expect_lt(zs(bo$TIME)[j], zs(bo[["(Intercept)"]])[j] / 2)
  # influence: nothing for the healthy study, one tall stem for a subject, a hidden member of a group
  io <- g("infl_ok")$influence; expect_lt(max(io$cook_beta), 4 / nrow(io)); expect_identical(M("infl_ok")$infl_n, 0L)
  is <- g("subj_out")$influence; o <- is[order(-is$cook_beta), ]
  expect_identical(o$subject[1L], "S012"); expect_gt(o$cook_beta[1L] / o$cook_beta[2L], 1.7); expect_gt(sum(is$flag), 1L)
  ms <- M("subj_out"); expect_equal(ms$infl_thr, 4 / nrow(is)); expect_identical(ms$infl_subject, "S012"); expect_equal(ms$infl_top, max(is$cook_beta))   # what the text reports
  expect_match(lmmlab:::.metric_text("infl_top", ms), "S012", fixed = TRUE); expect_match(lmmlab:::.metric_text("infl_top", ms), "0.067", fixed = TRUE)
  ig <- g("infl_group")$influence; sh <- ig[ig$subject %in% sprintf("S%03d", c(2, 4, 6, 8)), ]
  expect_equal(sum(sh$flag), 3L); expect_false(sh$flag[sh$subject == "S008"])                            # the fourth member stays under the line
  expect_gt(sh$cook_beta[sh$subject == "S008"], 3 * stats::median(ig$cook_beta))                         # yet it is well above a typical subject
  expect_gt(max(sh$cook_beta) / min(sh$cook_beta[sh$flag]), 1.3)                                         # heights differ
})

test_that("the quantile-residual scenarios contain the flaw their texts describe", {
  ok <- M("q_ok"); ov <- M("q_over"); ze <- M("q_zero"); un <- M("q_under"); ar <- M("q_arch")
  g <- function(id) lmmlab:::.dsc_get(id)$diag
  hd <- function(id) hist(g(id)$residuals$quantile, breaks = seq(0, 1, 0.1), plot = FALSE)$counts / nrow(g(id)$residuals) * 10   # density by bar
  expect_lt(ok$q_ks, 0.05); expect_gt(ok$q_ks_p, 0.1); expect_true(abs(ok$q_low - 0.1) < 0.04 && abs(ok$q_high - 0.1) < 0.04)
  expect_true(all(hd("q_ok") > 0.6 & hd("q_ok") < 1.5))                                                   # a flat histogram
  # overdispersion: a U with the first bar highest, an S in the QQ plot (below the line at the left, above it at the right)
  ho <- hd("q_over"); expect_gt(ho[1L], 2); expect_gt(ho[10L], 1.2); expect_gt(ho[1L], ho[10L]); expect_true(all(ho[3:8] < 1))
  u <- sort(g("q_over")$residuals$quantile); x <- stats::ppoints(length(u)); expect_lt(u[round(0.1 * length(u))], x[round(0.1 * length(u))]); expect_gt(u[round(0.9 * length(u))], x[round(0.9 * length(u))])
  expect_gt(ov$q_ks, 0.15); expect_gt(ov$q_disp, 1.5); expect_lt(ov$q_mid, 0.15); expect_lt(ov$q_iqr, 0.4)
  # the quartile lines of the plot by predicted mean: lower and median lines below their dashed lines everywhere, wider band than 0.5
  r <- g("q_over")$residuals; b <- lmmlab:::.bins(r$pred_pop, 10L); qq <- function(f) tapply(r$quantile, b, f)
  expect_true(all(qq(function(z) stats::median(z)) < 0.5)); expect_gt(mean(qq(function(z) diff(stats::quantile(z, c(.25, .75))))), 0.55); expect_lt(ov$q_bin_lo[1L], 0.2)
  # extra zeros: the first bar about three times the line, the same S as overdispersion
  hz <- hd("q_zero"); expect_gt(hz[1L], 2.5); expect_true(all(hz[2:9] < 1)); expect_gt(ze$q_low, 0.25)
  # underdispersion: a hump, short boxes, narrow quartile band, a dispersion ratio far below 1
  hu <- hd("q_under"); expect_lt(hu[1L], 0.7); expect_lt(hu[10L], 0.5); expect_gt(max(hu[4:8]), 1.2); expect_gt(un$q_mid, ov$q_mid); expect_gt(un$q_iqr, 0.55); expect_lt(un$q_disp, 0.7)
  ru <- g("q_under")$residuals; expect_lt(mean(tapply(ru$quantile, lmmlab:::.time_key(ru), function(z) diff(stats::quantile(z, c(.25, .75))))), 0.45)
  bu <- lmmlab:::.bins(ru$pred_pop, 10L); expect_lt(mean(tapply(ru$quantile, bu, function(z) diff(stats::quantile(z, c(.25, .75))))), 0.45)
  # a bent mean: the QQ plot is close to straight, the visit means are far from 0.5 at both ends and in the middle
  expect_lt(ar$q_ks, 0.1); expect_lt(ar$q_visit_lo, 0.35); expect_gt(ar$q_visit_hi, 0.6)
  mv <- tapply(g("q_arch")$residuals$quantile, lmmlab:::.time_key(g("q_arch")$residuals), mean)
  expect_true(mv[1L] < 0.35 && mv[6L] < 0.35 && all(mv[3:4] > 0.58)); expect_gt(ar$q_ks, ok$q_ks)
  rr <- g("q_arch")$residuals; mb <- tapply(rr$quantile, lmmlab:::.bins(rr$pred_pop, 10L), stats::median); expect_lt(mb[1L], 0.4); expect_lt(mb[10L], 0.4); expect_gt(max(mb[5:8]), 0.55)
  expect_gt(max(hd("q_arch")), 0)                                                                         # drawn
  bb <- lmmlab:::.bins(r$pred_pop, 10L)
  expect_equal(ov$q_bin_lo, stats::quantile(r$quantile[bb == 1L], c(0.25, 0.75), names = FALSE)); expect_equal(ov$q_bin_hi, stats::quantile(r$quantile[bb == 10L], c(0.25, 0.75), names = FALSE))
  expect_false(isTRUE(all.equal(ov$q_bin_lo, ov$q_bin_hi)))
  # every pattern of the four pages points at the scenario that holds its flaw
  sc <- function(pl, pt) A[[pl]]$patterns[[pt]]$scenario
  expect_identical(c(sc("q_qq", "over"), sc("q_qq", "zeros"), sc("q_qq", "under"), sc("q_qq", "bend")), c("q_over", "q_zero", "q_under", "q_arch"))
  expect_identical(c(sc("q_hist", "over"), sc("q_hist", "zeros"), sc("q_hist", "under")), c("q_over", "q_zero", "q_under"))
  expect_identical(c(sc("q_fitted", "over"), sc("q_fitted", "under"), sc("q_fitted", "curve")), c("q_over", "q_under", "q_arch"))
  expect_identical(c(sc("q_visit", "arch"), sc("q_visit", "over"), sc("q_visit", "under")), c("q_arch", "q_over", "q_under"))
  expect_true(all(vapply(c("q_qq", "q_hist", "q_fitted", "q_visit"), function(pl) identical(sc(pl, "healthy"), "q_ok"), NA)))
  # the numbers of the text
  tails <- lmmlab:::.metric_text("q_tails", ov)
  expect_match(tails, sprintf("below 0.1: %.0f%%", 100 * ov$q_low), fixed = TRUE)
  expect_match(tails, sprintf("above 0.9: %.0f%%", 100 * ov$q_high), fixed = TRUE)
  expect_lte(ov$q_ks_p, 0.01)
  expect_match(lmmlab:::.metric_text("q_ks", ov), sprintf("p = %.3f", ov$q_ks_p), fixed = TRUE)
  expect_match(lmmlab:::.metric_text("q_visit", ar), "visit 5", fixed = TRUE)
})

test_that("the calibration, binned, dispersion and zero scenarios contain the flaw their texts describe", {
  g <- function(id) lmmlab:::.dsc_get(id)$diag
  ok <- M("q_ok"); ca <- M("cal_arch"); ov <- M("q_over"); ze <- M("q_zero"); un <- M("q_under")
  expect_lte(ok$cal_out, 2L); expect_gte(ca$cal_out, 3L); expect_identical(ov$cal_out, 0L)                   # allow a few pointwise-band false positives
  cb <- g("cal_arch")$calibration; expect_true(cb$observed[1L] < cb$predicted[1L] && cb$observed[10L] < cb$predicted[10L] && max(cb$observed[3:6] - cb$predicted[3:6]) > 0.3)
  bo <- M("b_ok"); bj <- M("b_jump"); ba <- M("b_arch")
  expect_lte(bo$bin_out, 4L); expect_gt(bj$bin_out, 8L); expect_lte(ba$bin_out, 3L); expect_lt(ba$bin_out, bj$bin_out)
  bs <- g("b_jump")$binned; sg <- sign(bs$residual[bs$outside]); expect_true(any(sg > 0) && any(sg < 0))
  expect_lt(ok$q_disp, 1.3); expect_gt(ov$q_disp, 1.7); expect_lt(un$q_disp, 0.7); expect_lt(ze$q_disp_p, 1); expect_gt(ze$q_disp_p, 0.05)   # the weak global signal of extra zeros
  expect_gt(ze$cdisp, 2); expect_lt(ze$cdisp_p, 1e-4); expect_gt(ov$cdisp, 3)
  expect_gt(ze$z_obs, 2.5 * ze$z_sim); expect_gt(ov$z_obs, 2.5 * ov$z_sim); expect_lt(un$z_obs, 0.6 * un$z_sim); expect_lt(abs(ok$z_obs - ok$z_sim), 0.5 * ok$z_sim)
  expect_match(lmmlab:::.metric_text("q_zeros", ze), "Observed zeros: 131", fixed = TRUE); expect_match(lmmlab:::.metric_text("q_binned", bj), "of the 26 bins", fixed = TRUE)
  expect_match(lmmlab:::.metric_text("q_cal", ca), "of the 10 bins", fixed = TRUE); expect_match(lmmlab:::.metric_text("q_cdisp", ze), "p below 0.0001", fixed = TRUE)
  sc <- function(pl, pt) A[[pl]]$patterns[[pt]]$scenario
  expect_identical(c(sc("calibration", "curve"), sc("calibration", "blind"), sc("binned", "jump"), sc("binned", "blind"), sc("dispersion", "over"), sc("dispersion", "under"),
                     sc("dispersion", "zeros"), sc("zeros", "excess"), sc("zeros", "overdispersed"), sc("zeros", "few")),
                   c("cal_arch", "q_over", "b_jump", "b_arch", "q_over", "q_under", "q_zero", "q_zero", "q_over", "q_under"))
  expect_identical(sc("binned", "healthy"), "b_ok")
})

test_that("every pattern of every page draws a ggplot with the sentences of its numbers", {
  for (pl in names(A)) for (pt in names(A[[pl]]$patterns)) {
    e <- lmmlab:::.atlas_example(pl, pt)
    expect_s3_class(e$plot, "ggplot"); expect_true(nzchar(e$scenario)); expect_type(e$numbers, "character")
    expect_equal(length(e$numbers), length(setdiff(trimws(strsplit(A[[pl]]$patterns[[pt]]$numbers %||% "", ",")[[1L]]), "")))
    expect_no_error(ggplot2::ggplot_build(e$plot))
  }
  expect_match(lmmlab:::.atlas_example("qq", "heavy")$numbers, "Excess kurtosis .* [0-9.]+ ", perl = TRUE)
  expect_match(lmmlab:::.atlas_example("resid_fitted", "curve")$numbers, "p below 0.0001", fixed = TRUE)
  expect_match(lmmlab:::.atlas_example("resid_fitted", "healthy")$numbers, "p = 0\\.[0-9]{4}")
})

test_that("the selector offers the plots that have a page, in groups", {
  ch <- lmmlab:::.datlas_choices()
  expect_setequal(unlist(ch, use.names = FALSE), names(A))
  expect_equal(names(ch)[1L], "Residuals"); expect_true("resid_fitted" %in% ch[["Residuals"]])
  expect_equal(names(ch[["Residuals"]])[1L], "Residuals against fitted values")
  expect_true(all(unlist(lmmlab:::.datlas_groups) %in% names(reg)))
  expect_equal(anyDuplicated(unlist(lmmlab:::.datlas_groups)), 0L); expect_setequal(unlist(lmmlab:::.datlas_groups), names(reg))
})

test_that("the app tab shows the page, the patterns and the numbers of the chosen plot", {
  skip_if_not_installed("shiny"); skip_if_not_installed("bslib"); skip_on_cran()
  shiny::testServer(lmmlab:::.app_server(NULL), {
    session$setInputs(da_plot = "resid_fitted")
    expect_match(as.character(output$da_head$html), "Residuals against fitted values", fixed = TRUE)
    expect_match(as.character(output$da_head$html), "What it cannot tell you", fixed = TRUE)
    expect_match(as.character(output$da_patterns$html), 'value="curve"', fixed = TRUE)
    expect_match(as.character(output$da_text$html), "The orange curve bends", fixed = TRUE)    # the first pattern after the reference
    session$setInputs(da_pattern = "fan")
    html <- as.character(output$da_text$html)
    expect_match(html, "The band opens up", fixed = TRUE)
    expect_match(html, "What to try", fixed = TRUE); expect_match(html, "times that at the first", fixed = TRUE); expect_match(html, "compound symmetry", fixed = TRUE)
    session$setInputs(da_pattern = "healthy")
    expect_match(as.character(output$da_examples$html), "A healthy study", fixed = TRUE)
    session$setInputs(da_pattern = "outlier"); expect_match(as.character(output$da_examples$html), "reference", fixed = TRUE)
    session$setInputs(da_plot = "qq", da_pattern = "fan")                                      # a pattern of another plot falls back
    expect_match(as.character(output$da_text$html), "Tails leave the line at both ends", fixed = TRUE)
  })
})
