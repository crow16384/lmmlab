# Design checks on the planned rows -------------------------------------------------------------

.app_expected_covariance <- function(spec, data, rows) {
  group <- spec$time$variance_by
  if (is.null(group)) return(.expected_npar_cov(spec))
  if (!length(rows)) return(NA_integer_)
  .expected_npar_cov(spec, list(variance_group = data[rows, group]))
}

.app_visit_support <- function(data, spec, rows, groups, pairs) {
  visit <- spec$time$cat_var
  group <- spec$roles$group
  visits <- as.character(spec$time$levels)
  d <- data[rows, , drop = FALSE]
  participants <- as.character(d[[spec$roles$subject]])
  labels <- as.character(d[[visit]])
  by_visit <- lapply(split(participants, factor(labels, levels = visits)), unique)
  by_group <- if (is.na(group)) lengths(by_visit) else {
    cells <- unique(data.frame(group = d[[group]], visit = labels, participant = participants))
    as.integer(table(factor(cells$visit, levels = visits), factor(cells$group, levels = groups)))
  }
  by_pair <- vapply(seq_len(nrow(pairs)), function(i) {
    length(intersect(by_visit[[pairs$Visit[i]]], by_visit[[pairs[["Paired visit"]][i]]]))
  }, 0L)
  list(cells = by_group, pairs = by_pair, visits = visits[lengths(by_visit) > 0L])
}

.app_spatial_support <- function(d, spec) {
  time <- .correlation_time_var(spec)
  by_subject <- split(d[[time]], d[[spec$roles$subject]])
  coordinates <- lapply(by_subject, function(x) sort(unique(x[is.finite(x)])))
  repeats <- lengths(coordinates) >= 2L
  distances <- if (any(repeats)) range(vapply(coordinates[repeats], function(x) min(diff(x)), 0.0),
                                       vapply(coordinates[repeats], function(x) max(x) - min(x), 0.0))
  duplicates <- sum(lengths(by_subject) - lengths(lapply(by_subject, unique)))
  .html_table(data.frame(
    "Spatial time" = time, "Participants with distinct time pairs" = sum(repeats),
    "Duplicate coordinates within participants (extra rows)" = duplicates,
    "Positive within-participant distances" = if (length(distances)) paste(format(distances), collapse = " to ") else "None",
    check.names = FALSE),
    highlight_zero = "Participants with distinct time pairs")
}

.app_plan_design <- function(plan, study, job, reference_visit) {
  j <- plan$jobs[match(job, plan$jobs$job), , drop = FALSE]
  own <- plan$eligible_rows[[job]]
  if (is.null(own) || is.na(j$n_obs)) {
    return(.alert("Design checks are unavailable because the planned rows could not be previewed.", "warning"))
  }
  rows <- plan$cohort_rows %||% own
  spec <- plan$cands$specs[[j$cand]]
  data <- study$data_obj$data
  d <- data[rows, , drop = FALSE]
  visits <- as.character(spec$time$levels)
  group <- spec$roles$group
  groups <- if (!is.na(group)) as.character(.sorted_unique(data[[group]]))
  visit_index <- !is.null(spec$resid) && lmm_cov(spec$resid)$requires == "visit_index"
  spatial <- !is.null(spec$resid) && lmm_cov(spec$resid)$requires == "time_coordinate"
  from <- character()
  to <- character()
  if (!is.na(spec$time$cat_var) && length(visits) > 1L) {
    if (!isTRUE(reference_visit %in% visits)) reference_visit <- visits[1L]
    to <- setdiff(visits, reference_visit)
    from <- rep(reference_visit, length(to))
  }
  pairs <- data.frame(Visit = from, "Paired visit" = to, check.names = FALSE)
  support <- NULL
  if (!is.na(spec$time$cat_var) && length(visits)) {
    cells <- if (is.null(groups)) data.frame(Visit = visits) else
      data.frame(Group = rep(groups, each = length(visits)), Visit = rep(visits, length(groups)))
    support <- .app_visit_support(data, spec, rows, groups, pairs)
    if (!is.null(plan$cohort_rows)) {
      before <- .app_visit_support(data, spec, own, groups, pairs)
      cells[["Own cohort"]] <- before$cells
      pairs[["Own cohort"]] <- before$pairs
    }
    cells[["Planned participants"]] <- support$cells
    pairs[["Planned participants"]] <- support$pairs
  } else {
    cells <- NULL
  }
  missing <- character()
  if (visit_index && length(support$visits) > 1L) {
    at <- match(support$visits, visits)
    missing <- setdiff(visits[seq.int(min(at), max(at))], support$visits)
  }
  issue <- tryCatch({
    if (!length(rows)) stop("No complete observations for the model.")
    if (.needs_fit_data_validation(spec)) {
      env <- list2env(list(data = data), parent = globalenv())
      eval(parse(text = .code_prelude(spec, j$engine, rows_only = TRUE)), env)
      .validate_fit_data(env$data[rows, , drop = FALSE], spec)
    }
    NULL
  }, error = conditionMessage)

  shiny::tagList(
    if (length(issue)) .alert(issue, "warning"),
    if (spec$design == "mixed") shiny::tags$p(
      "Check G/R sensitivity in Compare and select after fitting to assess how well the covariance components can be distinguished."),
    if (length(missing)) .alert(paste("Interior visits missing from the planned rows:", paste(missing, collapse = ", ")), "warning"),
    if (visit_index && .has_compressed_visit_grid(spec, j$engine, support$visits))
      shiny::tags$p("This engine may compress the visit grid. Fits with a compressed grid stay within their engine for comparison."),
    if (!is.null(cells)) shiny::tagList(
      shiny::tags$h4(class = "h6", if (is.null(groups)) "Participants by visit" else "Participants by group and visit"),
      .html_table(cells, highlight_zero = "Planned participants")),
    if (nrow(pairs)) shiny::tagList(
      shiny::tags$h4(class = "h6", "Participants observed at both visits"),
      .html_table(pairs, highlight_zero = "Planned participants")),
    if (is.null(cells)) shiny::tags$p("Visit counts are unavailable without a visit factor."),
    if (spatial) shiny::tagList(
      shiny::tags$h4(class = "h6", "Support for spatial correlation"),
      .app_spatial_support(d, spec)))
}
