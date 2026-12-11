# L9 interface: analysis session, journal, replay, script ------------------------------------------
#
# A session is an immutable S3 list. Every action is one call of the scripting API with plain-data
# arguments; the journal holds the effective path (one entry per action) and replaying it rebuilds
# every result. The wizard only asks questions and calls lmm_session_do().

.session_schema <- "lmmlab_session_1"
.action_order <- c("data", "roles", "model", "structures", "plan", "fit", "compare", "select",
                   "diagnose", "plots", "export")

.dflt <- function(x, y) if (is.null(x)) y else x

# Drop NULL and empty entries; every remaining argument must be named.
.clean_args <- function(a) {
  keep <- vapply(a, function(v) !is.null(v) && length(v) > 0L, NA)
  a <- a[keep]
  if (!length(a)) return(list())
  if (length(a) && (is.null(names(a)) || any(!nzchar(names(a))))) .abort("Action arguments must be named.", "lmmlab_bad_arg")
  a
}

.dep1 <- function(x) paste(deparse(x, width.cutoff = 500L), collapse = " ")

# "lhs <- fn(first, a = 1, b = "x")" as lines of code
.call_text <- function(lhs, fn, first = NULL, args = list()) {
  parts <- vapply(names(args), function(n) paste0(n, " = ", .dep1(args[[n]])), "")
  items <- c(first, unname(parts))
  one <- paste0(lhs, " <- ", fn, "(", paste(items, collapse = ", "), ")")
  if (nchar(one) <= 90L) return(one)
  c(paste0(lhs, " <- ", fn, "("), paste0("  ", items, c(rep(",", length(items) - 1L), "")), ")")
}

.actions <- list(
  data = list(
    needs = character(), sets = "study0",
    run = function(s, a) list(study0 = lmm_data(s$data, name = a$name)),
    script = function(s, a) .call_text("study", "lmm_data", "data", list(name = a$name))),
  roles = list(
    needs = "study0", sets = "study",
    run = function(s, a) list(study = do.call(lmm_roles, c(list(s$state$study0), a))),
    script = function(s, a) .call_text("study", "lmm_roles", "study", a)),
  model = list(
    needs = "study", sets = c("model_args", "spec"),
    run = function(s, a) list(model_args = a, spec = do.call(lmm_spec, c(list(s$state$study), a))),
    script = function(s, a) .call_text("spec", "lmm_spec", "study", a)),
  structures = list(
    needs = c("study", "model_args"), sets = "cands",
    run = function(s, a) list(cands = do.call(lmm_candidates, c(list(s$state$study), s$state$model_args, a))),
    script = function(s, a) .call_text("cands", "lmm_candidates", "study", c(s$state$model_args, a))),
  plan = list(
    needs = c("cands", "study"), sets = "plan",
    run = function(s, a) list(plan = do.call(lmm_plan, c(list(s$state$cands, study = s$state$study), a))),
    script = function(s, a) .call_text("plan", "lmm_plan", c("cands", "study = study"), a)),
  fit = list(
    needs = "plan", sets = "set",
    run = function(s, a, progress = NULL, checkpoint = NULL) {
      list(set = lmm_fit_all(s$state$plan, s$state$study, progress = progress, checkpoint = checkpoint))
    },
    script = function(s, a) .call_text("set", "lmm_fit_all", c("plan", "study"))),
  compare = list(
    needs = "set", sets = "cmp",
    run = function(s, a) list(cmp = do.call(lmm_compare, c(list(s$state$set), a))),
    script = function(s, a) .call_text("cmp", "lmm_compare", "set", a)),
  select = list(
    needs = "cmp", sets = "sel",
    run = function(s, a) list(sel = do.call(lmm_select, c(list(s$state$cmp), a))),
    script = function(s, a) .call_text("sel", "lmm_select", "cmp", a)),
  diagnose = list(
    needs = "sel", sets = c("diag", "diag_group"),
    run = function(s, a) {
      g <- .dflt(a$group, names(s$state$sel$fit)[1L])
      if (!length(g) || !g %in% names(s$state$sel$fit)) .abort(paste0("`group` must be one of: ", paste(names(s$state$sel$fit), collapse = ", "), "."), "lmmlab_bad_arg")
      a$group <- NULL
      list(diag = do.call(lmm_diagnose, c(list(s$state$sel$fit[[g]], s$state$study), a)), diag_group = g)
    },
    script = function(s, a) {
      g <- .dflt(a$group, names(s$state$sel$fit)[1L]); a$group <- NULL
      c(paste0("fit <- sel$fit[[", .dep1(g), "]]"), .call_text("dg", "lmm_diagnose", c("fit", "study"), a))
    }),
  plots = list(
    needs = "diag", sets = "plots",
    run = function(s, a) {
      ok <- names(lmm_plots(s$state$diag))
      bad <- setdiff(a$which, ok)
      if (length(bad)) .abort(paste0("Plot(s) not available for this diagnosis: ", paste(bad, collapse = ", "), "."), "lmmlab_not_available")
      list(plots = .dflt(a$which, character()))
    },
    script = function(s, a) if (length(a$which)) paste0("print(lmm_plot(dg, ", vapply(a$which, .dep1, ""), "))") else character()),
  export = list(
    needs = "study", sets = "exported",
    run = function(s, a) list(exported = .export_session(s, a)),
    script = function(s, a) character())
)
.action_owner <- unlist(lapply(names(.actions), function(n) stats::setNames(rep(n, length(.actions[[n]]$sets)), .actions[[n]]$sets)))

