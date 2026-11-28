# L9 interface: questions and prompt back ends ----------------------------------------------------
#
# Every question of the wizard is a list built by .Q() and goes through ONE function, `prompt(q)`,
# which returns a validated answer or a navigation request. Three back ends: the console, a script of
# answers in order (tests, demonstrations) and a preset by question id (reruns, CI).

.Q <- function(id, text, type = c("choice", "multi", "text", "number", "confirm"), choices = NULL,
               labels = choices, default = NULL, min = NULL, max = NULL, required = TRUE, back = TRUE, help = NULL) {
  type <- match.arg(type)
  structure(list(id = id, text = text, type = type, choices = choices, labels = labels, default = default,
                 min = min, max = max, required = required, back = back, help = help), class = "lmm_question")
}

#' Navigation answers for scripted prompts
#'
#' `lmm_back()` goes one step back, `lmm_quit()` stops the wizard (the session is returned),
#' `lmm_default()` accepts the default of the question.
#'
#' @return An object of class `lmm_nav`.
#' @export
lmm_back <- function() structure(list(nav = "back"), class = "lmm_nav")
#' @rdname lmm_back
#' @export
lmm_quit <- function() structure(list(nav = "quit"), class = "lmm_nav")
#' @rdname lmm_back
#' @export
lmm_default <- function() structure(list(nav = "default"), class = "lmm_nav")

# Validates and normalises an answer: list(ok, value, msg).
.check_answer <- function(q, a) {
  bad <- function(msg) list(ok = FALSE, value = NULL, msg = msg)
  good <- function(v) list(ok = TRUE, value = v, msg = NULL)
  switch(q$type,
    confirm = if (is.logical(a) && length(a) == 1L && !is.na(a)) good(a) else bad("answer yes or no"),
    choice = if (is.character(a) && length(a) == 1L && !is.na(a) && a %in% q$choices) good(a)
             else bad(paste0("choose one of: ", paste(ifelse(nzchar(q$choices), q$choices, "(none)"), collapse = ", "))),
    multi = {
      if (is.null(a)) a <- character()
      if (!is.character(a) || anyNA(a)) bad("answer must be a set of names")
      else if (!all(a %in% q$choices)) bad(paste0("not among the choices: ", paste(setdiff(a, q$choices), collapse = ", ")))
      else if (length(unique(a)) < .dflt(q$min, 0L)) bad(paste0("choose at least ", q$min))
      else good(unique(a))
    },
    text = {
      if (is.null(a) || (length(a) == 1L && is.na(a))) a <- ""
      if (!is.character(a) || length(a) != 1L) bad("answer must be one text")
      else if (isTRUE(q$required) && !nzchar(trimws(a))) bad("an answer is required")
      else good(trimws(a))
    },
    number = {
      if (!is.numeric(a) || length(a) != 1L || !is.finite(a)) bad("answer must be one number")
      else if (!is.null(q$min) && a < q$min) bad(paste0("must be at least ", q$min))
      else if (!is.null(q$max) && a > q$max) bad(paste0("must be at most ", q$max))
      else good(as.numeric(a))
    })
}

.is_nav <- function(x) inherits(x, "lmm_nav")

#' Prompt back ends of the wizard
#'
#' `lmm_prompt_console()` asks on the console (numbered choices, Enter takes the default, `b` goes
#' back, `q` quits); it needs an interactive session. `lmm_prompt_script(answers)` takes a list of
#' answers in the order the wizard asks, named by question id, and stops with
#' `lmmlab_prompt_mismatch` if the wizard asks something else, `lmmlab_prompt_exhausted` if the list
#' ends, `lmmlab_prompt_invalid` for an answer the question does not accept; the elements may be
#' `lmm_back()`, `lmm_quit()` or `lmm_default()`. `lmm_prompt_preset(answers, defaults)` answers by
#' question id from a named list and takes the default of any question not in the list
#' (`defaults = TRUE`), otherwise stops with `lmmlab_prompt_missing`; it never goes back, which makes
#' it the mode for reruns and CI. Every back end is a function of one question, so any function with
#' that signature can be used as `prompt`.
#'
#' @param answers A named list (ids as names).
#' @param defaults Take the default of questions that have no entry.
#' @param reader,writer Console input and output functions (for testing).
#' @return A function of class `lmm_prompt`.
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' # answers in the order the wizard asks, by question id; lmm_quit() leaves the wizard
#' p <- lmm_prompt_script(list(data.continue = TRUE, roles.response = lmm_quit()))
#' s <- lmm_wizard(trees, name = "Loblolly", prompt = p, out = function(x) invisible(NULL))
#' lmm_session_journal(s)
#' @export
lmm_prompt_script <- function(answers) {
  if (!is.list(answers) || (length(answers) && (is.null(names(answers)) || any(!nzchar(names(answers)))))) {
    .abort("`answers` must be a list named by question id.", "lmmlab_bad_arg")
  }
  i <- 0L
  structure(function(q) {
    i <<- i + 1L
    if (i > length(answers)) .abort(paste0("The scripted answers ended; the wizard asks '", q$id, "'."), "lmmlab_prompt_exhausted")
    if (!identical(names(answers)[i], q$id)) {
      .abort(paste0("Scripted answer ", i, " is for '", names(answers)[i], "', but the wizard asks '", q$id, "'."), "lmmlab_prompt_mismatch")
    }
    a <- answers[[i]]
    if (.is_nav(a)) return(a)
    r <- .check_answer(q, a)
    if (!r$ok) .abort(paste0("Answer to '", q$id, "' rejected: ", r$msg, "."), "lmmlab_prompt_invalid")
    r$value
  }, class = "lmm_prompt")
}

