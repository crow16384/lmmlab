#' Prepare the difference between actual and planned visit time
#'
#' Adds actual minus planned time to a copy of the input and summarizes observed
#' variation within each visit. The times must have the same origin and units.
#' A deviation of zero represents an assessment at its planned time.
#'
#' A visit with fewer than two distinct observed deviations provides no
#' within-visit variation for estimating a slope. Variation is a prerequisite,
#' and the rank of the full model still depends on the other predictors.
#' The summary excludes rows with a missing visit label. Missing times produce
#' missing deviations and are counted in `n_missing` for their visit.
#'
#' @param data Longitudinal data frame.
#' @param actual,planned Names of the numeric actual and planned time columns.
#' @param visit Name of the scheduled visit column.
#' @param name Name for the new column. It must not already exist.
#' @return A list with `data` (the data with the new column) and `by_visit` (a
#'   data frame with counts, range and a flag for within-visit variation).
#' @export
lmm_time_deviation <- function(data, actual, planned, visit, name = "TIMEDEV") {
  if (!is.data.frame(data) || anyDuplicated(names(data))) {
    .abort("`data` must be a data frame with unique column names.", "lmmlab_bad_arg")
  }
  cols <- list(actual = actual, planned = planned, visit = visit, name = name)
  for (arg in names(cols)) {
    val <- cols[[arg]]
    if (!is.character(val) || length(val) != 1L || is.na(val) || !nzchar(val)) {
      .abort(paste0("`", arg, "` must be one nonempty column name."), "lmmlab_bad_arg")
    }
  }
  if (!all(c(actual, planned, visit) %in% names(data)) || name %in% names(data)) {
    .abort("The time and visit columns must exist and the new column must be unique.", "lmmlab_bad_arg")
  }
  for (column in c(actual, planned)) {
    x <- data[[column]]
    if (!is.numeric(x) || !is.null(dim(x)) || any(is.infinite(x))) {
      .abort("Actual and planned times must be numeric vectors without infinite values.", "lmmlab_bad_arg")
    }
  }
  v <- data[[visit]]
  if (!is.atomic(v) || !is.null(dim(v))) {
    .abort("The visit column must be a vector of visit labels.", "lmmlab_bad_arg")
  }
  delta <- as.double(data[[actual]]) - as.double(data[[planned]])
  if (any(is.infinite(delta))) .abort("The time difference is not finite.", "lmmlab_bad_arg")
  data[[name]] <- delta
  by <- split(delta, factor(v), drop = TRUE)
  observed <- lapply(by, function(x) x[!is.na(x)])
  n <- lengths(observed)
  distinct <- lengths(lapply(observed, unique))
  limits <- function(fun) vapply(observed, function(x) if (length(x)) fun(x) else NA_real_, numeric(1L))
  by_visit <- data.frame(visit = as.character(names(by)), n = n, n_missing = lengths(by) - n,
                         n_distinct = distinct, min = limits(min), max = limits(max),
                         varies = distinct > 1L, row.names = NULL)
  list(data = data, by_visit = by_visit)
}
