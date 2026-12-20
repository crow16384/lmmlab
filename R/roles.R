# L2: variable roles ------------------------------------------------------------

.role_slots <- c("response", "subject", "time_cont", "time_cat", "group",
                 "baseline", "covariates", "ignore")
.role_multi <- c("covariates", "ignore")

.empty_roles <- function() {
  r <- lapply(.role_slots, function(s) if (s %in% .role_multi) character() else NA_character_)
  names(r) <- .role_slots
  r
}

.norm_role <- function(slot, value) {
  if (is.null(value)) return(if (slot %in% .role_multi) character() else NA_character_)
  value <- as.character(value)
  if (slot %in% .role_multi) return(unique(value[!is.na(value)]))
  if (length(value) != 1L) {
    .abort(paste0("Role `", slot, "` takes exactly one variable."), "lmmlab_bad_roles")
  }
  value
}

# Long table (role, variable) of everything assigned.
.role_table <- function(roles) {
  rows <- lapply(.role_slots, function(s) {
    v <- roles[[s]]
    v <- v[!is.na(v)]
    if (!length(v)) return(NULL)
    data.frame(role = s, variable = v, stringsAsFactors = FALSE)
  })
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) return(data.frame(role = character(), variable = character(),
                                       stringsAsFactors = FALSE))
  do.call(rbind, rows)
}

#' Assign variable roles
#'
#' Roles: `response`, `subject`, `time_cont` (continuous time), `time_cat`
#' (visit factor), `group` (treatment/exposure), `baseline`, `covariates`,
#' `ignore`. `time_cont` and `time_cat` may name the same column (two forms
#' of one variable) or two
#' different columns. Continuous time cannot contain infinite values. Pass `NULL` to clear a role of an existing `lmm_study`.
#'
#' @param x A data frame, an `lmm_data`, or an `lmm_study` (roles are then updated).
#' @param ... Role assignments by name.
#' @return An `lmm_study`: data, roles, profile, issues.
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
#' study
#' lmm_issues(study)
#' @export
lmm_roles <- function(x, ...) {
  nm <- paste(deparse(substitute(x), nlines = 1L), collapse = "")
  args <- list(...)
  if (length(args) && (is.null(names(args)) || any(!nzchar(names(args))))) {
    .abort("All role assignments must be named.", "lmmlab_bad_roles")
  }
  bad <- setdiff(names(args), .role_slots)
  if (length(bad)) {
    .abort(paste0("Unknown role(s): ", paste(bad, collapse = ", "),
                  ". Valid: ", paste(.role_slots, collapse = ", "), "."),
           "lmmlab_bad_roles")
  }
  if (inherits(x, "lmm_study")) {
    dobj <- x$data_obj
    base <- unclass(x$roles)
    attributes(base) <- list(names = .role_slots)
  } else {
    dobj <- if (inherits(x, "lmm_data")) x else lmm_data(x, name = nm)
    base <- .empty_roles()
  }
  for (k in names(args)) base[k] <- list(.norm_role(k, args[[k]]))
  roles <- structure(base, class = "lmm_roles", source = "user")
  .build_study(dobj, roles)
}

# Name patterns (lower case, exact match, priority = position) ------------------
.role_name_patterns <- list(
  subject  = c("usubjid", "subjid", "subjectid", "subject", "subj", "patientid",
               "patient", "pid", "participant", "idno", "id"),
  time     = c("avisit", "visit", "avisitn", "visitn", "timepoint", "tpt", "time",
               "week", "wk", "month", "day", "days", "age", "period", "occasion",
               "wave", "t"),
  response = c("aval", "chg", "y", "resp", "response", "outcome", "dv", "value", "score"),
  group    = c("armcd", "arm", "trt01p", "trt01a", "trtp", "trta", "trt", "treatment",
               "trtgrp", "group", "grp", "dose"),
  baseline = c("base", "bl", "baseline")
)

.propose_roles <- function(dobj) {
  d <- dobj$data
  nm <- names(d); lnm <- tolower(nm)
  r <- .empty_roles()
  supported <- vapply(d, .supported_type, logical(1))
  is_num <- vapply(d, is.numeric, logical(1))
  is_cat <- vapply(d, function(z) is.factor(z) || is.character(z) || is.logical(z), logical(1))
  free <- supported
  pick <- function(pats, ok) {
    for (p in pats) {
      i <- which(lnm == p & ok & free)
      if (length(i)) { free[i[1L]] <<- FALSE; return(nm[i[1L]]) }
    }
    NA_character_
  }
  r$subject <- pick(.role_name_patterns$subject, rep(TRUE, length(nm)))
  const_in_subj <- function(j) {
    if (is.na(r$subject)) return(TRUE)
    s <- as.character(d[[r$subject]])
    all(vapply(split(d[[j]], s), function(z) length(unique(z[!is.na(z)])) <= 1L, logical(1)))
  }
  r$time_cat  <- pick(.role_name_patterns$time, is_cat)
  r$time_cont <- pick(.role_name_patterns$time, is_num)
  r$response  <- pick(.role_name_patterns$response, is_num | vapply(d, is.logical, logical(1)))
  ok_group <- (is_cat | (is_num & vapply(d, function(z) length(unique(z[!is.na(z)])) <= 6L, logical(1)))) &
    vapply(seq_along(nm), const_in_subj, logical(1))
  r$group <- pick(.role_name_patterns$group, ok_group)
  b <- pick(.role_name_patterns$baseline, is_num)
  if (is.na(b)) {
    i <- which(grepl("(^|_|\\.)(bl|base|baseline)$", lnm) & is_num & free)
    if (length(i)) { b <- nm[i[1L]]; free[i[1L]] <- FALSE }
  }
  r$baseline <- b
  cand <- nm[free & vapply(d, function(z) length(unique(z[!is.na(z)])) > 1L, logical(1))]
  roles <- structure(r, class = "lmm_roles", source = "proposed",
                     covariate_candidates = cand)
  roles
}

