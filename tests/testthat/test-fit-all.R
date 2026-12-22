skip_if_not_installed("lme4"); skip_if_not_installed("glmmTMB"); skip_if_not_installed("nlme")

sl <- sleep_study(); fev <- fev_study(); bs <- binary_study()
quiet <- function(x) suppressWarnings(suppressMessages(x))

test_that("fit progress reports completed jobs without changing the result", {
  plan <- lmm_plan(lmm_candidates(fev, space = "marginal", resid = c("VC", "CS")), engines = "nlme")
  events <- list()
  callback <- function(job, fit, completed, total) {
    events[[completed]] <<- list(job = job$job, engine = job$engine,
                                 status = fit$status, completed = completed, total = total)
  }
  with_progress <- quiet(lmm_fit_all(plan, fev, progress = callback))
  without <- quiet(lmm_fit_all(plan, fev))
  expect_identical(with_progress$table, without$table)
  expect_equal(length(events), plan$n_fits)
  expect_equal(vapply(events, `[[`, 0L, "completed"), seq_len(plan$n_fits))
  expect_equal(vapply(events, `[[`, 0L, "total"), rep(plan$n_fits, plan$n_fits))
  expect_equal(vapply(events, `[[`, "", "job"), with_progress$table$job)
  expect_equal(vapply(events, `[[`, "", "status"), with_progress$table$status)
  expect_error(lmm_fit_all(plan, fev, progress = 1), class = "lmmlab_bad_arg")
})

test_that("control argument: written into the generated code, validated, not part of the hash", {
  sp <- lmm_spec(sl, ranef = "RI_SLOPE_UN")
  ctl <- "control = lme4::lmerControl(optimizer = \"bobyqa\")"
  code <- unclass(lmm_code(sp, "lme4", control = ctl))
  n <- length(code)
  expect_equal(code[n], ")")
  expect_equal(code[n - 1L], paste0("  ", ctl))
  expect_match(code[n - 2L], ",$")
  expect_silent(parse(text = code))
  for (e in c("nlme", "glmmTMB")) {
    c2 <- unclass(lmm_code(sp, e, control = "control = list()"))
    expect_silent(parse(text = c2)); expect_equal(sum(grepl("^  control = ", c2)), 1L)
  }
  m <- lmm_spec(fev)
  cm <- unclass(lmm_code(m, "mmrm", control = "control = mmrm::mmrm_control(method = \"Kenward-Roger\")"))
  expect_equal(sum(grepl("control = ", cm)), 1L)                      # replaces, never duplicates
  expect_match(cm[grepl("control = ", cm)], "Kenward-Roger")
  expect_identical(lmm_code(sp, "lme4"), lmm_code(sp, "lme4", control = NULL))
  expect_error(lmm_code(sp, "lme4", control = "bobyqa"), class = "lmmlab_bad_arg")
  expect_error(lmm_code(sp, "lme4", control = c("control = a", "control = b")), class = "lmmlab_bad_arg")
  expect_error(lmm_code(sp, control = ctl), class = "lmmlab_bad_arg")   # needs a single engine
  expect_identical(sp$hash, lmm_spec(sl, ranef = "RI_SLOPE_UN")$hash)
  f <- quiet(lmm_fit(sp, sl, "lme4", control = ctl))
  expect_identical(f$control, ctl); expect_match(f$code[length(f$code) - 1L], "bobyqa")
  expect_equal(f$logLik, quiet(lmm_fit(sp, sl, "lme4"))$logLik, tolerance = 1e-6)
})

test_that("ladder table: every engine starts at the default, rungs are numbered and resolved", {
  t <- lmmlab:::.ladder_tbl()
  expect_setequal(unique(t$engine), c("mmrm", "nlme", "lme4", "glmmTMB"))
  for (e in unique(t$engine)) {
    r <- t[t$engine == e, ]
    expect_equal(as.integer(r$rung), seq_len(nrow(r)), info = e)
    expect_false(nzchar(r$control[1L]), info = e)                     # rung 1 = engine default, no control
    expect_true(all(nzchar(r$control[-1L])), info = e)
  }
  expect_match(lmmlab:::.ladder_rungs(lmm_spec(sl), "lme4")$control[2L], "lmerControl")
  gs <- lmm_spec(bs)
  expect_match(lmmlab:::.ladder_rungs(gs, "lme4")$control[2L], "glmerControl")
  expect_match(lmmlab:::.ladder_rungs(lmm_spec(fev, resid = "AR1"), "nlme")$control[2L], "glsControl")
  expect_match(lmmlab:::.ladder_rungs(lmm_spec(sl), "nlme")$control[2L], "lmeControl")
  expect_equal(nrow(lmmlab:::.ladder_rungs(fev_spec <- lmm_spec(fev), "mmrm")), 1L)
  for (e in c("nlme", "lme4", "glmmTMB")) {                           # every resolved control parses
    for (cc in lmmlab:::.ladder_rungs(lmm_spec(sl), e)$control[-1L]) expect_silent(parse(text = cc))
  }
})

