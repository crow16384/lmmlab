# L9 interface: the console wizard ---------------------------------------------------------------
#
# A thin layer over the session actions: the transition table below is data, every step asks its
# questions through ctx$prompt and applies one or two actions of lmm_session_do(); nothing here
# fits, compares or diagnoses by itself.

.wizard_steps <- data.frame(
  step = c("data", "roles", "model", "structures", "plan", "fit", "compare", "select", "diagnose", "export"),
  label = c("Data", "Variable roles", "Family and mean model", "Covariance structures", "Engines and plan",
            "Fit all candidates", "Compare candidates", "Select a model", "Diagnostics", "Export"),
  on_ok = c("roles", "model", "structures", "plan", "fit", "compare", "select", "diagnose", "export", NA),
  on_back = c("data", "data", "roles", "model", "structures", "plan", "fit", "compare", "select", "diagnose"),
  action = c("data", "roles", "model", "structures", "plan", "fit", "compare", "select", "diagnose", "export"),
  stringsAsFactors = FALSE)

.nav_condition <- function(nav) structure(class = c("lmmlab_nav", "condition"), list(message = nav, call = NULL, nav = nav))

# One question through the prompt; records the answer; navigation leaves the step by a condition.
.ask <- function(ctx, q) {
  a <- ctx$prompt(q)
  if (.is_nav(a)) {
    if (identical(a$nav, "default")) {
      if (is.null(q$default)) .abort(paste0("'", q$id, "' has no default."), "lmmlab_prompt_missing")
      a <- q$default
    } else {
      ctx$log[[length(ctx$log) + 1L]] <- list(step = ctx$step, id = q$id, nav = a$nav)
      stop(.nav_condition(a$nav))
    }
  }
  r <- .check_answer(q, a)
  if (!r$ok) .abort(paste0("Answer to '", q$id, "' rejected: ", r$msg, "."), "lmmlab_prompt_invalid")
  ctx$log[[length(ctx$log) + 1L]] <- list(step = ctx$step, id = q$id, value = r$value)
  r$value
}

.say <- function(ctx, ...) { ctx$out(c(...)); invisible() }
.apply <- function(ctx, action, ...) {
  ctx$s$events <- c(ctx$events0, ctx$log)               # the audit trail up to this action goes into any saved session
  ctx$s <- lmm_session_do(ctx$s, action, ...)
  invisible(ctx$s)
}
.sub <- function(x, y) as.character(intersect(x, y))
.prev <- function(ctx, action) {
  at <- vapply(ctx$s$journal, function(e) e$action, "")
  if (action %in% at) ctx$s$journal[[match(action, at)]]$args else list()
}
.st <- function(ctx) ctx$s$state
.print_lines <- function(ctx, x) ctx$out(utils::capture.output(print(x)))

.col_q <- function(d, none = FALSE) {
  cols <- names(d)
  lab <- paste0(cols, " [", vapply(d, function(v) class(v)[1L], ""), "]")
  list(choices = c(if (none) "", cols), labels = c(if (none) "(none)", lab))
}

# --- steps -------------------------------------------------------------------------------------------

.step_data <- function(ctx) {
  d <- .st(ctx)$study0
  .print_lines(ctx, d)
  if (!.ask(ctx, .Q("data.continue", "Continue with these data?", "confirm", default = TRUE, back = FALSE))) stop(.nav_condition("quit"))
  "ok"
}