.versions <- function() {
  v <- function(p) tryCatch(as.character(utils::packageVersion(p)), error = function(e) NA_character_)
  c(R = paste(R.version$major, R.version$minor, sep = "."), lmmlab = v("lmmlab"), nlme = v("nlme"), mmrm = v("mmrm"),
    lme4 = v("lme4"), glmmTMB = v("glmmTMB"))
}

.check_session <- function(x) if (!inherits(x, "lmm_session")) .abort("`session` must be an lmm_session (see lmm_session()).", "lmmlab_bad_arg")

#' Analysis session, journal and replay
#'
#' A session holds the data, the journal of actions and the results of every step. The wizard
#' (`lmm_wizard()`) and a script use the same actions, so a session built by hand and one built
#' through the wizard are interchangeable. Actions, in order: `data`, `roles` (arguments of
#' `lmm_roles()`), `model` (arguments of `lmm_spec()` that all candidates share), `structures`
#' (`space`, `resid`, `ranef`, `include`, `exclude` of `lmm_candidates()`), `plan` (`engines`,
#' `max_fits`, `cohort`), `fit`, `compare` (arguments of `lmm_compare()`), `select` (`id`), `diagnose`
#' (`group` and the arguments of `lmm_diagnose()`), `plots` (`which`) and `export` (`dir`, `what`).
#'
#' `lmm_session_do()` runs one action. Repeating an action with the same arguments changes nothing
#' (nothing is refitted); an action with new arguments replaces its journal entry and discards the
#' results and entries of every later step. An action whose prerequisite is missing is refused
#' (`lmmlab_session_order`).
#'
#' `lmm_session_replay()` rebuilds a session from a journal and the data; `lmm_session_save()` writes
#' the journal, the data hash and the package versions (the data only on request, no fitted models),
#' `lmm_session_load()` reads it back and replays it. The data must have the saved hash
#' (`lmmlab_hash_mismatch`); a different R or package version is reported as a warning
#' (`lmmlab_version_drift`). `lmm_session_script()` returns the whole analysis as an R script that
#' calls the scripting API; once a model is selected, its standalone code (no lmmlab needed)
#' follows as comments. `lmm_session_journal()` lists the journal as a table.
#'
#' @param data A data frame.
#' @param name Name recorded for the data (default: the expression passed).
#' @param session An `lmm_session`.
#' @param action One of the action names above.
#' @param ... Arguments of the action, as in the corresponding API function.
#' @param .progress Optional callback for the `fit` action, passed to `lmm_fit_all()`.
#' @param .checkpoint Optional local checkpoint directory for fitting. It is
#'   transient and omitted from the journal and generated session script.
#'   It is transient and is never stored in the session journal.
#' @param x A session or a journal (list of entries `list(action, args)`).
#' @param upto Replay only up to and including this action.
#' @param export Replay `export` entries too (writes files).
#' @param file File path (`.rds`).
#' @param include_data Store the data frame in the file.
#' @return `lmm_session()`, `lmm_session_do()`, `lmm_session_replay()` and `lmm_session_load()`
#'   return an `lmm_session`; `lmm_session_script()` a character vector (class `lmm_code`);
#'   `lmm_session_journal()` a data frame; `lmm_session_save()` the file path, invisibly.
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' s <- lmm_session(trees, name = "Loblolly")
#' s <- lmm_session_do(s, "roles", response = "height", subject = "Seed", time_cont = "age")
#' s <- lmm_session_do(s, "model", family = "gaussian")
#' s <- lmm_session_do(s, "structures", space = "marginal", resid = c("VC", "SP_EXP"))
#' lmm_session_journal(s)
#' lmm_session_script(s)
#' file <- tempfile(fileext = ".rds")
#' lmm_session_save(s, file)
#' again <- lmm_session_load(file, data = trees)
#' identical(again$state$cands$table, s$state$cands$table)
#' @export
lmm_session <- function(data, name = NULL) {
  if (is.null(name)) name <- paste(deparse(substitute(data), nlines = 1L), collapse = "")
  if (!is.data.frame(data)) .abort("`data` must be a data frame.", "lmmlab_bad_data")
  s <- structure(list(schema = .session_schema, data_name = name, data_hash = NA_character_, data = data,
                      journal = list(), events = list(), state = list(), step = NA_character_,
                      versions = .versions()), class = "lmm_session")
  s <- lmm_session_do(s, "data", name = name)
  s$data_hash <- s$state$study0$hash
  s
}