#' @rdname lmm_prompt_script
#' @export
lmm_prompt_preset <- function(answers = list(), defaults = TRUE) {
  if (!is.list(answers)) .abort("`answers` must be a named list.", "lmmlab_bad_arg")
  structure(function(q) {
    if (q$id %in% names(answers)) {
      a <- answers[[q$id]]
      if (.is_nav(a)) { if (identical(a$nav, "default") && !is.null(q$default)) return(q$default) else .abort(paste0("A preset cannot navigate ('", q$id, "')."), "lmmlab_prompt_invalid") }
      r <- .check_answer(q, a)
      if (!r$ok) .abort(paste0("Answer to '", q$id, "' rejected: ", r$msg, "."), "lmmlab_prompt_invalid")
      return(r$value)
    }
    if (isTRUE(defaults) && !is.null(q$default)) return(q$default)
    .abort(paste0("No answer and no default for '", q$id, "'."), "lmmlab_prompt_missing")
  }, class = "lmm_prompt")
}

.show_default <- function(q) {
  d <- q$default
  if (is.null(d)) return("")
  if (q$type == "confirm") return(if (d) "yes" else "no")
  if (q$type == "multi") return(if (length(d)) paste(d, collapse = ", ") else "none")
  if (q$type == "choice") return(if (nzchar(d)) d else q$labels[match(d, q$choices)])
  if (q$type == "text" && !nzchar(d)) return("empty")
  as.character(d)
}

# Console input -> candidate answer (or a navigation object); NULL means "could not read".
.parse_input <- function(q, txt) {
  t <- trimws(txt); lt <- tolower(t)
  if (q$back && lt %in% c("b", "back")) return(lmm_back())
  if (lt %in% c("q", "quit")) return(lmm_quit())
  if (!nzchar(t)) return(lmm_default())
  pick <- function(tok) {
    if (grepl("^[0-9]+$", tok)) { n <- as.integer(tok); if (n >= 1L && n <= length(q$choices)) return(q$choices[n]) else return(NA_character_) }
    hit <- which(tolower(q$choices) == tolower(tok) | tolower(q$labels) == tolower(tok))
    if (length(hit)) q$choices[hit[1L]] else if (identical(tok, "-") && "" %in% q$choices) "" else NA_character_
  }
  switch(q$type,
    confirm = if (lt %in% c("y", "yes", "true")) TRUE else if (lt %in% c("n", "no", "false")) FALSE else NA,
    choice = pick(t),
    multi = {
      if (lt %in% c("none", "-")) return(character())
      if (lt == "all") return(q$choices[nzchar(q$choices)])
      tok <- strsplit(t, "[, ]+")[[1L]]; tok <- tok[nzchar(tok)]
      v <- vapply(tok, pick, ""); if (anyNA(v)) NA_character_ else unname(v)
    },
    number = suppressWarnings(as.numeric(t)),
    text = if (identical(t, "-")) "" else t)
}

#' @rdname lmm_prompt_script
#' @export
lmm_prompt_console <- function(reader = NULL, writer = NULL) {
  if (is.null(writer)) writer <- function(x) cat(x, sep = "\n")
  structure(function(q) {
    rd <- reader
    if (is.null(rd)) {
      if (!interactive()) .abort("The console prompt needs an interactive session; use lmm_prompt_preset() or lmm_prompt_script().", "lmmlab_not_interactive")
      rd <- function(p) readline(p)
    }
    repeat {
      writer(c("", q$text))
      if (!is.null(q$help)) writer(paste0("  (", q$help, ")"))
      if (q$type %in% c("choice", "multi")) {
        mark <- if (q$type == "choice") q$choices %in% q$default else q$choices %in% q$default
        writer(sprintf("  %2d) %s%s", seq_along(q$choices), q$labels, ifelse(mark & length(q$default) > 0L, "   <- default", "")))
      }
      hint <- c(if (!is.null(q$default)) paste0("Enter = ", .show_default(q)),
                if (q$type == "confirm") "y/n", if (q$type == "multi") "numbers or names separated by commas, 'all', 'none'",
                if (q$back) "b = back", "q = quit")
      writer(paste0("  [", paste(hint, collapse = "; "), "]"))
      a <- .parse_input(q, rd("> "))
      if (.is_nav(a)) {
        if (identical(a$nav, "default")) {
          if (is.null(q$default)) { writer("  an answer is required"); next }
          return(q$default)
        }
        return(a)
      }
      r <- .check_answer(q, a)
      if (r$ok) return(r$value)
      writer(paste0("  not accepted: ", r$msg))
    }
  }, class = "lmm_prompt")
}
