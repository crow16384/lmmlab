test_that("nlme aligns its fixed design after a complete visit is dropped", {
  d <- datasets::Loblolly
  d$visit <- factor(d$age)
  d$x <- sin(seq_len(nrow(d)))
  d$x[d$age == 25] <- NA_real_
  st <- lmm_roles(d, response = "height", subject = "Seed", time_cat = "visit")
  for (ranef in list(NULL, "RI")) {
    sp <- lmm_spec(st, time = "cat", fixed = ~ visit + x, ranef = ranef)
    fit <- lmm_fit(sp, st, "nlme")
    expect_true(fit$status %in% c("ok", "warning", "singular"), info = paste(fit$reasons$text, collapse = "; "))
    expect_equal(fit$nobs, sum(d$age != 25))
  }
})

test_that("treatment-by-visit terms disable numeric slope contrasts", {
  skip_if_not_installed("emmeans")
  d <- datasets::Loblolly
  d$visit <- factor(d$age)
  d$arm <- factor(as.integer(d$Seed) %% 2L)
  d$actual <- d$age + sin(seq_len(nrow(d)))
  st <- lmm_roles(d, response = "height", subject = "Seed", time_cat = "visit",
                  time_cont = "actual", group = "arm")
  sp <- lmm_spec(st, fixed = ~ arm * visit + arm * actual)
  fit <- lmm_fit(sp, st, "nlme")
  expect_match(.contrast_info(fit, st)$reasons[["slopes"]], "treatment-by-visit")
  sp <- lmm_spec(st, fixed = ~ visit + arm * actual)
  fit <- lmm_fit(sp, st, "nlme")
  expect_identical(.contrast_info(fit, st)$reasons[["slopes"]], "")
})

test_that("empty diagnostic time bins report zero coverage", {
  times <- c(seq(0, 5, length.out = 12), seq(15, 20, length.out = 12))
  fit <- list(frame = data.frame(time = rep(times, 2), visit = NA_character_,
                                subject = rep(1:2, each = length(times))), n_subjects = 2L)
  tab <- .diag_missing(fit)$by_point
  expect_true(any(tab$n_obs == 0L))
  expect_true(all(tab$pct_of_subjects[tab$n_obs == 0L] == 0))
})

test_that("infinite continuous times are blocking data issues", {
  for (times in list(c(-Inf, 0, Inf), c(0, 1, Inf))) {
    d <- data.frame(id = rep(1:2, each = 3), time = rep(times, 2), y = 1:6)
    st <- lmm_roles(d, response = "y", subject = "id", time_cont = "time")
    issue <- lmm_issues(st)
    expect_true(any(issue$code == "R013" & issue$where == "time" & issue$severity == "error"))
    expect_true(lmm_has_errors(st))
    expect_null(st$profile)
  }
})

test_that("a synthetic visit referenced by a custom fixed formula is generated", {
  d <- datasets::Loblolly
  st <- lmm_roles(d, response = "height", subject = "Seed", time_cont = "age", time_cat = "age")
  sp <- lmm_spec(st, time = "cont", fixed = ~ .lmm_visit, resid = "SP_EXP")
  fit <- lmm_fit(sp, st, "nlme")
  expect_true(fit$status %in% c("ok", "warning", "singular"), info = paste(fit$reasons$text, collapse = "; "))
  expect_equal(fit$nobs, nrow(d))
  expect_equal(nrow(fit$coef), length(unique(d$age)))
})

test_that("schema-one hashes preserve specs with unassigned retired roles", {
  st <- lmm_roles(datasets::Loblolly, response = "height", subject = "Seed", time_cont = "age")
  sp <- lmm_spec(st, resid = "SP_EXP")
  core <- unclass(sp)[names(sp)[seq_len(match("hash", names(sp)) - 1L)]]
  core$roles <- append(core$roles, list(cluster_outer = NA_character_, weights = NA_character_), after = 7L)
  expect_identical(sp$hash, .hash_object(core))
  expect_false(any(c("cluster_outer", "weights") %in% names(sp$roles)))
})

test_that("non-finite TMB correlation blocks are flagged without losing the fit", {
  skip_if_not(exists("local_mocked_bindings", asNamespace("testthat"), inherits = FALSE))
  skip_if_not_installed("glmmTMB")
  st <- lmm_roles(datasets::Loblolly, response = "height", subject = "Seed", time_cont = "age")
  sp <- lmm_spec(st, ranef = "RI")
  local_mocked_bindings(.tmb_blocks = function(fit) list(matrix(c(1, NA, NA, 1), 2)))
  fit <- lmm_fit(sp, st, "glmmTMB")
  expect_true("singular" %in% fit$reasons$level, info = paste(fit$reasons$text, collapse = "; "))
  expect_false(identical(fit$status, "error"))
})

test_that("comparison tolerances must be finite non-negative scalars", {
  empty_set <- structure(list(), class = "lmm_fit_set")
  for (x in list(NA_real_, Inf, -1, numeric(), c(1, 2), "1")) {
    expect_error(lmm_compare(empty_set, corridor = x), "corridor", class = "lmmlab_bad_arg")
    expect_error(lmm_compare(empty_set, equiv_tol = x), "equiv_tol", class = "lmmlab_bad_arg")
  }
})

test_that("nlme reports the optimizer actually supplied to the engine", {
  st <- lmm_roles(datasets::Loblolly, response = "height", subject = "Seed", time_cont = "age")
  sp <- lmm_spec(st, resid = "SP_EXP")
  ctl <- 'control = nlme::glsControl(opt = paste0("opt", "im"))'
  fit <- lmm_fit(sp, st, "nlme", control = ctl)
  expect_identical(fit$optimizer, "optim")
  expect_match(paste(fit$code, collapse = "\n"), ctl, fixed = TRUE)
  expect_identical(fit$native$call$control, quote(nlme::glsControl(opt = paste0("opt", "im"))))
})