.step_roles <- function(ctx) {
  d <- .st(ctx)$study0$data
  prev <- .prev(ctx, "roles"); prop <- lmm_propose_roles(d)$roles
  cq <- .col_q(d); cn <- .col_q(d, none = TRUE)
  pick <- function(slot) { v <- .dflt(prev[[slot]], prop[[slot]]); if (length(v) == 1L && !is.na(v)) v else NULL }
  one <- function(id, text, slot, none) {
    cc <- if (none) cn else cq
    def <- pick(slot); if (none && is.null(def)) def <- ""
    .ask(ctx, .Q(paste0("roles.", id), text, "choice", cc$choices, cc$labels, default = def))
  }
  a <- list()
  a$response <- one("response", "Which variable is the response?", "response", FALSE)
  a$subject <- one("subject", "Which variable identifies the subject?", "subject", FALSE)
  has <- c(cat = !is.null(pick("time_cat")), cont = !is.null(pick("time_cont")))
  kind0 <- if (all(has)) "both" else if (has[["cont"]]) "continuous" else if (has[["cat"]]) "visit" else NULL
  kind <- .ask(ctx, .Q("roles.time_kind", "How is time recorded?", "choice", c("visit", "continuous", "both"),
                       c("visit: a factor of scheduled visits", "continuous: a numeric time", "both: a visit factor and a numeric time"), default = kind0))
  if (kind %in% c("visit", "both")) a$time_cat <- one("time_cat", "Which variable is the visit factor?", "time_cat", FALSE)
  if (kind %in% c("continuous", "both")) a$time_cont <- one("time_cont", "Which variable is the numeric time?", "time_cont", FALSE)
  a$group <- one("group", "Which variable is the treatment / exposure group?", "group", TRUE)
  a$baseline <- one("baseline", "Which variable is the baseline value of the response?", "baseline", TRUE)
  used <- unlist(a[c("response", "subject", "time_cat", "time_cont", "group", "baseline")])
  rest <- setdiff(names(d), used)
  if (length(rest)) {
    lab <- .col_q(d[rest])
    a$covariates <- .ask(ctx, .Q("roles.covariates", "Which variables are covariates?", "multi", lab$choices, lab$labels,
                                 default = .sub(.dflt(prev$covariates, prop$covariates), rest)))
  }
  if (.ask(ctx, .Q("roles.advanced", "Assign the advanced roles (outer cluster, weights, ignored variables)?", "confirm", default = FALSE))) {
    a$cluster_outer <- one("cluster_outer", "Which variable is the outer cluster?", "cluster_outer", TRUE)
    a$weights <- one("weights", "Which variable holds observation weights?", "weights", TRUE)
    left <- setdiff(names(d), unlist(a)); lab <- .col_q(d[left])
    a$ignore <- .ask(ctx, .Q("roles.ignore", "Which variables are ignored?", "multi", lab$choices, lab$labels, default = .sub(prev$ignore, left)))
  }
  a <- lapply(a, function(v) if (length(v) == 1L && identical(v, "")) NULL else v)
  do.call(.apply, c(list(ctx, "roles"), a))
  .print_lines(ctx, .st(ctx)$study)
  if (lmm_has_errors(.st(ctx)$study$issues)) { .say(ctx, "The roles have blocking errors (above); assign them again."); return("retry") }
  if (!.ask(ctx, .Q("roles.accept", "Accept these roles?", "confirm", default = TRUE))) return("retry")
  "ok"
}

.step_model <- function(ctx) {
  study <- .st(ctx)$study; prev <- .prev(ctx, "model"); rt <- study$response_type; ft <- lmm_family_list()
  .say(ctx, paste0("Response type: ", rt$type, " - ", rt$detail))
  def_f <- .dflt(prev$family, if (length(rt$family_candidates)) rt$family_candidates[1L] else NULL)
  family <- .ask(ctx, .Q("model.family", "Which response family?", "choice", ft$family, paste0(ft$family, " - ", ft$note), default = def_f))
  fr <- ft[ft$family == family, ]; links <- strsplit(fr$links, ";", fixed = TRUE)[[1L]]
  a <- list(family = family)
  if (length(links) > 1L) {
    link <- .ask(ctx, .Q("model.link", "Which link function?", "choice", links, default = .dflt(prev$link, fr$default_link)))
    if (link != fr$default_link) a$link <- link
  }
  if (family == "gaussian") {
    est <- .ask(ctx, .Q("model.estimation", "Estimation method?", "choice", c("REML", "ML"),
                        c("REML (default; compare covariance structures)", "ML (needed to compare different fixed parts)"), default = .dflt(prev$estimation, "REML")))
    if (est != "REML") a$estimation <- est
  }
  r <- study$roles
  if (!is.na(r$time_cat) && !is.na(r$time_cont)) {
    tm <- .ask(ctx, .Q("model.time", "How does time enter the mean model?", "choice", c("", "cat", "cont"),
                       c("automatic (visit factor for marginal models, numeric time otherwise)", "visit factor", "numeric time"), default = .dflt(prev$time, "")))
    if (nzchar(tm)) a$time <- tm
  }
  if (!is.na(r$group)) {
    if (!.ask(ctx, .Q("model.interaction", "Include the group-by-time interaction?", "confirm", default = .dflt(prev$interaction, TRUE)))) a$interaction <- FALSE
  }
  if (!is.na(r$baseline)) {
    if (.ask(ctx, .Q("model.baseline_by_time", "Include the baseline-by-time interaction?", "confirm", default = .dflt(prev$baseline_by_time, FALSE)))) a$baseline_by_time <- TRUE
  }
  fx <- .ask(ctx, .Q("model.fixed", "Fixed-effects formula (empty = built from the roles)?", "text", default = .dflt(prev$fixed, ""), required = FALSE,
                     help = "e.g. FEV1 ~ ARMCD * AVISIT + FEV1_BL; no random-effect terms"))
  if (nzchar(fx)) a$fixed <- fx
  do.call(.apply, c(list(ctx, "model"), a))
  .print_lines(ctx, .st(ctx)$spec)
  if (!.ask(ctx, .Q("model.accept", "Accept this model?", "confirm", default = TRUE))) return("retry")
  "ok"
}