test_that("ladder selection rule", {
  pick <- lmmlab:::.ladder_pick
  expect_equal(pick(c("ok")), 1L)
  expect_equal(pick(c("nonconverged", "ok", "ok")), 2L)
  expect_equal(pick(c("error", "nonconverged")), 2L)                  # best failing status
  expect_equal(pick(c("nonconverged", "nonconverged")), 1L)            # ties: earliest
  expect_equal(pick(c("nonconverged", "error", "nonconverged")), 1L)
  expect_equal(pick(c("singular", "ok")), 1L)                          # singular stops the ladder
  expect_equal(pick(c("warning", "ok")), 1L)
  expect_equal(pick(c("error", "error", "error")), 1L)
})

test_that("ladder rescues what another optimizer can fit, and says so", {
  sp <- lmm_spec(sl, design = "mixed", ranef = "RI_SLOPE_UN", resid = "SP_EXP")
  base <- quiet(lmm_fit(sp, sl, "nlme"))
  expect_equal(base$status, "error")                                   # nlminb: iteration limit
  f <- quiet(lmm_fit_ladder(sp, sl, "nlme"))
  expect_equal(f$status, "ok"); expect_equal(f$rung, 2L)
  expect_equal(f$attempts$status, c("error", "ok"))
  expect_equal(f$logLik, -862.0866, tolerance = 1e-6)
  expect_match(f$code[length(f$code) - 1L], "opt = \"optim\"")
  expect_output(print(f), "attempt 2 of 2 used \\(optim\\)")
  expect_identical(f$engine_default, FALSE)
  # glmmTMB false convergence (8) on the unstructured R side: second rung is clean, same likelihood
  g <- quiet(lmm_fit_ladder(lmm_spec(fev), fev, "glmmTMB"))
  expect_equal(g$attempts$status, c("nonconverged", "ok"))
  expect_equal(g$rung, 2L); expect_equal(g$logLik, quiet(lmm_fit(lmm_spec(fev), fev, "mmrm"))$logLik, tolerance = 1e-5)
  expect_equal(g$attempts$logLik[1L], g$attempts$logLik[2L], tolerance = 1e-6)
})

test_that("ladder does not run when it is not needed, and refuses bad results", {
  one <- quiet(lmm_fit_ladder(lmm_spec(sl, ranef = "RI_SLOPE_UN"), sl, "lme4"))
  expect_equal(nrow(one$attempts), 1L); expect_equal(one$rung, 1L); expect_true(is.na(one$ladder_note))
  mm <- quiet(lmm_fit_ladder(lmm_spec(fev), fev, "mmrm"))
  expect_equal(nrow(mm$attempts), 1L); expect_null(mm$control)
  # a singular fit is a property of data and model: the ladder stops at once
  d <- lme4::cbpp; d$y <- as.integer(d$incidence > 0); d$per <- as.numeric(d$period)
  st <- lmm_roles(d, response = "y", subject = "herd", time_cont = "per")
  s <- quiet(lmm_fit_ladder(lmm_spec(st), st, "lme4"))
  expect_equal(s$status, "singular"); expect_equal(nrow(s$attempts), 1L)
  # Optimizer results can differ by platform; whichever rung is accepted must be selected.
  b <- quiet(lmm_fit_ladder(lmm_spec(sl, ranef = "RI_SLOPE_DIAG"), sl, "glmmTMB"))
  expect_equal(nrow(b$attempts), 2L)
  if (b$attempts$status[2L] %in% c("ok", "warning", "singular")) {
    expect_true(is.finite(b$attempts$logLik[2L]))
    expect_equal(b$rung, 2L); expect_identical(b$status, b$attempts$status[2L])
    expect_true(is.na(b$ladder_note))
  } else {
    expect_equal(b$attempts$status[2L], "nonconverged")
    expect_false(is.finite(b$attempts$logLik[2L]))
    expect_equal(b$rung, 1L); expect_identical(b$status, b$attempts$status[1L])
    expect_identical(b$ladder_note, "all attempts failed the status rules")   # non-finite likelihoods cannot agree
  }
  # all attempts fail with the same likelihood: the flag is not an optimizer artefact
  cs <- count_study()
  p <- quiet(lmm_fit_ladder(lmm_spec(cs, family = "poisson", fixed = ~ YEAR + HEIGHT), cs, "lme4"))
  expect_equal(nrow(p$attempts), 3L); expect_equal(p$status, "nonconverged")
  expect_match(p$ladder_note, "does not depend on the optimizer")
  expect_equal(diff(range(p$attempts$logLik)), 0, tolerance = 1e-4)
})

