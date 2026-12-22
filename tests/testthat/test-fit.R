skip_if_not_installed("mmrm"); skip_if_not_installed("nlme")

fev <- fev_study(); fd <- fev$data_obj$data
sl <- sleep_study(); sd <- sl$data_obj$data
fit_uncached <- function(spec, study, e) suppressWarnings(suppressMessages(lmm_fit(spec, study, e)))

# fits reused across tests (each fit once)
f_un_m <- fit_uncached(lmm_spec(fev), fev, "mmrm")
f_un_n <- fit_uncached(lmm_spec(fev), fev, "nlme")

test_that("one record layout for every engine; same model gives the same numbers", {
  for (f in list(f_un_m, f_un_n)) {
    expect_s3_class(f, "lmm_fit")
    expect_equal(f$status, "ok")
    expect_equal(c(f$nobs, f$n_subjects, f$rank_x, f$npar_fixed, f$npar_cov), c(537L, 197L, 9L, 9L, 10L))
    expect_equal(f$npar_cov, f$npar_cov_registry)
    expect_named(f$coef, c("term", "estimate", "se", "df", "statistic", "p.value"))
    expect_equal(nrow(f$frame), 537L)
  }
  expect_equal(f_un_m$logLik, f_un_n$logLik, tolerance = 1e-7)
  expect_equal(f_un_m$ic, f_un_n$ic, tolerance = 1e-7)
  expect_equal(f_un_m$coef$estimate, f_un_n$coef$estimate, tolerance = 1e-4)
  expect_equal(f_un_m$coef$term, f_un_n$coef$term)
  expect_equal(f_un_m$frame$.row, f_un_n$frame$.row)
  expect_equal(f_un_m$frame$fitted, f_un_n$frame$fitted, tolerance = 1e-6)
  expect_match(f_un_m$df_method, "Satterthwaite"); expect_match(f_un_n$df_method, "residual")
  expect_equal(f_un_m$versions[["mmrm"]], as.character(utils::packageVersion("mmrm")))
  expect_output(print(f_un_m), "status: ok")
  expect_equal(lmm_coef(f_un_m), f_un_m$coef)
})

test_that("information criteria follow the documented rule (hand computed)", {
  f <- f_un_m
  ll <- f$logLik; k <- 10; n <- 537 - 9
  expect_equal(f$ic[["AIC"]], -2 * ll + 2 * k)
  expect_equal(f$ic[["BIC"]], -2 * ll + k * log(n))
  expect_equal(f$ic[["AICc"]], -2 * ll + 2 * k + 2 * k * (k + 1) / (n - k - 1))
  expect_equal(unname(c(f$ic[["k"]], f$ic[["n"]])), c(k, n))
  # ML: fixed parameters count and n = nobs
  ml <- fit_uncached(lmm_spec(fev, resid = "CS", estimation = "ML"), fev, "nlme")
  kk <- 9 + 2
  expect_equal(unname(c(ml$ic[["k"]], ml$ic[["n"]])), c(kk, 537))
  expect_equal(ml$ic[["AIC"]], -2 * ml$logLik + 2 * kk)
  expect_match(ml$ic_rule, "^ML")
  # engines agree under ML too
  mlm <- fit_uncached(lmm_spec(fev, resid = "CS", estimation = "ML"), fev, "mmrm")
  expect_equal(mlm$ic, ml$ic, tolerance = 1e-7)
})

test_that("per-subject covariance matrices agree between mmrm and gls for every subject", {
  for (rs in c("UN", "AR1", "CSH")) {
    sp <- lmm_spec(fev, resid = rs)
    a <- fit_uncached(sp, fev, "mmrm"); b <- fit_uncached(sp, fev, "nlme")
    ma <- lmm_cov_matrices(a); mb <- lmm_cov_matrices(b)
    expect_equal(names(ma), names(mb))
    expect_length(ma, 197L)
    scale <- max(vapply(ma, function(m) max(abs(m$V)), numeric(1)))
    worst <- max(vapply(names(ma), function(s) max(abs(ma[[s]]$V - mb[[s]]$V)), numeric(1))) / scale
    expect_lt(worst, 1e-4, label = paste(rs, "max |V_mmrm - V_gls| relative to the covariance scale"))
    expect_equal(dim(ma[[1L]]$V), rep(sum(a$frame$subject == names(ma)[1L]), 2L))
    expect_equal(rownames(ma[[1L]]$V), a$frame$visit[a$frame$subject == names(ma)[1L]])
    expect_null(ma[[1L]]$G)
  }
  expect_error(lmm_cov_matrices(f_un_m, "NOPE"), class = "lmmlab_bad_arg")
  one <- lmm_cov_matrices(f_un_m, subjects = c("PT1", "PT2"))
  expect_equal(names(one), c("PT1", "PT2"))
})