#' Propose roles from column names and types
#'
#' Deterministic rule-based proposal (name patterns by priority, type checks,
#' constancy within subject for `group`). Nothing is guessed from data beyond
#' that; unmatched roles stay unset. Adjust with [lmm_roles()].
#'
#' @param x A data frame or `lmm_data`.
#' @return An `lmm_study` whose roles have source `"proposed"`.
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' lmm_propose_roles(trees)
#' @export
lmm_propose_roles <- function(x) {
  nm <- paste(deparse(substitute(x), nlines = 1L), collapse = "")
  dobj <- if (inherits(x, "lmm_data")) x else lmm_data(x, name = nm)
  .build_study(dobj, .propose_roles(dobj))
}

#' @export
format.lmm_roles <- function(x, ...) {
  src <- attr(x, "source")
  lines <- paste0("roles (", if (is.null(src)) "user" else src, "):")
  for (s in .role_slots) {
    v <- x[[s]]; v <- v[!is.na(v)]
    lines <- c(lines, sprintf("  %-14s %s", s, if (length(v)) paste(v, collapse = ", ") else "-"))
  }
  cand <- attr(x, "covariate_candidates")
  if (length(cand)) lines <- c(lines, paste0("  unassigned candidates: ", paste(cand, collapse = ", ")))
  lines
}

#' @export
print.lmm_roles <- function(x, ...) {
  cat(format(x), sep = "\n")
  invisible(x)
}

# Role validation ---------------------------------------------------------------

# Errors that make the profile/checks meaningless.
.blocking_codes <- c("D001", "R001", "R002", "R003", "R004", "R005", "R006",
                     "R007", "R008", "R011", "R013")

.check_roles <- function(dobj, roles) {
  d <- dobj$data
  out <- list()
  push <- function(z) out[[length(out) + 1L]] <<- z
  if (is.na(roles$response)) push(.new_issue("R001"))
  if (is.na(roles$subject)) push(.new_issue("R002"))
  if (is.na(roles$time_cont) && is.na(roles$time_cat)) push(.new_issue("R003"))
  tab <- .role_table(roles)
  miss <- tab[!tab$variable %in% names(d), , drop = FALSE]
  for (i in seq_len(nrow(miss))) {
    push(.new_issue("R004", where = miss$variable[i], detail = paste0("(role ", miss$role[i], ").")))
  }
  # conflicts: same variable in >1 role, except the time_cont/time_cat pair
  for (v in sort(unique(tab$variable), method = "radix")) {
    rs <- sort(tab$role[tab$variable == v], method = "radix")
    if (length(rs) > 1L && !identical(rs, c("time_cat", "time_cont"))) {
      push(.new_issue("R005", where = v, detail = paste0("(roles: ", paste(rs, collapse = ", "), ").")))
    }
  }
  has <- function(slot) !is.na(roles[[slot]]) && roles[[slot]] %in% names(d)
  if (has("response")) {
    ty <- lmm_response_type(d[[roles$response]])$type
    if (ty %in% c("unsupported", "empty")) {
      push(.new_issue("R006", where = roles$response, detail = paste0("(detected: ", ty, ").")))
    }
  }
  if (has("time_cont") && !is.numeric(d[[roles$time_cont]])) {
    push(.new_issue("R007", where = roles$time_cont,
                    detail = paste0("(class ", class(d[[roles$time_cont]])[1L], ").")))
  }
  if (has("time_cont") && is.numeric(d[[roles$time_cont]])) {
    n_inf <- sum(is.infinite(d[[roles$time_cont]]))
    if (n_inf > 0L) push(.new_issue("R013", where = roles$time_cont, n = n_inf))
  }
  if (has("time_cat")) {
    nl <- length(unique(d[[roles$time_cat]][!is.na(d[[roles$time_cat]])]))
    if (nl < 2L) push(.new_issue("R008", where = roles$time_cat, n = nl))
    if (nl > 15L) push(.new_issue("R009", where = roles$time_cat, n = nl,
                                  detail = paste0("(", nl, " levels).")))
  }
  if (has("subject")) {
    ns <- length(unique(d[[roles$subject]][!is.na(d[[roles$subject]])]))
    if (ns < 2L) push(.new_issue("R011", where = roles$subject, n = ns))
    else if (ns < 10L) push(.new_issue("R010", where = roles$subject, n = ns,
                                       detail = paste0("(", ns, " subjects).")))
  }
  if (has("time_cont") && is.numeric(d[[roles$time_cont]]) && is.na(roles$time_cat)) {
    nd <- length(unique(d[[roles$time_cont]][!is.na(d[[roles$time_cont]])]))
    if (nd <= 8L) push(.new_issue("R012", where = roles$time_cont, n = nd,
                                  detail = paste0("(", nd, " distinct values).")))
  }
  do.call(.bind_issues, out)
}