test_that("candidates: grid, validator reasons, exclusions", {
  c1 <- lmm_candidates(fev, space = "marginal")
  expect_equal(nrow(c1$table), nrow(lmm_cov_list())); expect_true(all(c1$table$status == "kept"))
  expect_equal(c1$table$cand, sprintf("c%03d", seq_len(nrow(c1$table))))
  expect_equal(c1$table$resid, lmm_cov_list()$id)                      # registry order
  for (i in seq_len(nrow(c1$table))) {
    sp <- c1$specs[[c1$table$cand[i]]]
    expect_identical(c1$table$spec_hash[i], sp$hash)
    expect_identical(c1$table$engines[i], paste(lmmlab:::.fit_engines(sp), collapse = ","))
  }
  expect_equal(c1$table$engines[c1$table$resid == "ARMA11"], "nlme")
  expect_equal(c1$table$engines[c1$table$resid == "ANTE1"], "mmrm")
  expect_output(print(c1), "16 kept, 0 excluded")
  # sleepstudy has no visit factor: visit-based structures are rejected by the validator itself
  c2 <- lmm_candidates(sl)
  ex <- c2$table[c2$table$status == "excluded", ]
  expect_true(all(c("UN", "AR1", "CS") %in% ex$resid))
  expect_true(all(grepl("time_cat", ex$reason[ex$resid == "UN"])))
  expect_equal(c2$table$ranef[c2$table$status == "kept" & c2$table$design == "ranef"], c("RI", "RI_SLOPE_DIAG", "RI_SLOPE_UN"))
  expect_output(print(c2), "excluded:")
  # user exclusion needs a reason
  c3 <- lmm_candidates(fev, space = "marginal", exclude = c(UN = "too many parameters for the pilot"))
  expect_equal(c3$table$status[c3$table$resid == "UN"], "excluded")
  expect_match(c3$table$reason[c3$table$resid == "UN"], "too many parameters")
  expect_error(lmm_candidates(fev, exclude = c(UN = "")), class = "lmmlab_bad_arg")
  expect_error(lmm_candidates(fev, exclude = "UN"), class = "lmmlab_bad_arg")
  expect_error(lmm_candidates(fev, resid = "NOPE"), class = "lmmlab_bad_arg")
  expect_error(lmm_candidates(fev, design = "marginal"), class = "lmmlab_bad_arg")
  expect_error(lmm_candidates(bs, space = "marginal"), class = "lmmlab_bad_arg")   # non-Gaussian: G side only
  # mixed space = ranef x resid
  c4 <- lmm_candidates(fev, space = "mixed", ranef = "RI", resid = c("AR1", "SP_EXP"))
  expect_equal(nrow(c4$table), 2L); expect_equal(c4$table$design, c("mixed", "mixed"))
})

test_that("candidates: equal spacing is checked against the data, include puts it back", {
  d <- mmrm::fev_data; d$VISITN <- c(1, 2, 4, 8)[d$VISITN]            # unequally spaced coordinates
  st <- lmm_roles(lmm_propose_roles(d), response = "FEV1")
  c1 <- lmm_candidates(st, space = "marginal", resid = c("AR1", "ARH1", "CS", "SP_EXP"))
  r <- setNames(c1$table$status, c1$table$resid)
  expect_equal(r[["AR1"]], "excluded"); expect_equal(r[["ARH1"]], "excluded")
  expect_equal(r[["CS"]], "kept"); expect_equal(r[["SP_EXP"]], "kept")  # continuous-time structure: fine
  expect_match(c1$table$reason[c1$table$resid == "AR1"], "unequally spaced")
  c2 <- lmm_candidates(st, space = "marginal", resid = c("AR1", "CS"), include = "AR1")
  expect_equal(c2$table$status, c("kept", "kept"))
  eq <- lmm_candidates(fev, space = "marginal", resid = c("AR1", "CS"))
  expect_equal(eq$table$status, c("kept", "kept"))                     # equally spaced data: nothing to flag
})

