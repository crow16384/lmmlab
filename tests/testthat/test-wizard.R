skip_if_not_installed("mmrm"); skip_if_not_installed("lme4"); skip_if_not_installed("glmmTMB"); skip_if_not_installed("png")

quiet <- function(x) suppressWarnings(suppressMessages(x))
old_opts <- options(cli.num_colors = 1, cli.unicode = FALSE)
nowhere <- function(x) invisible(NULL)
# evaluates a generated script; the plots it prints go to a null device (no Rplots.pdf)
eval_script <- function(path, env) {
  grDevices::pdf(NULL); on.exit(grDevices::dev.off())
  quiet(eval(parse(text = readLines(path)), env))
}

Qc <- function(...) lmmlab:::.Q(...)
fev <- mmrm::fev_data

# ---- answer blocks of the fev_data MMRM scenario (question ids in the order the wizard asks) ----
blk <- list(
  data = list(data.continue = TRUE),
  roles = list(roles.response = "FEV1", roles.subject = "USUBJID", roles.time_kind = "visit", roles.time_cat = "AVISIT",
               roles.group = "ARMCD", roles.baseline = "FEV1_BL", roles.covariates = character(), roles.advanced = FALSE, roles.accept = TRUE),
  model = list(model.family = "gaussian", model.estimation = "REML", model.interaction = TRUE, model.baseline_by_time = FALSE,
               model.fixed = "", model.accept = TRUE),
  structures = list(structures.space = "marginal", structures.restrict = TRUE, structures.resid = c("UN", "CS", "AR1"),
                    structures.exclude = character(), structures.accept = TRUE),
  plan = list(plan.engines = "first", plan.max_fits = 200, plan.accept = TRUE),
  fit = list(fit.confirm = TRUE),
  compare = list(compare.criterion = "BIC", compare.corridor = 2),
  select = list(select.job = "j001"),
  diagnose = list(diagnose.influence = "no", diagnose.plots = c("resid_fitted", "qq")))
upto <- function(last) do.call(c, unname(blk[seq_len(match(last, names(blk)))]))
run_wizard <- function(answers, ...) quiet(lmm_wizard(fev, name = "mmrm::fev_data", prompt = lmm_prompt_script(answers), show_plots = FALSE, out = nowhere, ...))

test_that("answers are validated by type", {
  ck <- lmmlab:::.check_answer
  expect_true(ck(Qc("a", "t", "confirm"), TRUE)$ok); expect_false(ck(Qc("a", "t", "confirm"), "yes")$ok); expect_false(ck(Qc("a", "t", "confirm"), NA)$ok)
  q <- Qc("a", "t", "choice", c("", "x", "y"))
  expect_true(ck(q, "x")$ok); expect_true(ck(q, "")$ok); expect_false(ck(q, "z")$ok); expect_false(ck(q, c("x", "y"))$ok); expect_false(ck(q, 1)$ok)
  m <- Qc("a", "t", "multi", c("x", "y", "z"), min = 1L)
  expect_equal(ck(m, c("y", "x", "y"))$value, c("y", "x")); expect_false(ck(m, character())$ok); expect_false(ck(m, "w")$ok)
  expect_true(ck(Qc("a", "t", "multi", c("x", "y")), NULL)$ok)
  tx <- Qc("a", "t", "text"); expect_equal(ck(tx, "  ab ")$value, "ab"); expect_false(ck(tx, "")$ok); expect_false(ck(tx, NA_character_)$ok)
  expect_true(ck(Qc("a", "t", "text", required = FALSE), "")$ok); expect_equal(ck(Qc("a", "t", "text", required = FALSE), NULL)$value, "")
  nn <- Qc("a", "t", "number", min = 1, max = 9)
  expect_equal(ck(nn, 5L)$value, 5); expect_false(ck(nn, 0)$ok); expect_false(ck(nn, 10)$ok); expect_false(ck(nn, Inf)$ok); expect_false(ck(nn, "5")$ok)
})

