# Issue catalogue and issue objects --------------------------------------------
# One row per code. Every emitted issue must come from this catalogue (enforced in
# .new_issue) and every catalogue row must be emitted by some tested scenario
# (enforced in tests): the two-way reconciliation keeps the catalogue honest.

.issue_catalog <- function() {
  rows <- list()
  add <- function(code, name, severity, text) {
    rows[[length(rows) + 1L]] <<- list(code = code, name = name,
                                       severity = severity, text = text)
  }
  # data level (role independent)
  add("D001", "EMPTY_DATA",              "error",   "The data has no rows or no columns.")
  add("D002", "DUPLICATE_ROWS",          "warning", "Fully duplicated rows are present.")
  add("D003", "WIDE_FORMAT_SUSPECTED",   "note",    "Columns look like a wide repeated-measures layout; long format is required.")
  add("D004", "CONSTANT_COLUMN",         "note",    "Column has a single distinct value.")
  add("D005", "ALL_NA_COLUMN",           "warning", "Column contains only missing values.")
  add("D006", "UNSUPPORTED_COLUMN_TYPE", "warning", "Column type is not supported as a model variable.")
  add("D007", "NAME_NOT_SYNTACTIC",      "note",    "Column name is not a syntactic R name; formulas will need back-ticks.")
  # role level
  add("R001", "ROLE_MISSING_RESPONSE",   "error",   "No response variable assigned.")
  add("R002", "ROLE_MISSING_SUBJECT",    "error",   "No subject variable assigned.")
  add("R003", "ROLE_MISSING_TIME",       "error",   "Neither a continuous nor a categorical time variable assigned.")
  add("R004", "COLUMN_NOT_FOUND",        "error",   "Assigned variable is not a column of the data.")
  add("R005", "ROLE_CONFLICT",           "error",   "One variable is assigned to incompatible roles.")
  add("R006", "RESPONSE_UNSUPPORTED_TYPE", "error", "Response must be numeric, logical, or a two-level factor/character.")
  add("R007", "TIME_CONT_NOT_NUMERIC",   "error",   "Continuous time must be numeric.")
  add("R008", "TIME_CAT_ONE_LEVEL",      "error",   "Categorical time has fewer than two levels.")
  add("R009", "TIME_CAT_MANY_LEVELS",    "warning", "Categorical time has many levels; unstructured covariance may be infeasible.")
  add("R010", "FEW_SUBJECTS",            "warning", "Fewer than 10 subjects; covariance estimates will be unstable.")
  add("R011", "TOO_FEW_SUBJECTS",        "error",   "Fewer than 2 subjects.")
  add("R012", "TIME_CONT_FEW_DISTINCT",  "note",    "Continuous time has few distinct values; a visit factor (time_cat) may be more natural.")
  add("R013", "NON_FINITE_TIME_CONT",     "error",   "Continuous time contains infinite values.")
  # data checks given roles
  add("C001", "DUPLICATE_SUBJECT_TIME",  "error",   "More than one row per subject and time point.")
  add("C002", "MISSING_KEY_VALUE",       "error",   "Missing subject or time value.")
  add("C003", "NON_FINITE_RESPONSE",     "error",   "Response contains infinite values.")
  add("C004", "MISSING_RESPONSE_VALUES", "note",    "Response has missing values.")
  add("C005", "SINGLETON_SUBJECTS",      "warning", "Subjects with at most one observed response.")
  add("C006", "UNEQUAL_SPACING",         "note",    "Observation times are not equally spaced.")
  add("C007", "INTERMITTENT_MISSING",    "note",    "Subjects with gaps between observed visits (non-monotone missingness).")
  add("C008", "ROLE_NOT_CONSTANT_WITHIN_SUBJECT", "warning", "Variable assigned a subject-level role varies within subject.")
  add("C009", "UNBALANCED",              "note",    "Subjects do not share the same set of observed visits.")
  add("C010", "SPARSE_TIME_LEVEL",       "warning", "Time level with fewer than 5 observed responses.")
  do.call(rbind, lapply(rows, as.data.frame, stringsAsFactors = FALSE))
}

.severity_levels <- c("error", "warning", "note")

.empty_issues <- function() {
  structure(
    data.frame(code = character(), name = character(), severity = character(),
               where = character(), n = integer(), message = character(),
               stringsAsFactors = FALSE),
    class = c("lmm_issues", "data.frame"))
}

# Build one issue row; `code` must exist in the catalogue.
.new_issue <- function(code, where = NA_character_, n = NA_integer_, detail = NULL) {
  cat_ <- .issue_catalog()
  i <- match(code, cat_$code)
  if (is.na(i)) .abort(paste0("Unknown issue code: ", code), "lmmlab_internal_error")
  msg <- cat_$text[i]
  if (!is.null(detail) && nzchar(detail)) msg <- paste0(msg, " ", detail)
  data.frame(code = code, name = cat_$name[i], severity = cat_$severity[i],
             where = as.character(where), n = as.integer(n), message = msg,
             stringsAsFactors = FALSE)
}

# Combine issue rows; deterministic order: severity, code, where.
.bind_issues <- function(...) {
  parts <- Filter(function(z) !is.null(z) && nrow(z) > 0L, list(...))
  if (!length(parts)) return(.empty_issues())
  out <- do.call(rbind, lapply(parts, as.data.frame, stringsAsFactors = FALSE))
  o <- order(match(out$severity, .severity_levels), out$code,
             ifelse(is.na(out$where), "", out$where), method = "radix")
  out <- out[o, , drop = FALSE]
  rownames(out) <- NULL
  structure(out, class = c("lmm_issues", "data.frame"))
}

#' Does an issue table contain errors?
#' @param x An `lmm_issues` object or an `lmm_study`.
#' @return Logical scalar.
#' @export
lmm_has_errors <- function(x) {
  if (inherits(x, "lmm_study")) x <- x$issues
  any(x$severity == "error")
}

#' @export
format.lmm_issues <- function(x, ...) {
  if (!nrow(x)) return("No issues found.")
  tag <- c(error = "ERROR", warning = "WARN ", note = "note ")[x$severity]
  loc <- ifelse(is.na(x$where), "", paste0(" [", x$where, "]"))
  paste0(tag, " ", x$code, " ", x$name, loc, ": ", x$message)
}

#' @export
print.lmm_issues <- function(x, ...) {
  cat(format(x), sep = "\n")
  invisible(x)
}