test_that("plan: counts before fitting, engine choices, cap", {
  c1 <- lmm_candidates(fev, space = "marginal")
  p <- lmm_plan(c1)
  expect_equal(p$n_fits, 16L); expect_equal(sum(p$jobs$status == "planned"), 16L)
  expect_equal(p$jobs$job, sprintf("j%03d", 1:16))
  expect_equal(p$jobs$engine[p$jobs$cand == "c001"], "nlme")           # VC: mmrm cannot, nlme is the first that can
  expect_equal(p$jobs$engine[p$jobs$cand == "c012"], "mmrm")
  expect_equal(p$n_attempts_max, sum(p$jobs$rungs))
  expect_output(print(p), "16 fits \\(0 skipped\\)")
  p2 <- lmm_plan(c1, engines = c("mmrm", "nlme"))
  expect_equal(p2$n_fits + sum(p2$jobs$status == "skipped"), 32L)
  sk <- p2$jobs[p2$jobs$status == "skipped", ]
  expect_true(all(nzchar(sk$reason)) && all(grepl("cannot fit this candidate", sk$reason)))
  expect_true("c001" %in% sk$cand && "mmrm" %in% sk$engine[sk$cand == "c001"])
  expect_error(lmm_plan(c1, max_fits = 5L), class = "lmmlab_plan_cap")
  expect_error(lmm_plan(c1, engines = "sas"), class = "lmmlab_bad_arg")
  expect_error(lmm_plan("x"), class = "lmmlab_bad_arg")
})

test_that("fit_all on a marginal grid: known answers, determinism, direct-engine agreement", {
  pl <- lmm_plan(lmm_candidates(fev, space = "marginal"))
  a <- quiet(lmm_fit_all(pl, fev)); b <- quiet(lmm_fit_all(pl, fev))
  expect_identical(lmm_fit_table(a), lmm_fit_table(b))                 # two runs, identical table
  t <- lmm_fit_table(a)
  expect_equal(nrow(t), 16L); expect_true(all(t$status == "ok")); expect_true(all(t$rung == 1L))
  expect_false(is.unsorted(t$job)); expect_false(any(grepl("second|elapsed|seconds", names(t))))
  ll <- setNames(t$logLik, t$resid)
  expect_equal(ll[["UN"]], -1715.0411, tolerance = 1e-6)               # known answers from the probe
  expect_equal(ll[["CS"]], -1776.2399, tolerance = 1e-6)
  expect_equal(ll[["AR1"]], -1777.9646, tolerance = 1e-6)
  expect_equal(unname(ll[["SP_EXP"]]), unname(ll[["AR1"]]), tolerance = 1e-5)   # exp(-|dt|/r) on unit spacing = AR1
  expect_equal(names(a$seconds), t$job); expect_true(all(a$seconds >= 0))
  # table rows equal single fits
  f <- lmm_get_fit(a, "j012"); expect_equal(f$logLik, t$logLik[t$job == "j012"]); expect_equal(t$AIC[t$job == "j012"], unname(f$ic["AIC"]))
  expect_error(lmm_get_fit(a, "j999"), class = "lmmlab_bad_arg")
  expect_output(print(a), "16 fits: ok = 16")
  # independent check against direct nlme calls for the spatial structures
  d <- fev$data_obj$data; d <- d[order(d$USUBJID, d$VISITN), ]
  for (cl in c("corSpher", "corLin")) {
    g <- nlme::gls(FEV1 ~ ARMCD * AVISIT + FEV1_BL, data = d, method = "REML", na.action = stats::na.omit,
                   correlation = get(cl, asNamespace("nlme"))(form = ~ VISITN | USUBJID))
    id <- if (cl == "corSpher") "SP_SPH" else "SP_LIN"
    expect_equal(ll[[id]], as.numeric(logLik(g)), tolerance = 1e-6, info = id)
  }
  # on four unit-spaced visits both families express the same lag-1 correlation model
  expect_equal(ll[["SP_SPH"]], ll[["SP_LIN"]], tolerance = 1e-5)
})