test_that("scripted prompt checks ids, order and answers", {
  q1 <- Qc("one", "t", "confirm", default = TRUE); q2 <- Qc("two", "t", "text")
  p <- lmm_prompt_script(list(one = FALSE, two = "x"))
  expect_false(p(q1)); expect_equal(p(q2), "x")
  expect_error(p(q1), class = "lmmlab_prompt_exhausted")
  expect_error(lmm_prompt_script(list(one = TRUE))(q2), "is for 'one', but the wizard asks 'two'", class = "lmmlab_prompt_mismatch")
  expect_error(lmm_prompt_script(list(one = "maybe"))(q1), class = "lmmlab_prompt_invalid")
  expect_s3_class(lmm_prompt_script(list(one = lmm_back()))(q1), "lmm_nav")
  expect_error(lmm_prompt_script(list(TRUE)), class = "lmmlab_bad_arg")
  expect_s3_class(lmm_prompt_script(list()), "lmm_prompt")
})

test_that("preset prompt answers by id and falls back to defaults", {
  q1 <- Qc("one", "t", "confirm", default = TRUE); q2 <- Qc("two", "t", "text")
  p <- lmm_prompt_preset(list(one = FALSE))
  expect_false(p(q1)); expect_error(p(q2), class = "lmmlab_prompt_missing")
  expect_true(lmm_prompt_preset(list())(q1)); expect_error(lmm_prompt_preset(list(), defaults = FALSE)(q1), class = "lmmlab_prompt_missing")
  expect_error(lmm_prompt_preset(list(one = "x"))(q1), class = "lmmlab_prompt_invalid")
  expect_error(lmm_prompt_preset(list(one = lmm_back()))(q1), "cannot navigate", class = "lmmlab_prompt_invalid")
  expect_true(lmm_prompt_preset(list(one = lmm_default()))(q1))
  # answer order does not matter: ids do
  expect_equal(lmm_prompt_preset(list(two = "b", one = TRUE))(q2), "b")
})

test_that("console prompt parses numbers, names, defaults, navigation and re-asks invalid input", {
  feed <- function(lines) { i <- 0L; function(p) { i <<- i + 1L; if (i > length(lines)) stop("reader exhausted"); lines[i] } }
  ask <- function(q, lines) { w <- character(); r <- lmm_prompt_console(reader = feed(lines), writer = function(x) w <<- c(w, x))(q); list(value = r, out = w) }
  qc <- Qc("c", "Pick one", "choice", c("", "a", "b", "c"), c("(none)", "A", "B", "C"), default = "b")
  expect_equal(ask(qc, "3")$value, "b" |> (\(x) "b")()); expect_equal(ask(qc, "4")$value, "c"); expect_equal(ask(qc, "1")$value, "")
  expect_equal(ask(qc, "")$value, "b"); expect_equal(ask(qc, "C")$value, "c"); expect_equal(ask(qc, "-")$value, "")
  r <- ask(qc, c("9", "zzz", "2")); expect_equal(r$value, "a"); expect_equal(sum(grepl("not accepted", r$out)), 2L)
  expect_true(any(grepl("<- default", ask(qc, "")$out)))
  expect_s3_class(ask(qc, "b")$value, "lmm_nav"); expect_equal(ask(qc, "back")$value$nav, "back"); expect_equal(ask(qc, "q")$value$nav, "quit")
  expect_equal(ask(Qc("c", "t", "choice", c("a"), back = FALSE), c("b", "a"))$value, "a")                  # 'b' is not navigation when back is off
  qm <- Qc("m", "Pick", "multi", c("x", "y", "z"), default = "y")
  expect_equal(ask(qm, "1, 3")$value, c("x", "z")); expect_equal(ask(qm, "x z")$value, c("x", "z")); expect_equal(ask(qm, "all")$value, c("x", "y", "z"))
  expect_equal(ask(qm, "none")$value, character()); expect_equal(ask(qm, "")$value, "y"); expect_equal(ask(qm, c("7", "2"))$value, "y")
  qy <- Qc("y", "Ok?", "confirm", default = TRUE)
  expect_true(ask(qy, "Y")$value); expect_false(ask(qy, "no")$value); expect_true(ask(qy, "")$value); expect_equal(ask(qy, c("maybe", "n"))$value, FALSE)
  qn <- Qc("n", "How many", "number", default = 200, min = 1)
  expect_equal(ask(qn, "12")$value, 12); expect_equal(ask(qn, c("abc", "0", "5"))$value, 5); expect_equal(ask(qn, "")$value, 200)
  qt <- Qc("t", "Name", "text", required = FALSE, default = "d")
  expect_equal(ask(qt, "hello there")$value, "hello there"); expect_equal(ask(qt, "")$value, "d"); expect_equal(ask(qt, "-")$value, "")
  expect_equal(ask(Qc("t", "Name", "text"), c("", "z"))$value, "z")                                          # required text without default is asked again
  expect_error(lmm_prompt_console()(qy), class = "lmmlab_not_interactive")
  # the hint names the default: the value, or the label of an empty value, or "empty" for text
  expect_true(any(grepl("Enter = b;", ask(qc, "")$out, fixed = TRUE)))
  qa <- Qc("c", "t", "choice", c("", "x"), c("automatic choice", "X"), default = "")
  expect_true(any(grepl("Enter = automatic choice;", ask(qa, "")$out, fixed = TRUE)))
  expect_true(any(grepl("Enter = empty;", ask(Qc("t", "t", "text", required = FALSE, default = ""), "")$out, fixed = TRUE)))
  expect_true(any(grepl("Enter = yes; y/n;", ask(qy, "")$out, fixed = TRUE)))
})