#' @rdname lmm_session
#' @export
lmm_session_do <- function(session, action, ..., .progress = NULL, .checkpoint = NULL) {
  .check_session(session)
  if (!is.character(action) || length(action) != 1L || !action %in% .action_order) {
    .abort(paste0("`action` must be one of: ", paste(.action_order, collapse = ", "), "."), "lmmlab_bad_arg")
  }
  def <- .actions[[action]]; args <- .clean_args(list(...)); k <- match(action, .action_order)
  if (!is.null(.progress) && action != "fit") .abort("`.progress` is only available for the `fit` action.", "lmmlab_bad_arg")
  if (!is.null(.checkpoint) && action != "fit") .abort("`.checkpoint` is only available for the `fit` action.", "lmmlab_bad_arg")
  miss <- setdiff(def$needs, names(session$state))
  if (length(miss)) .abort(paste0("Action '", action, "' needs the result of an earlier step (", paste(miss, collapse = ", "), "); run the earlier actions first."), "lmmlab_session_order")
  at <- vapply(session$journal, function(e) match(e$action, .action_order), 0L)
  old <- session$journal[at == k]
  if (action != "export" && length(old) && identical(old[[1L]]$args, args)) return(session)
  nxt <- session
  nxt$journal <- c(session$journal[at < k], list(list(action = action, args = args)))
  if (action != "export") {
    drop <- names(.action_owner)[match(.action_owner, .action_order) >= k]
    nxt$state[drop] <- NULL
  }
  upd <- if (action == "fit") def$run(nxt, args, progress = .progress, checkpoint = .checkpoint) else def$run(nxt, args)
  if (!is.null(nxt$app_context$rationale) && k <= match("select", .action_order)) nxt$app_context$rationale <- NULL
  for (n in names(upd)) nxt$state[[n]] <- upd[[n]]
  nxt$step <- action
  nxt
}