test_that("glmmTMB reports the supplied optim method", {
  skip_if_not_installed("glmmTMB")
  st <- lmm_roles(datasets::Loblolly, response = "height", subject = "Seed", time_cont = "age")
  sp <- lmm_spec(st, ranef = "RI")
  fit <- lmm_fit(sp, st, "glmmTMB", control = .ladder_rungs(sp, "glmmTMB")$control[2L])
  expect_identical(fit$optimizer, "optim BFGS")
})

test_that("unused fixed-effects switches do not alter a user formula hash", {
  st <- lmm_roles(datasets::Loblolly, response = "height", subject = "Seed", time_cont = "age")
  a <- lmm_spec(st, fixed = ~ age)
  b <- lmm_spec(st, fixed = ~ age, interaction = FALSE, baseline_by_time = TRUE)
  expect_identical(a$hash, b$hash)
  expect_false(identical(a$hash, lmm_spec(st, fixed = ~ 1)$hash))
})

test_that("diagnosis printing handles an entirely unavailable influence analysis", {
  st <- lmm_roles(datasets::Loblolly, response = "height", subject = "Seed", time_cont = "age")
  fit <- lmm_fit(lmm_spec(st, resid = "SP_EXP"), st, "nlme")
  d <- lmm_diagnose(fit, st, influence = "no")
  d$influence <- data.frame(subject = "1", cook_beta = NA_real_, flag = NA)
  expect_warning(out <- capture.output(print(d)), NA)
  expect_match(paste(out, collapse = "\n"), "Cook's distance of the fixed effects: not available", fixed = TRUE)
})

test_that("chosen-model code follows the selected comparison group", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  skip_if_not_installed("lme4")
  s <- lmm_session(as.data.frame(datasets::Loblolly))
  s <- lmm_session_do(s, "roles", response = "height", subject = "Seed", time_cont = "age")
  s <- lmm_session_do(s, "model", family = "gaussian")
  s <- lmm_session_do(s, "structures", space = "ranef", ranef = "RI")
  s <- lmm_session_do(s, "plan", engines = c("nlme", "lme4"))
  s <- lmm_session_do(s, "fit")
  s <- lmm_session_do(s, "compare")
  s <- lmm_session_do(s, "select")
  expect_named(s$state$sel$fit, c("g1", "g2"))
  shiny::testServer(.app_server(s), {
    calls <- c(nlme = "nlme::lme(", lme4 = "lme4::lmer(")
    for (g in names(s$state$sel$fit)) {
      session$setInputs(sel_group = g)
      expect_match(output$sel_out$html, calls[[s$state$sel$fit[[g]]$engine]], fixed = TRUE)
    }
  })
})

test_that("visit contrasts accept asymptotic confidence-limit column names", {
  skip_if_not(exists("local_mocked_bindings", asNamespace("testthat"), inherits = FALSE))
  skip_if_not_installed("mmrm")
  skip_if_not_installed("emmeans")
  fit <- lmm_fit(lmm_spec(fev_study(), resid = "CS"), fev_study(), "mmrm")
  contrast <- emmeans::contrast
  local_mocked_bindings(contrast = function(...) {
    out <- contrast(...)
    out@dffun <- function(k, dfargs) Inf
    out
  }, .package = "emmeans")
  answer <- lmm_visit_contrast(fit, "VIS4", "TRT", "PBO")$contrast
  expect_equal(answer$df, Inf)
  expect_equal(answer$upper - answer$estimate, stats::qnorm(.975) * answer$se)
})

test_that("residual ACF uses spatial order and counts only finite pairs", {
  skip_if_not(exists("local_mocked_bindings", asNamespace("testthat"), inherits = FALSE))
  rs <- data.frame(subject = rep(c("A", "B"), each = 3), time = rep(1:3, 2),
                   correlation_time = rep(c(0, 2, 1), 2), cholesky = c(1, 4, 2, NA, NA, NA))
  local_mocked_bindings(.diag_residuals = function(fit) rs)
  out <- .diag_acf(NULL, max_lag = 1L)
  expect_equal(out$n_pairs, 2L)
  expect_equal(out$acf, 10 / sqrt(5 * 20))
  expect_equal(out$bound, 1.96 / sqrt(2))
})

test_that("variograms retain the same empirical and fitted within-subject pairs", {
  d <- datasets::Loblolly
  d$actual <- d$age / 5
  st <- lmm_roles(d, response = "height", subject = "Seed", time_cont = "age")
  fit <- lmm_fit(lmm_spec(st, resid = "SP_EXP", correlation_time = "actual"), st, "nlme")
  fr <- fit$frame
  mats <- lmm_cov_matrices(fit)
  r <- lmm_residuals(fit, "marginal")$residual
  pairs <- do.call(rbind, lapply(names(mats), function(s) {
    i <- which(fr$subject == s)
    t <- fr$correlation_time[i]
    V <- mats[[s]]$V
    take <- upper.tri(V)
    data.frame(lag = round(abs(outer(t, t, "-"))[take], 8),
               empirical = (0.5 * outer(r[i], r[i], "-")^2)[take],
               model = (0.5 * (outer(diag(V), diag(V), "+") - 2 * V))[take])
  }))
  got <- .diag_variogram(fit)
  ref <- stats::aggregate(cbind(empirical, model) ~ lag, data = pairs, mean)
  expect_equal(round(got$lag, 8), ref$lag)
  expect_equal(got$empirical, ref$empirical)
  expect_equal(got$model, ref$model)
  expect_equal(got$n, as.integer(table(pairs$lag)))
})