test_that("session actions: order, no-op repeat, invalidation, journal", {
  s <- lmm_session(fev, name = "fev")
  expect_s3_class(s, "lmm_session"); expect_equal(nrow(lmm_session_journal(s)), 1L); expect_equal(s$data_hash, lmm_data(fev)$hash)
  expect_error(lmm_session_do(s, "model", family = "gaussian"), class = "lmmlab_session_order")
  expect_error(lmm_session_do(s, "nonsense"), class = "lmmlab_bad_arg")
  s <- lmm_session_do(s, "roles", response = "FEV1", subject = "USUBJID", time_cat = "AVISIT", group = "ARMCD", baseline = "FEV1_BL")
  s <- lmm_session_do(s, "model", family = "gaussian")
  s <- lmm_session_do(s, "structures", space = "marginal", resid = c("UN", "CS"))
  s <- quiet(lmm_session_do(s, "plan")); s <- quiet(lmm_session_do(s, "fit")); s <- quiet(lmm_session_do(s, "compare", criterion = "BIC"))
  expect_equal(lmm_session_journal(s)$action, c("data", "roles", "model", "structures", "plan", "fit", "compare"))
  expect_true(all(c("set", "cmp", "plan", "cands") %in% names(s$state)))
  # the same arguments again: the very same session, nothing recomputed
  expect_identical(lmm_session_do(s, "structures", space = "marginal", resid = c("UN", "CS")), s)
  expect_identical(lmm_session_do(s, "roles", response = "FEV1", subject = "USUBJID", time_cat = "AVISIT", group = "ARMCD", baseline = "FEV1_BL"), s)
  # empty and NULL arguments do not count
  expect_identical(lmm_session_do(s, "plan", engines = NULL), s)
  # different arguments: this entry is replaced and everything after it is discarded
  s2 <- lmm_session_do(s, "structures", space = "marginal", resid = c("UN", "CS", "AR1"))
  expect_equal(lmm_session_journal(s2)$action, c("data", "roles", "model", "structures"))
  expect_false(any(c("plan", "set", "cmp") %in% names(s2$state))); expect_equal(nrow(s2$state$cands$table), 3L)
  expect_error(lmm_session_do(s2, "fit"), class = "lmmlab_session_order")
  s3 <- lmm_session_do(s, "roles", response = "FEV1", subject = "USUBJID", time_cat = "AVISIT")      # a new role set drops the model too
  expect_equal(lmm_session_journal(s3)$action, c("data", "roles")); expect_false("spec" %in% names(s3$state))
  # the original session is untouched (immutable)
  expect_equal(nrow(lmm_session_journal(s)), 7L); expect_true("cmp" %in% names(s$state))
  expect_output(print(s), "lmm_session> fev .* 7 journal entries")
  expect_error(lmm_session_do(s, "model", family = "poisson"), class = "lmmlab_bad_spec")                # API errors pass through unchanged
  expect_error(lmm_session("x"), class = "lmmlab_bad_data")
})