.step_structures <- function(ctx) {
  prev <- .prev(ctx, "structures"); fam <- .st(ctx)$spec$family; gauss <- fam == "gaussian"
  spaces <- if (gauss) c("marginal", "ranef", "mixed") else "ranef"
  lab <- c(marginal = "marginal: residual (R-side) structures for the visits", ranef = "ranef: random-effects (G-side) structures",
           mixed = "mixed: random effects together with a residual structure")[spaces]
  space <- if (gauss) .ask(ctx, .Q("structures.space", "Which model spaces to search?", "multi", spaces, lab,
                                   default = .dflt(prev$space, c("marginal", "ranef")), min = 1L)) else "ranef"
  a <- list(space = space)
  rid <- lmm_cov_list()$id; gid <- lmm_ranef_list()$id
  if (.ask(ctx, .Q("structures.restrict", "Restrict the list of structures?", "confirm", default = !is.null(prev$resid) || !is.null(prev$ranef)))) {
    if (any(space %in% c("marginal", "mixed"))) a$resid <- .ask(ctx, .Q("structures.resid", "Residual structures to try?", "multi", rid, default = .dflt(prev$resid, rid), min = 1L))
    if (any(space %in% c("ranef", "mixed"))) a$ranef <- .ask(ctx, .Q("structures.ranef", "Random-effects structures to try?", "multi", gid, default = .dflt(prev$ranef, gid), min = 1L))
  }
  cand_ids <- unique(c(.dflt(a$resid, if (any(space %in% c("marginal", "mixed"))) rid), .dflt(a$ranef, if (any(space %in% c("ranef", "mixed"))) gid)))
  ex <- .ask(ctx, .Q("structures.exclude", "Exclude any structure (a reason is required for each)?", "multi", cand_ids, default = .sub(names(prev$exclude), cand_ids)))
  if (length(ex)) {
    why <- vapply(ex, function(id) .ask(ctx, .Q(paste0("structures.reason.", id), paste0("Why is ", id, " excluded?"), "text", default = .dflt(prev$exclude[id], NULL))), "")
    a$exclude <- stats::setNames(unname(why), ex)
  }
  overrides <- c("random_time", "correlation_time", "variance_by")
  if (ctx$advanced_times) {
    cols <- .time_component_columns(.st(ctx)$study$data_obj$data)
    prompts <- c(random_time = "Column for the random slope time?",
                 correlation_time = "Column for spatial correlation time?",
                 variance_by = "Group residual variances by which column? (nlme or glmmTMB with VC)")
    for (arg in if (gauss) overrides else "random_time") {
      choices <- c("", cols[[arg]])
      value <- .ask(ctx, .Q(paste0("structures.", arg), prompts[[arg]], "choice", choices,
                            c("(use default)", cols[[arg]]),
                            default = if (isTRUE(prev[[arg]] %in% choices)) prev[[arg]] else ""))
      if (nzchar(value)) a[[arg]] <- value
    }
  } else {
    a <- c(a, Filter(Negate(is.null), prev[overrides]))
  }
  if (!is.null(prev$include)) a$include <- prev$include
  do.call(.apply, c(list(ctx, "structures"), a))
  tb <- .st(ctx)$cands$table
  sp <- tb$resid[grepl("equally spaced", .dflt(tb$reason, ""), fixed = TRUE)]
  sp <- unique(c(sp, tb$ranef[grepl("equally spaced", .dflt(tb$reason, ""), fixed = TRUE)])); sp <- sp[!is.na(sp)]
  if (length(sp)) {
    inc <- .ask(ctx, .Q("structures.include", "These structures assume equally spaced visits but the times are unequally spaced. Keep any of them?", "multi", sp, default = character()))
    if (length(inc)) { a$include <- inc; do.call(.apply, c(list(ctx, "structures"), a)) }
  }
  .print_lines(ctx, .st(ctx)$cands)
  if (!any(.st(ctx)$cands$table$status == "kept")) { .say(ctx, "No candidate is left; change the model or the structures."); return("retry") }
  if (!.ask(ctx, .Q("structures.accept", "Accept this list of candidates?", "confirm", default = TRUE))) return("retry")
  "ok"
}