test_that("gls without a correlation structure: VC and DIAG_HET matrices", {
  vc <- fit_uncached(lmm_spec(fev, resid = "VC"), fev, "nlme")
  m <- lmm_cov_matrices(vc, "PT1")[[1L]]$V
  expect_equal(m, diag(vc$varcomp$sigma^2, nrow(m)), ignore_attr = TRUE)
  dh <- fit_uncached(lmm_spec(fev, resid = "DIAG_HET"), fev, "nlme")
  rel <- stats::coef(dh$native$modelStruct$varStruct, unconstrained = FALSE, allCoef = TRUE)   # sd ratio by visit, reference = 1
  mm <- lmm_cov_matrices(dh, "PT1")[[1L]]
  expect_equal(unname(diag(mm$V)), unname(dh$varcomp$sigma^2 * rel[rownames(mm$V)]^2), tolerance = 1e-8)
  expect_equal(mm$V[upper.tri(mm$V)], rep(0, sum(upper.tri(mm$V))))
})

test_that("random-effect models: V = Z G Z' + R holds for every subject", {
  cases <- list(list(ranef = "RI"), list(ranef = "RI_SLOPE_UN"), list(ranef = "RI_SLOPE_DIAG"),
                list(ranef = "RI", resid = "SP_EXP"))
  for (cs in cases) {
    sp <- do.call(lmm_spec, c(list(sl), cs))
    f <- fit_uncached(sp, sl, "nlme")
    expect_equal(f$status, "ok", info = paste(cs, collapse = "+"))
    ms <- lmm_cov_matrices(f)
    expect_length(ms, 18L)
    worst <- max(vapply(ms, function(m) max(abs(m$Z %*% m$G %*% t(m$Z) + m$R - m$V)), numeric(1)))
    expect_lt(worst, 1e-8, label = paste(cs, collapse = "+"))
    expect_equal(ncol(ms[[1L]]$Z), nrow(ms[[1L]]$G))
    expect_equal(nrow(ms[[1L]]$G), c(RI = 1L, RI_SLOPE_UN = 2L, RI_SLOPE_DIAG = 2L)[[cs$ranef]])
    expect_equal(f$npar_cov, f$npar_cov_registry)
  }
  d <- as.matrix(lmm_cov_matrices(fit_uncached(lmm_spec(sl, ranef = "RI_SLOPE_DIAG"), sl, "nlme"), "308")[[1L]]$G)
  expect_equal(d[1L, 2L], 0)            # uncorrelated structure
})

test_that("residual types", {
  prep <- fd
  for (f in list(f_un_m, f_un_n)) {
    X <- stats::model.matrix(stats::as.formula(f$spec$fixed$formula), prep[f$frame$.row, ])
    xb <- as.numeric(X[, f$coef$term] %*% f$coef$estimate)
    rm <- lmm_residuals(f, "marginal")
    expect_equal(rm$residual, f$frame$observed - xb, tolerance = 1e-6)       # independent of the engine
    expect_equal(lmm_residuals(f, "conditional")$residual, rm$residual)        # no random effects: equal
    ms <- lmm_cov_matrices(f)
    pe <- lmm_residuals(f, "pearson"); ch <- lmm_residuals(f, "cholesky")
    s <- "PT1"; i <- which(f$frame$subject == s)
    expect_equal(pe$residual[i], unname(rm$residual[i] / sqrt(diag(ms[[s]]$V))))
    L <- t(chol(ms[[s]]$V))
    expect_equal(as.numeric(L %*% ch$residual[i]), rm$residual[i], tolerance = 1e-8)        # r = L r*
    expect_false(anyNA(ch$residual))
    expect_equal(mean(ch$residual^2), 1, tolerance = 0.15)                                  # decorrelated, unit variance
  }
  expect_equal(lmm_residuals(f_un_m, "cholesky")$residual, lmm_residuals(f_un_n, "cholesky")$residual, tolerance = 1e-3)
  expect_named(lmm_residuals(f_un_m), c(".row", "subject", "visit", "time", "observed", "fitted", "residual", "type"))
  # lme: conditional residuals differ from marginal and are smaller on average
  f <- fit_uncached(lmm_spec(sl, ranef = "RI_SLOPE_UN"), sl, "nlme")
  rc <- lmm_residuals(f, "conditional")$residual; rmm <- lmm_residuals(f, "marginal")$residual
  expect_equal(rc, as.numeric(stats::residuals(f$native, level = 1)))
  expect_lt(sum(rc^2), sum(rmm^2))
  expect_equal(sum(is.na(lmm_residuals(f, "cholesky")$residual)), 0L)
})