test_that("a scripted wizard run equals the direct API run, with back-navigation", {
  out <- tempfile("wiz"); on.exit(unlink(out, recursive = TRUE), add = TRUE)
  rest <- c(blk$plan, blk$fit, blk$compare, blk$select, blk$diagnose,
            list(export.dir = out, export.what = c("script", "session", "tables", "plots")))
  # going back from the 2nd question of the structures step returns to the model step; the model is answered again
  ans <- c(blk$data, blk$roles, blk$model, blk$structures[1], list(structures.restrict = lmm_back()), blk$model, blk$structures, rest)
  s <- run_wizard(ans)
  # journal: one effective entry per step
  expect_equal(lmm_session_journal(s)$action, c("data", "roles", "model", "structures", "plan", "fit", "compare", "select", "diagnose", "plots", "export"))
  navs <- Filter(function(e) !is.null(e$nav), s$events)
  expect_length(navs, 1L); expect_equal(navs[[1L]]$id, "structures.restrict"); expect_equal(navs[[1L]]$nav, "back"); expect_equal(navs[[1L]]$step, "structures")
  expect_equal(length(s$events), length(ans))                                                          # every answer is in the event log, in order
  expect_equal(vapply(s$events, function(e) e$id, ""), names(ans))
  # equals the scripting API
  st <- lmm_roles(fev, response = "FEV1", subject = "USUBJID", time_cat = "AVISIT", group = "ARMCD", baseline = "FEV1_BL")
  cands <- quiet(lmm_candidates(st, family = "gaussian", space = "marginal", resid = c("UN", "CS", "AR1")))
  cmp <- quiet(lmm_compare(quiet(lmm_fit_all(lmm_plan(cands), st)), criterion = "BIC"))
  expect_equal(s$state$cmp$table, cmp$table); expect_equal(s$state$cmp$table$BIC, c(3492.773, 3565.018, 3568.467), tolerance = 1e-6)
  expect_equal(s$state$sel$selection$chosen, "j001"); expect_equal(s$state$diag_group, "g1")
  expect_equal(s$state$plots, c("resid_fitted", "qq"))
  # files
  expect_setequal(s$state$exported, c("analysis.R", "session.rds", "plots/qq.png", "plots/resid_fitted.png", "tables/candidates.csv", "tables/comparison.csv",
                                      "tables/diagnosis-variance-components.csv", "tables/fit-table.csv", "tables/selection.csv"))
  for (f in s$state$exported) expect_gt(file.size(file.path(out, f)), 100)
  tc <- utils::read.csv(file.path(out, "tables/comparison.csv")); expect_equal(tc$BIC, cmp$table$BIC, tolerance = 1e-6); expect_equal(tc$job, cmp$table$job)
  expect_gt(png::readPNG(file.path(out, "plots/qq.png")) |> dim() |> prod(), 1e5)
  # the script reproduces the analysis in a clean environment
  env <- new.env(); env$data <- fev
  eval_script(file.path(out, "analysis.R"), env)
  expect_identical(env$cmp$table, s$state$cmp$table); expect_identical(env$dg$residuals, s$state$diag$residuals)
  sc <- readLines(file.path(out, "analysis.R"))
  expect_true(any(grepl("^lmm_diagnose|^dg <- lmm_diagnose", sc))); expect_true(any(grepl("^# +formula = FEV1 ~ ARMCD \\* AVISIT \\+ FEV1_BL \\+ us\\(AVISIT \\| USUBJID\\)", sc)))
  expect_false(any(grepl("^# #", sc)))                                                                  # no doubled comment marks
  expect_true(any(grepl(paste0("hash ", substr(s$data_hash, 1L, 8L)), sc[1])))
  expect_false(any(grepl(", \\)", sc)))                                                                   # no empty call arguments
  # the saved session replays to the same result
  s_back <- lmm_session_load(file.path(out, "session.rds"), data = fev)
  expect_identical(s_back$state$cmp$table, s$state$cmp$table); expect_equal(length(s_back$events), length(s$events))
})

