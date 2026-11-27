# lmm_study: data + roles + profile + issues -----------------------------------------

.build_study <- function(dobj, roles) {
  role_issues <- .check_roles(dobj, roles)
  all_blocking <- any(c(dobj$issues$code, role_issues$code) %in% .blocking_codes)
  prof <- NULL
  chk <- .empty_issues()
  if (!all_blocking) {
    res <- .check_given_roles(dobj$data, roles)
    prof <- res$profile
    chk <- res$issues
  }
  rt <- NULL
  if (!is.na(roles$response) && roles$response %in% names(dobj$data)) {
    rt <- lmm_response_type(dobj$data[[roles$response]])
  }
  structure(
    list(data_obj = dobj, roles = roles, profile = prof, response_type = rt,
         issues = .bind_issues(dobj$issues, role_issues, chk)),
    class = "lmm_study")
}

#' Issues of a study
#' @param x An `lmm_study`.
#' @return An `lmm_issues` table.
#' @export
lmm_issues <- function(x) {
  if (!inherits(x, "lmm_study")) .abort("`x` must be an lmm_study.", "lmmlab_bad_arg")
  x$issues
}

#' @export
print.lmm_study <- function(x, ...) {
  d <- x$data_obj
  cat("<lmm_study> ", d$name, ": ", d$n_row, " rows x ", d$n_col, " columns\n", sep = "")
  print(x$roles)
  p <- x$profile
  if (!is.null(p)) {
    cat(sprintf("\nsubjects: %d | observed responses: %d | obs/subject: %s\n",
                p$n_subjects, p$n_obs,
                paste(names(p$obs_per_subject), format(p$obs_per_subject), collapse = ", ")))
    if (!is.null(p$n_per_level)) {
      cat("per level: ", paste(names(p$n_per_level), p$n_per_level, sep = "=", collapse = "  "), "\n", sep = "")
      cat("subject classes: ", paste(names(p$subject_classes), p$subject_classes, sep = "=", collapse = "  "), "\n", sep = "")
    }
    if (!is.na(p$equal_spacing)) cat("equal spacing: ", p$equal_spacing, "\n", sep = "")
  }
  if (!is.null(x$response_type)) {
    cat("response: ", x$response_type$type, " -> ",
        paste(x$response_type$family_candidates, collapse = " / "),
        if (x$response_type$needs_user_choice) "  (user choice needed)" else "", "\n", sep = "")
  }
  cat("\n"); print(x$issues)
  invisible(x)
}