test_that("errors are records, not exceptions", {
  bad <- fit_uncached(lmm_spec(sl, ranef = "RI_SLOPE_UN", resid = "SP_EXP", design = "mixed"), sl, "nlme")
  expect_equal(bad$status, "error")
  expect_match(bad$reasons$text[1L], "nlminb|convergence")
  expect_true(is.na(bad$logLik))
  expect_output(print(bad), "status: error")
  expect_error(lmm_coef(bad), class = "lmmlab_fit_failed")
  expect_error(lmm_residuals(bad), class = "lmmlab_fit_failed")
  expect_error(lmm_cov_matrices(bad), class = "lmmlab_fit_failed")
  # degenerate unstructured covariance (two identical visits): both engines report an error, no R exception
  w <- data.frame(id = rep(1:30, each = 3), v = rep(c("A", "B", "C"), 30))
  e1 <- cos(seq_len(30) * 2.3)
  w$y <- rep(sin(seq_len(30) * 1.7) * 3, each = 3) + ifelse(w$v == "A", 1, 2 + e1[w$id])
  st <- lmm_roles(w, response = "y", subject = "id", time_cat = "v")
  for (e in c("mmrm", "nlme")) expect_equal(fit_uncached(lmm_spec(st, resid = "UN", fixed = ~ v), st, e)$status, "error", info = e)
})

test_that("status rules (applied to a real extraction with controlled defects)", {
  f <- f_un_m
  ex <- list(logLik = f$logLik, npar_fixed = f$npar_fixed, npar_cov = f$npar_cov, nobs = f$nobs, n_subjects = f$n_subjects,
             rank = f$rank_x, converged = TRUE, reasons = .no_reasons(), coef = f$coef, df_method = f$df_method,
             optimizer = f$optimizer, varcomp = f$varcomp, frame = f$frame)
  redo <- function(ex = ex0, warns = character()) .finish_ok(f, f$native, ex, warns, character(), 0, f$spec)
  ex0 <- ex
  expect_equal(redo()$status, "ok")
  expect_equal(redo(warns = "some harmless note")$status, "warning")
  expect_equal(redo(warns = "boundary (singular) fit: see help('isSingular')")$status, "singular")
  expect_equal(redo(warns = "Model failed to converge with max|grad| = 0.1")$status, "nonconverged")
  e <- ex0; e$converged <- FALSE; expect_equal(redo(e)$status, "nonconverged")
  e <- ex0; e$logLik <- NA_real_; r <- redo(e); expect_equal(r$status, "nonconverged"); expect_true(is.na(r$ic[["AIC"]]))
  e <- ex0; e$npar_cov <- 9L; r <- redo(e); expect_equal(r$status, "warning"); expect_match(r$reasons$text, "registry 10")
  e <- ex0; e$reasons <- data.frame(level = "singular", text = "x", stringsAsFactors = FALSE)
  r <- redo(e, warns = c("note", "Hessian is not positive definite"))
  expect_equal(r$status, "nonconverged")                    # worst wins
  expect_equal(nrow(r$reasons), 3L)
  # classification of free text
  expect_equal(.classify_text(c("converge problem", "Hessian", "iteration limit reached", "singular fit", "hello")),
               c("nonconverged", "nonconverged", "nonconverged", "singular", "warning"))
  expect_equal(.worst("singular", "warning"), "singular")
  # natural example: a random intercept with no between-subject variance gives an unusable variance-parameter covariance
  n <- 12; tt <- 0:3
  d <- do.call(rbind, lapply(seq_len(n), function(i) data.frame(id = i, t = tt,
        y = 10 + 2 * tt + c(1, -1, 1, -1) * ((i %% 3) - 1) * (1 + 0.1 * i))))
  st <- lmm_roles(d, response = "y", subject = "id", time_cont = "t")
  subject_residual_means <- vapply(split(d$y - 10 - 2 * d$t, d$id), mean, numeric(1))
  expect_equal(unname(subject_residual_means), rep(0, n), tolerance = 1e-12)
  r <- fit_uncached(lmm_spec(st, ranef = "RI"), st, "nlme")
  expect_false(r$status %in% c("ok", "error"))
  expect_true(any(grepl("variance parameters|singular", r$reasons$text)))
})