test_that("save, load and replay", {
  s <- quiet(lmm_session_replay(run_wizard(c(upto("compare"), blk$select, blk$diagnose, list(export.dir = tempfile(), export.what = "script")))$journal, fev))
  f <- tempfile(fileext = ".rds"); on.exit(unlink(f), add = TRUE)
  expect_identical(lmm_session_save(s, f), f)
  obj <- readRDS(f); expect_equal(obj$schema, "lmmlab_session_1"); expect_null(obj$data)
  expect_false(any(vapply(obj, function(x) inherits(x, "lmm_fit_set"), NA)))                               # no fitted models in the file
  expect_lt(file.size(f), 20000)
  l <- quiet(lmm_session_load(f, data = fev))
  expect_identical(l$state$cmp$table, s$state$cmp$table); expect_equal(lmm_session_journal(l), lmm_session_journal(s))
  expect_identical(lmm_session_script(l), lmm_session_script(s))
  # data are required unless stored; a different data set is refused
  expect_error(lmm_session_load(f), "holds no data", class = "lmmlab_bad_session")
  other <- fev; other$FEV1[1] <- other$FEV1[1] + 1
  expect_error(lmm_session_load(f, data = other), "hash", class = "lmmlab_hash_mismatch")
  f2 <- tempfile(fileext = ".rds"); on.exit(unlink(f2), add = TRUE); lmm_session_save(s, f2, include_data = TRUE)
  expect_equal(quiet(lmm_session_load(f2))$state$cmp$table, s$state$cmp$table)
  # partial replay
  p <- lmm_session_load(f, data = fev, upto = "structures"); expect_equal(tail(lmm_session_journal(p)$action, 1L), "structures"); expect_false("set" %in% names(p$state))
  expect_error(lmm_session_replay(list(list(action = "roles", args = list())), fev), class = "lmmlab_bad_arg")
  expect_error(lmm_session_replay(s, fev, upto = "zzz"), class = "lmmlab_bad_arg")
  # version drift is reported, not fatal; a foreign file is refused
  obj$versions[["nlme"]] <- "0.0.1"; f3 <- tempfile(fileext = ".rds"); on.exit(unlink(f3), add = TRUE); saveRDS(obj, f3)
  expect_warning(lmm_session_load(f3, data = fev, upto = "roles"), "nlme 0.0.1 ->", class = "lmmlab_version_drift")
  saveRDS(list(a = 1), f3); expect_error(lmm_session_load(f3, data = fev), class = "lmmlab_bad_session")
  # export entries replay only on request
  d <- tempfile(); on.exit(unlink(d, recursive = TRUE), add = TRUE)
  se <- lmm_session_do(s, "export", dir = d, what = "script"); expect_true(file.exists(file.path(d, "analysis.R")))
  unlink(d, recursive = TRUE); fe <- tempfile(fileext = ".rds"); on.exit(unlink(fe), add = TRUE); lmm_session_save(se, fe)
  quiet(lmm_session_load(fe, data = fev)); expect_false(dir.exists(d))
  quiet(lmm_session_load(fe, data = fev, export = TRUE)); expect_true(file.exists(file.path(d, "analysis.R")))
})