.step_plan <- function(ctx) {
  prev <- .prev(ctx, "plan"); tb <- .st(ctx)$cands$table
  avail <- intersect(.implemented_engines, unlist(strsplit(tb$engines[tb$status == "kept"], ",", fixed = TRUE)))
  mode0 <- if (is.null(prev$engines)) "first" else if (setequal(prev$engines, avail)) "all" else "choose"
  mode <- .ask(ctx, .Q("plan.engines", "Which engines fit each candidate?", "choice", c("first", "all", "choose"),
                       c("first: the first engine that supports the candidate (fewest fits)", paste0("all: every supporting engine (", paste(avail, collapse = ", "), ")"), "choose engines"),
                       default = mode0))
  a <- list()
  if (mode == "all") a$engines <- avail
  if (mode == "choose") a$engines <- .ask(ctx, .Q("plan.engine_list", "Engines to use?", "multi", avail, default = .sub(.dflt(prev$engines, avail), avail), min = 1L))
  mf <- .ask(ctx, .Q("plan.max_fits", "Largest number of fits allowed?", "number", default = .dflt(prev$max_fits, 200), min = 1))
  if (mf != 200) a$max_fits <- mf
  do.call(.apply, c(list(ctx, "plan"), a))
  .print_lines(ctx, .st(ctx)$plan)
  if (!.ask(ctx, .Q("plan.accept", "Accept this plan?", "confirm", default = TRUE))) return("retry")
  "ok"
}

.step_fit <- function(ctx) {
  pl <- .st(ctx)$plan
  if (!.ask(ctx, .Q("fit.confirm", sprintf("Run %d fits (up to %d optimizer attempts)?", pl$n_fits, pl$n_attempts_max), "confirm", default = TRUE))) stop(.nav_condition("back"))
  .apply(ctx, "fit")
  .print_lines(ctx, .st(ctx)$set)
  "ok"
}

.step_compare <- function(ctx) {
  prev <- .prev(ctx, "compare"); set <- .st(ctx)$set
  crit <- .ask(ctx, .Q("compare.criterion", "Information criterion?", "choice", c("BIC", "AICc", "AIC"),
                       c("BIC (default; favours parsimony)", "AICc", "AIC"), default = .dflt(prev$criterion, "BIC")))
  cor <- .ask(ctx, .Q("compare.corridor", "Corridor: models within this many criterion units of the best are called comparable", "number",
                      default = .dflt(prev$corridor, 2), min = 0))
  a <- list(criterion = crit)
  if (cor != 2) a$corridor <- cor
  tab <- lmm_fit_table(set)
  if (length(unique(tab$engine[tab$family == "gaussian"])) > 1L) {
    if (.ask(ctx, .Q("compare.pool", "Pool engines for Gaussian models (the likelihood of identical models agrees across engines)?", "confirm", default = isTRUE(prev$pool_engines)))) a$pool_engines <- TRUE
  }
  do.call(.apply, c(list(ctx, "compare"), a))
  .print_lines(ctx, .st(ctx)$cmp)
  "ok"
}

.step_select <- function(ctx) {
  cmp <- .st(ctx)$cmp; prev <- .prev(ctx, "select"); t <- cmp$table
  grp <- cmp$groups$group
  g <- if (length(grp) > 1L) .ask(ctx, .Q("select.group", "Select within which group of comparable models?", "choice", grp,
                                          paste0(grp, ": ", cmp$groups$mean_model, " [", cmp$groups$engine, "]"), default = grp[1L])) else grp[1L]
  tg <- t[t$group == g & t$eligible %in% TRUE, , drop = FALSE]
  tg <- tg[order(tg$rank), , drop = FALSE]
  best <- t$job[t$group == g & t$recommended %in% TRUE]
  if (!length(best)) { .say(ctx, "No model of this group can be recommended; see the comparison above."); return("retry") }
  def <- if (!is.null(prev$id) && prev$id %in% tg$job) prev$id else best
  lab <- sprintf("%s  %s %s  %s = %.2f%s", tg$job, tg$structure, paste0("[", tg$engine, "]"), cmp$criterion, tg[[cmp$criterion]], ifelse(tg$job == best, "  (recommended)", ""))
  job <- .ask(ctx, .Q("select.job", "Which model do you choose?", "choice", tg$job, lab, default = def))
  a <- if (identical(job, best)) list() else list(id = job)
  do.call(.apply, c(list(ctx, "select"), a))
  .print_lines(ctx, .st(ctx)$sel)
  f <- .st(ctx)$sel$fit[[g]]
  .say(ctx, "", "Standalone code of the chosen model:"); .say(ctx, f$code)
  "ok"
}