test_that("argument checks", {
  sp <- lmm_spec(fev)
  expect_error(lmm_fit(sp, sl), class = "lmmlab_hash_mismatch")
  expect_error(lmm_fit(sp, fev, "lme4"), class = "lmmlab_spec_engine")             # unsupported for a marginal spec
  expect_error(lmm_fit(sp, fev, "sas"), class = "lmmlab_bad_arg")
  expect_error(lmm_fit("x", fev), class = "lmmlab_bad_spec")
  d <- fit_uncached(sp, fev, NULL)
  expect_true(d$engine_default); expect_equal(d$engine, "mmrm")
  expect_output(print(d), "default engine")
  expect_equal(fit_uncached(sp, fev, "nlme")$engine_default, FALSE)
  # the default is the first supported engine (mmrm, nlme, lme4, glmmTMB order): a GLMM goes to lme4
  bs <- binary_study()
  g <- fit_uncached(lmm_spec(bs), bs, NULL)
  expect_equal(g$engine, "lme4"); expect_true(g$engine_default)
  expect_error(lmm_fit(lmm_spec(bs), bs, "nlme"), class = "lmmlab_spec_engine")      # quasi-likelihood excluded
})

test_that("mmrm spatial structures: fit works, per-subject matrices point to nlme", {
  f <- fit_uncached(lmm_spec(lmm_roles(fev, time_cat = "AVISIT"), resid = "SP_EXP"), fev, "mmrm")
  expect_equal(f$status, "ok")
  expect_error(lmm_cov_matrices(f), class = "lmmlab_not_available")
  g <- fit_uncached(lmm_spec(lmm_roles(fev, time_cat = "AVISIT"), resid = "SP_EXP"), fev, "nlme")
  expect_equal(f$logLik, g$logLik, tolerance = 1e-6)
  expect_length(lmm_cov_matrices(g, "PT1"), 1L)
})

test_that("a fit is reproducible: two runs give identical numbers and identical record content", {
  a <- fit_uncached(lmm_spec(fev, resid = "AR1"), fev, "nlme"); b <- fit_uncached(lmm_spec(fev, resid = "AR1"), fev, "nlme")
  for (fld in c("logLik", "ic", "coef", "frame", "status", "reasons", "npar_cov", "code", "spec_hash")) {
    expect_identical(a[[fld]], b[[fld]], info = fld)
  }
})

test_that("VC with glmmTMB works when the time is numeric only (no visit variable)", {
  skip_if_not_installed("glmmTMB")
  trees <- as.data.frame(datasets::Loblolly); trees$Seed <- as.character(trees$Seed)
  st <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
  sp <- lmm_spec(st, resid = "VC", fixed = height ~ age + I(age^2))
  code <- unclass(lmm_code(sp, "glmmTMB"))
  expect_true(any(grepl('^data\\$\\.lmm_visit <- factor\\(data\\[\\["age"\\]\\]\\)$', code)))
  expect_true(any(grepl("homdiag\\(0 \\+ \\.lmm_visit \\| Seed\\)", code)))
  expect_no_error(parse(text = code))
  g <- suppressWarnings(lmm_fit(sp, st, "glmmTMB")); n <- suppressWarnings(lmm_fit(sp, st, "nlme"))
  expect_equal(g$status, "ok"); expect_equal(n$status, "ok")
  expect_equal(g$logLik, n$logLik, tolerance = 1e-6)                    # same model, same restricted likelihood
  expect_equal(g$ic[["BIC"]], n$ic[["BIC"]], tolerance = 1e-6)
  expect_equal(g$npar_cov, n$npar_cov)
  # with a visit factor the code still groups by the visit factor
  stv <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cat = "age", time_cont = "age")
  expect_false(any(grepl("\\.lmm_visit <- factor\\(data\\[\\[\"age\"\\]\\]\\)$", unclass(lmm_code(lmm_spec(stv, resid = "VC"), "glmmTMB")))))
})