test_that("resume, stop_after and quit", {
  s1 <- run_wizard(upto("structures"), stop_after = "structures")           # stops after the structures step
  expect_equal(tail(lmm_session_journal(s1)$action, 1L), "structures")
  f <- tempfile(fileext = ".rds"); on.exit(unlink(f), add = TRUE); lmm_session_save(s1, f)
  l <- quiet(lmm_session_load(f, data = fev))
  # the resumed wizard asks the plan step first
  s2 <- quiet(lmm_wizard(session = l, prompt = lmm_prompt_script(c(blk$plan, blk$fit, blk$compare, blk$select, blk$diagnose, list(export.dir = tempfile(), export.what = "script"))), show_plots = FALSE, out = nowhere))
  expect_equal(tail(lmm_session_journal(s2)$action, 1L), "export"); expect_equal(s2$state$sel$selection$chosen, "j001")
  expect_error(quiet(lmm_wizard(session = l, prompt = lmm_prompt_script(list(roles.response = "FEV1")), show_plots = FALSE, out = nowhere)), class = "lmmlab_prompt_mismatch")
  # quitting returns the session as it is
  q <- run_wizard(list(data.continue = lmm_quit())); expect_equal(nrow(lmm_session_journal(q)), 1L); expect_equal(q$events[[1L]]$nav, "quit")
  q2 <- run_wizard(c(blk$data, blk$roles, list(model.family = lmm_quit()))); expect_equal(tail(lmm_session_journal(q2)$action, 1L), "roles")
  # lmm_default() takes the default of the question; without a default it is refused
  d1 <- run_wizard(list(data.continue = lmm_default(), roles.response = lmm_quit()))
  expect_identical(d1$events[[1L]]$value, TRUE)
  expect_error(run_wizard(list(data.continue = lmm_default(), roles.response = lmm_default())), class = "lmmlab_prompt_missing")
  # back at the first step stays there
  q3 <- run_wizard(c(list(data.continue = lmm_back()), list(data.continue = lmm_quit())))
  expect_equal(vapply(q3$events, function(e) lmmlab:::.dflt(.subset2(e, "nav"), ""), ""), c("back", "quit"))
  expect_error(lmm_wizard(), class = "lmmlab_bad_arg"); expect_error(lmm_wizard(fev, prompt = 1), class = "lmmlab_bad_arg")
  expect_error(lmm_wizard(fev, start = "nowhere", prompt = lmm_prompt_preset()), class = "lmmlab_bad_arg")
})

test_that("a step that cannot proceed asks again; a stuck run stops; prompt faults are not retried", {
  # structures: exclude the only structure -> no candidate is left -> the step is asked again
  bad <- list(structures.space = "marginal", structures.restrict = TRUE, structures.resid = "UN", structures.exclude = "UN", structures.reason.UN = "test")
  say <- character()
  s <- quiet(lmm_wizard(fev, prompt = lmm_prompt_script(c(blk$data, blk$roles, blk$model, bad, blk$structures, blk$plan, blk$fit)),
                        show_plots = FALSE, stop_after = "fit", out = function(x) say <<- c(say, x)))
  expect_true(any(grepl("No candidate is left", say))); expect_equal(s$state$cands$table$status, c("kept", "kept", "kept")); expect_equal(s$state$set$fits |> length(), 3L)
  # model: a family that does not fit the response -> message, ask again
  say <- character()
  s <- quiet(lmm_wizard(fev, prompt = lmm_prompt_script(c(blk$data, blk$roles, list(model.family = "poisson", model.interaction = TRUE, model.baseline_by_time = FALSE, model.fixed = ""), blk$model)),
                        show_plots = FALSE, stop_after = "model", out = function(x) say <<- c(say, x)))
  expect_true(any(grepl("Not possible: .*poisson", say)))
  expect_equal(s$state$spec$family, "gaussian")
  # a preset that always fails to move on stops instead of looping
  endless <- lmm_prompt_preset(c(blk$data, blk$roles, blk$model, bad))
  expect_error(quiet(lmm_wizard(fev, prompt = endless, show_plots = FALSE, out = nowhere)), "repeated more than 5 times", class = "lmmlab_wizard_stuck")
  # a mismatch or invalid scripted answer is the caller's fault: it surfaces, it is not 'retried'
  expect_error(quiet(lmm_wizard(fev, prompt = lmm_prompt_script(c(blk$data, list(roles.subject = "x"))), show_plots = FALSE, out = nowhere)), class = "lmmlab_prompt_mismatch")
  expect_error(quiet(lmm_wizard(fev, prompt = lmm_prompt_script(c(blk$data, list(roles.response = "nope"))), show_plots = FALSE, out = nowhere)), class = "lmmlab_prompt_invalid")
})