#' @rdname lmm_session
#' @export
lmm_session_journal <- function(session) {
  .check_session(session)
  j <- session$journal
  data.frame(n = seq_along(j), action = vapply(j, function(e) e$action, ""),
             args = vapply(j, function(e) if (length(e$args)) paste(vapply(names(e$args), function(n) paste0(n, " = ", .dep1(e$args[[n]])), ""), collapse = ", ") else "", ""),
             stringsAsFactors = FALSE)
}

#' @rdname lmm_session
#' @export
lmm_session_replay <- function(x, data, upto = NULL, export = FALSE, .checkpoint = NULL) {
  journal <- if (inherits(x, "lmm_session")) x$journal else x
  if (!is.list(journal) || !length(journal) || !identical(journal[[1L]]$action, "data")) .abort("A journal starts with the `data` action.", "lmmlab_bad_arg")
  if (!is.null(upto) && !upto %in% .action_order) .abort("`upto` must be an action name.", "lmmlab_bad_arg")
  s <- lmm_session(data, name = journal[[1L]]$args$name)
  for (e in journal[-1L]) {
    if (!is.null(upto) && match(e$action, .action_order) > match(upto, .action_order)) break
    if (identical(e$action, "export") && !export) next
    checkpoint <- if (identical(e$action, "fit")) list(.checkpoint = .checkpoint)
    s <- do.call(lmm_session_do, c(list(s, e$action), e$args, checkpoint))
  }
  if (inherits(x, "lmm_session")) {
    s$events <- x$events
    s$app_context <- x$app_context
  }
  s
}

#' @rdname lmm_session
#' @export
lmm_session_save <- function(session, file, include_data = FALSE) {
  .check_session(session)
  obj <- list(schema = .session_schema, data_name = session$data_name, data_hash = session$data_hash,
              journal = session$journal, events = session$events, versions = session$versions,
              data = if (isTRUE(include_data)) session$data else NULL)
  obj$app_context <- session$app_context
  saveRDS(obj, file)
  invisible(file)
}

#' @rdname lmm_session
#' @export
lmm_session_load <- function(file, data = NULL, upto = NULL, export = FALSE, .checkpoint = NULL) {
  obj <- readRDS(file)
  if (!is.list(obj) || !identical(obj$schema, .session_schema)) .abort("Not an lmmlab session file (schema mismatch).", "lmmlab_bad_session")
  if (is.null(data)) data <- obj$data
  if (is.null(data)) .abort("The file holds no data; pass `data`.", c("lmmlab_session_needs_data", "lmmlab_bad_session"))
  h <- lmm_data(data, name = obj$data_name)$hash
  if (!identical(h, obj$data_hash)) {
    .abort(paste0("The data differ from the saved session (hash ", substr(h, 1L, 8L), " against ", substr(obj$data_hash, 1L, 8L), ")."), "lmmlab_hash_mismatch")
  }
  now <- .versions(); was <- obj$versions
  diff <- names(now)[!mapply(identical, as.list(now), as.list(was[names(now)]))]
  if (length(diff)) {
    warning(structure(class = c("lmmlab_version_drift", "warning", "condition"),
      list(message = paste0("Versions differ from the saved session: ", paste0(diff, " ", ifelse(is.na(was[diff]), "-", was[diff]), " -> ", ifelse(is.na(now[diff]), "-", now[diff]), collapse = "; "),
                            ". Results may differ."), call = NULL)))
  }
  s <- lmm_session_replay(obj$journal, data, upto = upto, export = export, .checkpoint = .checkpoint)
  s$events <- .dflt(obj$events, list())
  s$app_context <- obj$app_context
  s
}