.step_diagnose <- function(ctx) {
  prev <- .prev(ctx, "diagnose"); sel <- .st(ctx)$sel; gr <- names(sel$fit)
  # same group labels as the selection step ("g1: mean [engine]")
  cg <- .st(ctx)$cmp$groups
  glab <- ifelse(gr %in% cg$group, paste0(gr, ": ", cg$mean_model[match(gr, cg$group)], " [", cg$engine[match(gr, cg$group)], "]"), gr)
  a <- list()
  g <- if (length(gr) > 1L) .ask(ctx, .Q("diagnose.group", "Diagnose the model of which group?", "choice", gr, glab, default = .dflt(prev$group, gr[1L]))) else gr[1L]
  if (length(gr) > 1L) a$group <- g
  f <- sel$fit[[g]]
  inf <- .ask(ctx, .Q("diagnose.influence", "Leave-one-subject-out influence analysis (refits the model once per subject)?", "choice", c("auto", "yes", "no"),
                      c("auto (run when the number of subjects is within the limit)", "yes", "no"), default = .dflt(prev$influence, "auto")))
  if (inf != "auto") a$influence <- inf
  if (f$family != "gaussian") {
    ns <- .ask(ctx, .Q("diagnose.nsim", "Number of simulated data sets for the residual checks?", "number", default = .dflt(prev$nsim, 250), min = 50))
    if (ns != 250) a$nsim <- ns
  }
  do.call(.apply, c(list(ctx, "diagnose"), a))
  .print_lines(ctx, .st(ctx)$diag)
  pl <- names(lmm_plots(.st(ctx)$diag))
  pprev <- .prev(ctx, "plots")$which
  which <- .ask(ctx, .Q("diagnose.plots", "Which plots to keep (shown when a graphics device is available, written by the export)?", "multi", pl,
                        default = .sub(pprev, pl)))
  .apply(ctx, "plots", which = which)
  if (isTRUE(ctx$show_plots)) for (n in which) print(lmm_plot(.st(ctx)$diag, n))
  "ok"
}

.step_export <- function(ctx) {
  prev <- .prev(ctx, "export"); st <- .st(ctx)
  def_dir <- .dflt(prev$dir, file.path(getwd(), paste0("lmmlab-", substr(.dflt(st$spec$hash, "analysis"), 1L, 8L))))
  dir <- .ask(ctx, .Q("export.dir", "Directory for the results?", "text", default = def_dir))
  what <- .ask(ctx, .Q("export.what", "What to write?", "multi", c("script", "session", "tables", "plots"),
                       c("script: analysis.R, the whole analysis as R code", "session: session.rds, the journal for replay", "tables: CSV tables", "plots: the plots chosen in the diagnostics"),
                       default = .dflt(prev$what, c("script", "session", "tables"))))
  if (dir.exists(dir) && length(list.files(dir))) {
    if (!.ask(ctx, .Q("export.overwrite", paste0("The directory '", dir, "' is not empty; write into it?"), "confirm", default = FALSE))) return("retry")
  }
  .apply(ctx, "export", dir = dir, what = what)
  .say(ctx, paste0("Written to ", dir, ":"), paste0("  ", .st(ctx)$exported))
  "ok"
}