test_that("the console drives the same wizard", {
  w <- character(); i <- 0L
  lines <- c("", "FEV1", rep("", 9L))                      # data.continue; response; defaults of the 9 remaining role questions
  rd <- function(p) { i <<- i + 1L; lines[i] }
  s <- quiet(lmm_wizard(fev, name = "fev", prompt = lmm_prompt_console(reader = rd, writer = function(x) w <<- c(w, x)), show_plots = FALSE, stop_after = "roles", out = nowhere))
  r <- s$state$study$roles
  expect_equal(c(r$response, r$subject, r$time_cat, r$time_cont, r$group, r$baseline), c("FEV1", "USUBJID", "AVISIT", "VISITN", "ARMCD", "FEV1_BL"))
  expect_true(any(grepl("Which variable is the response", w))); expect_true(any(grepl("<- default", w)))
  expect_equal(i, length(lines))
})

test_that("a GLMM runs through the preset (non-interactive) mode with defaults", {
  d <- lme4::sleepstudy; d$slow <- as.integer(d$Reaction > 290)
  out <- tempfile("glmm"); on.exit(unlink(out, recursive = TRUE), add = TRUE)
  preset <- lmm_prompt_preset(list(roles.response = "slow", roles.subject = "Subject", roles.time_kind = "continuous", roles.time_cont = "Days",
                                   plan.engines = "choose", plan.engine_list = "lme4", diagnose.influence = "no", diagnose.nsim = 60,
                                   export.dir = out, export.what = c("script", "tables")))
  s <- quiet(lmm_wizard(d, name = "sleep", prompt = preset, show_plots = FALSE, out = nowhere))
  expect_equal(s$state$spec$family, "binomial"); expect_equal(s$state$cands$table$ranef, c("RI", "RI_SLOPE_DIAG", "RI_SLOPE_UN"))
  expect_true(all(lmm_fit_table(s$state$set)$engine == "lme4")); expect_equal(s$state$diag$kind, "glmm"); expect_equal(s$state$diag$sim$nsim, 60)
  expect_true("diagnosis-tests.csv" %in% basename(s$state$exported))
  # same analysis written as code
  env <- new.env(); env$data <- d
  eval_script(file.path(out, "analysis.R"), env)
  expect_identical(env$cmp$table, s$state$cmp$table); expect_identical(env$dg$tests, s$state$diag$tests)
  # a rerun from the same answers is the same session (deterministic)
  out2 <- tempfile("glmm2"); on.exit(unlink(out2, recursive = TRUE), add = TRUE)
  preset2 <- lmm_prompt_preset(list(roles.response = "slow", roles.subject = "Subject", roles.time_kind = "continuous", roles.time_cont = "Days",
                                    plan.engines = "choose", plan.engine_list = "lme4", diagnose.influence = "no", diagnose.nsim = 60,
                                    export.dir = out2, export.what = c("script", "tables")))
  s2 <- quiet(lmm_wizard(d, name = "sleep", prompt = preset2, show_plots = FALSE, out = nowhere))
  expect_identical(s2$state$cmp$table, s$state$cmp$table); expect_identical(s2$state$diag$tests, s$state$diag$tests)
  expect_identical(s2$journal[-length(s2$journal)], s$journal[-length(s$journal)])
  # writing into a directory that is not empty needs confirmation; a preset that does not give it stops
  expect_error(quiet(lmm_wizard(d, name = "sleep", prompt = preset2, show_plots = FALSE, out = nowhere)), class = "lmmlab_wizard_stuck")
  ok <- lmm_prompt_preset(list(roles.response = "slow", roles.subject = "Subject", roles.time_kind = "continuous", roles.time_cont = "Days",
                               plan.engines = "choose", plan.engine_list = "lme4", diagnose.influence = "no", diagnose.nsim = 60,
                               export.dir = out2, export.what = "script", export.overwrite = TRUE))
  expect_s3_class(quiet(lmm_wizard(d, name = "sleep", prompt = ok, show_plots = FALSE, out = nowhere)), "lmm_session")
})