#' @rdname lmm_session
#' @export
lmm_session_script <- function(session) {
  .check_session(session)
  v <- session$versions
  out <- c(paste0("# lmmlab analysis script. Data: ", session$data_name, " (hash ", substr(session$data_hash, 1L, 8L), ")."),
           paste0("# Built with R ", v[["R"]], ", lmmlab ", .dflt(v[["lmmlab"]], "-"), ", ",
                  paste(names(v)[-(1:2)], ifelse(is.na(v[-(1:2)]), "-", v[-(1:2)]), collapse = ", "), "."),
           "# `data` must be that data frame.", "library(lmmlab)", "")
  # the script reflects the effective journal; each entry sees the state that its predecessors built
  for (e in session$journal) {
    if (identical(e$action, "export")) next
    out <- c(out, .actions[[e$action]]$script(session, e$args))
  }
  if (length(session$state$sel$fit)) {
    g <- .dflt(session$state$diag_group, names(session$state$sel$fit)[1L]); f <- session$state$sel$fit[[g]]
    out <- c(out, "", "# Standalone code of the selected model (needs the modelling packages, not lmmlab):",
             { cl <- unclass(f$code); ifelse(startsWith(cl, "#"), paste0("#", cl), paste0("# ", cl)) })
  }
  structure(out, class = "lmm_code")
}

#' @export
print.lmm_session <- function(x, ...) {
  cat("<lmm_session> ", x$data_name, " (hash ", substr(x$data_hash, 1L, 8L), "), ", length(x$journal), " journal entries\n", sep = "")
  j <- lmm_session_journal(x)
  for (i in seq_len(nrow(j))) cat(sprintf("  %2d  %-11s %s\n", j$n[i], j$action[i], substr(j$args[i], 1L, 90L)))
  invisible(x)
}

# Writes the files of an export action; returns the relative file names.
.export_session <- function(s, a) {
  dir <- a$dir
  if (!is.character(dir) || length(dir) != 1L || !nzchar(dir)) .abort("`dir` must be a directory path.", "lmmlab_bad_arg")
  what <- .dflt(a$what, c("script", "session", "tables"))
  bad <- setdiff(what, c("script", "session", "tables", "plots"))
  if (length(bad)) .abort(paste0("Unknown export item: ", paste(bad, collapse = ", "), "."), "lmmlab_bad_arg")
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  st <- s$state; files <- character()
  wr <- function(rel, f) { p <- file.path(dir, rel); dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE); f(p); files <<- c(files, rel) }
  csv <- function(rel, d) wr(rel, function(p) utils::write.csv(d, p, row.names = FALSE, na = ""))
  if ("script" %in% what) wr("analysis.R", function(p) writeLines(unclass(lmm_session_script(s)), p))
  if ("session" %in% what) wr("session.rds", function(p) lmm_session_save(s, p))
  if ("tables" %in% what) {
    if (!is.null(st$cands)) csv("tables/candidates.csv", st$cands$table)
    if (!is.null(st$set)) csv("tables/fit-table.csv", lmm_fit_table(st$set))
    if (!is.null(st$cmp)) csv("tables/comparison.csv", st$cmp$table)
    if (!is.null(st$cmp[["gr"]])) csv("tables/comparison-gr-sensitivity.csv", st$cmp$gr)
    if (!is.null(st$sel)) csv("tables/selection.csv", st$sel$selection)
    if (!is.null(st$diag)) {
      d <- st$diag
      if (!is.null(d$tests)) csv("tables/diagnosis-tests.csv", d$tests)
      if (!is.null(d$boundary)) csv("tables/diagnosis-variance-components.csv", d$boundary)
      if (!is.null(d$influence)) csv("tables/diagnosis-influence.csv", d$influence)
      if (!is.null(d$gr)) {
        csv("tables/diagnosis-gr-sensitivity.csv", d$gr$sensitivity)
        csv("tables/diagnosis-gr-subjects.csv", d$gr$subjects)
      }
    }
  }
  if ("plots" %in% what) {
    if (is.null(st$diag)) .abort("Plots need a diagnosis (run the diagnose action first).", "lmmlab_session_order")
    nm <- .dflt(a$plots, .dflt(st$plots, names(lmm_plots(st$diag))))
    for (n in nm) wr(file.path("plots", paste0(n, ".png")), function(p) ggplot2::ggsave(p, lmm_plot(st$diag, n), width = 7.5, height = 4.8, dpi = 120))
  }
  sort(files)
}
