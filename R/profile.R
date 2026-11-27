# Role-dependent data checks and longitudinal profile ----------------------------

.visit_frame <- function(d, roles) {
  subj <- as.character(d[[roles$subject]])
  tcat <- if (!is.na(roles$time_cat)) d[[roles$time_cat]] else NULL
  tcont <- if (!is.na(roles$time_cont)) d[[roles$time_cont]] else NULL
  tkey <- if (!is.null(tcat)) as.character(tcat) else formatC(tcont, digits = 15, format = "g", width = 1L)
  tkey[is.na(if (!is.null(tcat)) tcat else tcont)] <- NA_character_
  levels_ <- NULL
  if (!is.null(tcat)) {
    levels_ <- if (is.factor(tcat)) levels(tcat) else .sorted_unique(tcat)
    lab <- as.character(tcat)
  } else {
    u <- .sorted_unique(tcont)
    if (length(u) <= 30L) levels_ <- formatC(u, digits = 15, format = "g", width = 1L)
    lab <- tkey
  }
  list(subj = subj, tkey = tkey, tcont = tcont, levels = levels_, label = lab)
}

# Returns list(issues, profile). Assumes roles are valid (no blocking errors).
.check_given_roles <- function(d, roles) {
  out <- list()
  push <- function(z) out[[length(out) + 1L]] <<- z
  vf <- .visit_frame(d, roles)
  y <- d[[roles$response]]
  key_ok <- !is.na(vf$subj) & !is.na(vf$tkey)
  n_key_missing <- sum(!key_ok)
  if (n_key_missing > 0L) push(.new_issue("C002", n = n_key_missing,
                                          detail = paste0("(", n_key_missing, " rows).")))
  keyc <- paste(vf$subj, vf$tkey, sep = "\r")
  dup <- key_ok & duplicated(ifelse(key_ok, keyc, NA_character_))
  if (any(dup)) push(.new_issue("C001", n = sum(dup),
                                detail = paste0("(", sum(dup), " surplus rows).")))
  if (is.numeric(y) && any(is.infinite(y))) {
    push(.new_issue("C003", where = roles$response, n = sum(is.infinite(y))))
  }
  n_na <- sum(is.na(y))
  if (n_na > 0L) {
    push(.new_issue("C004", where = roles$response, n = n_na,
                    detail = sprintf("(%d of %d, %.1f%%).", n_na, length(y), 100 * n_na / length(y))))
  }
  obs <- key_ok & !is.na(y)
  subjects <- .sorted_unique(vf$subj)
  nobs_subj <- tabulate(match(vf$subj[obs], subjects), nbins = length(subjects))
  n_single <- sum(nobs_subj <= 1L)
  if (n_single > 0L) push(.new_issue("C005", n = n_single,
                                     detail = paste0("(", n_single, " subjects).")))
  # spacing on the global grid of observed continuous times
  equal_spacing <- NA
  grid <- NULL
  if (!is.null(vf$tcont)) {
    grid <- sort(unique(vf$tcont[obs]))
    if (length(grid) >= 3L) {
      dg <- diff(grid)
      equal_spacing <- (max(dg) - min(dg)) <= 1e-8 * max(1, max(abs(dg)))
      if (!equal_spacing) push(.new_issue("C006", where = roles$time_cont))
    }
  }
  # visit patterns
  patterns <- NULL; class_counts <- NULL; n_per_level <- NULL
  if (!is.null(vf$levels)) {
    lev <- vf$levels
    mat <- matrix(FALSE, nrow = length(subjects), ncol = length(lev))
    idx <- cbind(match(vf$subj[obs], subjects), match(vf$label[obs], lev))
    idx <- idx[stats::complete.cases(idx), , drop = FALSE]
    mat[idx] <- TRUE
    cls <- vapply(seq_len(nrow(mat)), function(i) {
      r <- mat[i, ]
      if (!any(r)) return("no_observations")
      f <- which(r)[1L]; l <- max(which(r))
      if (all(r)) "complete"
      else if (any(!r[f:l])) "intermittent"
      else if (f > 1L) "late_entry"
      else "monotone_dropout"
    }, character(1))
    pat <- vapply(seq_len(nrow(mat)), function(i)
      paste(ifelse(mat[i, ], "X", "."), collapse = ""), character(1))
    pt <- table(pat)
    patterns <- data.frame(pattern = names(pt), n = as.integer(pt), stringsAsFactors = FALSE)
    patterns <- patterns[order(-patterns$n, patterns$pattern, method = "radix"), , drop = FALSE]
    rownames(patterns) <- NULL
    class_counts <- table(factor(cls, levels = c("complete", "monotone_dropout", "late_entry",
                                                 "intermittent", "no_observations")))
    class_counts <- stats::setNames(as.integer(class_counts), names(class_counts))
    n_per_level <- stats::setNames(as.integer(colSums(mat)), lev)
    nint <- class_counts[["intermittent"]]
    if (nint > 0L) push(.new_issue("C007", n = nint, detail = paste0("(", nint, " subjects).")))
    if (sum(!grepl("^\\.*$", patterns$pattern)) > 1L) push(.new_issue("C009"))
    cnt_obs <- as.integer(table(factor(vf$label[obs], levels = lev)))
    for (k in which(cnt_obs < 5L)) {
      push(.new_issue("C010", where = lev[k], n = cnt_obs[k],
                      detail = paste0("(level ", lev[k], ": ", cnt_obs[k], " obs).")))
    }
  }
  # subject-level roles must be constant within subject
  for (slot in c("group", "baseline", "cluster_outer")) {
    v <- roles[[slot]]
    if (is.na(v)) next
    varying <- vapply(split(d[[v]], vf$subj), function(z) length(unique(z[!is.na(z)])) > 1L, logical(1))
    if (any(varying)) push(.new_issue("C008", where = v, n = sum(varying),
                                      detail = paste0("(role ", slot, "; ", sum(varying), " subjects).")))
  }
  profile <- list(
    n_rows = nrow(d), n_obs = sum(obs), n_subjects = length(subjects),
    obs_per_subject = c(min = min(nobs_subj), median = stats::median(nobs_subj), max = max(nobs_subj)),
    time_levels = vf$levels, n_per_level = n_per_level,
    pattern_table = patterns, subject_classes = class_counts,
    time_grid = grid, equal_spacing = equal_spacing,
    n_response_na = n_na)
  list(issues = do.call(.bind_issues, out), profile = profile)
}
