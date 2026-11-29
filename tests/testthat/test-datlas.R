# Atlas of diagnostics: texts against the registry, scenarios that really contain their flaw, the app tab ----------

skip_if_not_installed("nlme"); skip_if_not_installed("mmrm"); skip_if_not_installed("ggplot2")
A <- lmmlab:::.atlas_diag_all()
SC <- lmmlab:::.dscenarios()
reg <- lmmlab:::.diag_plots()
M <- function(id) lmmlab:::.dsc_metrics(lmmlab:::.dsc_get(id))
# plots whose page is still to be written (shrinks wave by wave; empty when the atlas is complete)
pending <- c("variogram", "acf", "cov_heatmap", "cor_heatmap", "cov_diff", "matrices", "q_qq", "q_hist", "q_fitted", "q_visit", "calibration",
             "binned", "dispersion", "zeros", "profiles", "blup_qq", "blup_pairs", "G_matrix", "influence")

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