test_that("an empty plot selection gives no plots and a valid script", {
  s <- run_wizard(c(upto("select"), list(diagnose.influence = "no", diagnose.plots = character()), list(export.dir = tempfile(), export.what = c("script", "plots"))))
  expect_identical(s$state$plots, character()); expect_false(any(grepl("lmm_plot", lmm_session_script(s))))
  expect_false(any(grepl("^plots/", s$state$exported)))
  expect_no_error(parse(text = unclass(lmm_session_script(s))))
})

test_that("the transition table is data and consistent", {
  t <- lmmlab:::.wizard_steps
  expect_equal(t$step, c("data", "roles", "model", "structures", "plan", "fit", "compare", "select", "diagnose", "export"))
  expect_true(all(t$on_ok[!is.na(t$on_ok)] %in% t$step)); expect_true(all(t$on_back %in% t$step))
  expect_equal(sum(is.na(t$on_ok)), 1L); expect_true(is.na(t$on_ok[t$step == "export"]))
  # following on_ok from the first step visits every step once
  p <- "data"; seen <- p; while (!is.na(nx <- t$on_ok[t$step == p])) { p <- nx; seen <- c(seen, p) }
  expect_equal(seen, t$step)
  expect_true(all(t$action %in% lmmlab:::.action_order)); expect_true(all(vapply(t$step, function(s) is.function(get(paste0(".step_", s), envir = asNamespace("lmmlab"))), NA)))
  # every journal action has a definition with a script generator
  expect_setequal(names(lmmlab:::.actions), lmmlab:::.action_order)
  expect_true(all(vapply(lmmlab:::.actions, function(a) is.function(a$run) && is.function(a$script), NA)))
})

options(old_opts)

test_that("fit progress is transient session state", {
  s <- lmm_session(fev, "fev_data")
  s <- lmm_session_do(s, "roles", response = "FEV1", subject = "USUBJID", time_cat = "AVISIT")
  s <- lmm_session_do(s, "model", family = "gaussian")
  s <- lmm_session_do(s, "structures", space = "marginal", resid = "VC")
  s <- lmm_session_do(s, "plan", engines = "nlme")
  observed <- list()
  s <- quiet(lmm_session_do(s, "fit", .progress = function(job, fit, completed, total) {
    observed[[completed]] <<- c(job = job$job, status = fit$status, completed = completed, total = total)
  }))
  expect_length(observed, 1L)
  expect_equal(observed[[1L]][["job"]], s$state$set$table$job[[1L]])
  expect_equal(s$journal[[length(s$journal)]]$args, list())
  expect_false(grepl("progress", paste(lmm_session_script(s), collapse = "\n"), fixed = TRUE))
  expect_error(lmm_session_do(s, "compare", .progress = identity), class = "lmmlab_bad_arg")
})