#' Console wizard
#'
#' Guides through the analysis: data, roles, family and mean model, covariance structures, engines
#' and plan, fit, comparison, selection, diagnostics, export. Every step calls the same functions as
#' the scripting API (through `lmm_session_do()`), so the wizard adds questions and nothing else.
#' The transition table is data (back-navigation at every step); every question goes through the
#' function `prompt`, so the wizard can be driven by the console (`lmm_prompt_console()`), by a script
#' of answers in order (`lmm_prompt_script()`) or by a preset by question id for reruns and CI
#' (`lmm_prompt_preset()`). The result is the session: `lmm_session_script()` turns it into an R script,
#' `lmm_session_save()` stores it for replay.
#'
#' Questions are identified by ids of the form `step.question` (for example `roles.response`,
#' `compare.criterion`); the session's `events` hold every answer and navigation in order.
#'
#' @param data A data frame (ignored when `session` is given).
#' @param name Name recorded for the data.
#' @param prompt A function of one question; see [lmm_prompt_script()].
#' @param session A session to resume (for example from `lmm_session_load()`); the wizard continues at the
#'   first step whose action is not in its journal.
#' @param start Step to start at (default: the first unfinished step).
#' @param stop_after Step after which the wizard returns.
#' @param show_plots Draw the plots chosen in the diagnostics (default: in interactive sessions).
#' @param out Function that receives lines of text to display (default: `cli::cat_line`).
#' @param advanced_times Ask for separate random slope time, spatial correlation time,
#'   and residual variance groups in the covariance structures step.
#' @return The `lmm_session`, invisibly.
#' @examples
#' \donttest{
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' dir <- tempfile("lmmlab")
#' answers <- lmm_prompt_preset(list(
#'   roles.response = "height", roles.subject = "Seed", roles.time_kind = "continuous", roles.time_cont = "age",
#'   structures.restrict = TRUE, structures.resid = c("VC", "SP_EXP"), structures.ranef = "RI",
#'   plan.engines = "choose", plan.engine_list = "nlme", diagnose.influence = "no",
#'   export.dir = dir, export.what = c("script", "tables")))
#' session <- lmm_wizard(trees, name = "Loblolly", prompt = answers, out = function(x) invisible(NULL))
#' lmm_session_journal(session)
#' list.files(dir, recursive = TRUE)
#' }
#' @export
lmm_wizard <- function(data = NULL, name = NULL, prompt = lmm_prompt_console(), session = NULL, start = NULL,
                       stop_after = NULL, show_plots = interactive(), out = NULL,
                       advanced_times = FALSE) {
  if (is.null(name) && !is.null(data)) name <- paste(deparse(substitute(data), nlines = 1L), collapse = "")
  if (is.null(session)) {
    if (is.null(data)) .abort("Give `data` or a `session`.", "lmmlab_bad_arg")
    session <- lmm_session(data, name = name)
  } else .check_session(session)
  if (!is.function(prompt)) .abort("`prompt` must be a function of one question.", "lmmlab_bad_arg")
  tbl <- .wizard_steps
  for (nm in c(start, stop_after)) if (!is.null(nm) && !nm %in% tbl$step) .abort(paste0("Unknown step '", nm, "'."), "lmmlab_bad_arg")
  done <- vapply(session$journal, function(e) e$action, "")
  if (is.null(start)) {
    start <- if (length(done) <= 1L) "data" else {
      todo <- tbl$step[!tbl$action %in% done]
      if (length(todo)) todo[1L] else "export"
    }
  }
  ctx <- new.env(parent = emptyenv())
  ctx$advanced_times <- isTRUE(advanced_times)
  ctx$prompt <- prompt; ctx$s <- session; ctx$events0 <- session$events; ctx$show_plots <- show_plots; ctx$log <- list(); ctx$step <- start
  ctx$out <- if (is.null(out)) function(x) cli::cat_line(x) else out
  step <- start; stuck <- 0L; guard <- 0L
  repeat {
    guard <- guard + 1L
    if (guard > 1000L) .abort("The wizard did not finish after 1000 steps.", "lmmlab_wizard_stuck")
    row <- tbl[tbl$step == step, ]
    ctx$step <- step
    ctx$out(c("", paste0(cli::rule(left = row$label, width = 72L))))
    outcome <- tryCatch(get(paste0(".step_", step), mode = "function")(ctx),
                        lmmlab_nav = function(c) c$nav,
                        lmmlab_error = function(e) {
                          # failures of the prompt itself are the caller's, not a reason to ask again
                          if (any(grepl("^lmmlab_(prompt|not_interactive|wizard)", class(e)))) stop(e)
                          ctx$out(paste0("Not possible: ", conditionMessage(e)))
                          "retry"
                        })
    if (identical(outcome, "quit")) break
    if (identical(outcome, "retry")) {
      stuck <- stuck + 1L
      if (stuck > 5L) .abort(paste0("Step '", step, "' was repeated more than 5 times; stopping."), "lmmlab_wizard_stuck")
      next
    }
    stuck <- 0L
    if (identical(outcome, "back")) { step <- row$on_back; next }
    if (!is.null(stop_after) && identical(step, stop_after)) break
    if (is.na(row$on_ok)) break
    step <- row$on_ok
  }
  ctx$s$events <- c(ctx$events0, ctx$log)
  invisible(ctx$s)
}