test_that("fit_all: order of rows does not change the numbers; wrong data is refused", {
  rev_d <- mmrm::fev_data[rev(seq_len(nrow(mmrm::fev_data))), ]
  st2 <- lmm_roles(lmm_propose_roles(rev_d), response = "FEV1")
  res <- c("UN", "CS", "AR1", "TOEP")
  a <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(fev, space = "marginal", resid = res)), fev))
  b <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(st2, space = "marginal", resid = res)), st2))
  expect_equal(lmm_fit_table(a)$logLik, lmm_fit_table(b)$logLik, tolerance = 1e-6)
  expect_equal(lmm_fit_table(a)$BIC, lmm_fit_table(b)$BIC, tolerance = 1e-6)
  pl <- lmm_plan(lmm_candidates(fev, space = "marginal", resid = "CS"))
  expect_error(lmm_fit_all(pl, sl), class = "lmmlab_hash_mismatch")
  expect_error(lmm_fit_all("x", fev), class = "lmmlab_bad_arg")
})

test_that("completed jobs survive an interrupted checkpointed run", {
  pl <- lmm_plan(lmm_candidates(fev, space = "marginal", resid = c("VC", "CS")), engines = "nlme")
  checkpoint <- tempfile()
  on.exit(unlink(checkpoint, recursive = TRUE), add = TRUE)
  expect_error(lmm_fit_all(pl, fev, checkpoint = checkpoint, progress = function(...) stop("interrupted")), "interrupted")
  path <- file.path(.fit_checkpoint_dir(pl, checkpoint), "j001.rds")
  saved <- readRDS(path)
  saved$seconds <- 123
  saveRDS(saved, path)
  result <- lmm_fit_all(pl, fev, checkpoint = checkpoint)
  expect_identical(unname(result$seconds["j001"]), 123)
  expect_equal(result$table, lmm_fit_all(pl, fev)$table)
  expect_length(list.files(dirname(path)), 2L)
})

test_that("fit_all: random-effect grid, mixed rescue, GLMM, failures are rows not exceptions", {
  g <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(sl, space = "ranef")), sl))
  t <- lmm_fit_table(g)
  expect_equal(t$ranef, c("RI", "RI_SLOPE_DIAG", "RI_SLOPE_UN")); expect_true(all(t$design == "ranef"))
  expect_equal(t$engine, rep("nlme", 3))                                 # first supported engine
  expect_true(all(t$status == "ok"))
  expect_equal(t$npar_cov, c(2L, 3L, 4L))
  # the default grid of a continuous-time study: VC and the spatial R-side structures plus the G side
  full <- lmm_candidates(sl)
  expect_equal(full$table$resid[full$table$status == "kept" & full$table$design == "marginal"],
               c("VC", "SP_EXP", "SP_GAU", "SP_SPH", "SP_LIN"))
  ft <- lmm_fit_table(quiet(lmm_fit_all(lmm_plan(full), sl)))
  expect_equal(nrow(ft), 8L); expect_true(all(ft$status == "ok"))
  expect_equal(ft$npar_cov[ft$resid %in% "VC"], 1L)
  m <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(sl, space = "mixed", ranef = "RI_SLOPE_UN", resid = "SP_EXP")), sl))
  expect_equal(lmm_fit_table(m)$status, "ok"); expect_equal(lmm_fit_table(m)$rung, 2L)
  expect_equal(lmm_fit_table(m)$n_attempts, 2L)
  # binary GLMM: three G structures, table complete and deterministic whatever the statuses are
  bg <- lmm_plan(lmm_candidates(bs))
  x <- quiet(lmm_fit_all(bg, bs)); y <- quiet(lmm_fit_all(bg, bs))
  expect_equal(nrow(lmm_fit_table(x)), 3L); expect_identical(lmm_fit_table(x), lmm_fit_table(y))
  expect_true(all(lmm_fit_table(x)$status %in% c("ok", "warning", "singular", "nonconverged", "error")))
  expect_true(all(lmm_fit_table(x)$family == "binomial"))
  # a failing job stays a row
  d <- fev$data_obj$data
  w <- data.frame(id = rep(1:30, each = 3), v = rep(c("A", "B", "C"), 30))
  w$y <- rep(sin(seq_len(30) * 1.7) * 3, each = 3) + ifelse(w$v == "A", 1, 2 + cos(seq_len(30) * 2.3)[w$id])
  wt <- lmm_roles(w, response = "y", subject = "id", time_cat = "v")
  fl <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(wt, fixed = ~ v, space = "marginal", resid = c("UN", "CS"))), wt))
  tt <- lmm_fit_table(fl)
  expect_equal(tt$status[tt$resid == "UN"], "error"); expect_equal(tt$status[tt$resid == "CS"], "ok")
  expect_true(is.na(tt$logLik[tt$resid == "UN"]))
})
