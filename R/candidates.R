# Candidates, plan and fit-all ----------------------------------------------------------------

.cand_id <- function(i) sprintf("c%03d", i)
.job_id <- function(i) sprintf("j%03d", i)

# Implemented engines that can fit a spec, in the package's engine order.
.fit_engines <- function(spec) {
  intersect(.implemented_engines, spec$engines$engine[spec$engines$status != "unsupported"])
}

#' Candidate model grid
#'
#' Builds the grid of covariance structures to compare for one study, with the mean model, family
#' and estimation fixed by `...` (the arguments of [lmm_spec()] other than `design`, `resid`,
#' `ranef`). Every grid cell is built with `lmm_spec()` itself, so a cell the validator rejects
#' (for example a structure that needs a visit factor, or more visits than the data has) is
#' listed as excluded with the validator's own message; nothing is dropped silently.
#'
#' Structures that assume equally spaced visits are excluded when the observed times are unequally
#' spaced; `include` puts them back. `exclude` removes structures by the user's choice and needs a
#' reason for each.
#'
#' @param study An `lmm_study`.
#' @param ... Further arguments of [lmm_spec()] (not `design`, `resid`, `ranef`).
#'   A named character vector in `correlation_time` maps spatial residual IDs to
#'   numeric columns (for example `c(SP_EXP = "ADY")`). Unlisted candidates
#'   use the regular defaults. An unnamed argument follows [lmm_spec()] and
#'   applies to every candidate. Use a common analysis cohort for comparisons
#'   when the mapped time columns have missing values.
#' @param space Which designs to build: any of `"marginal"` (residual structures), `"ranef"`
#'   (random-effect structures), `"mixed"` (both). Default: `c("marginal", "ranef")` for Gaussian
#'   responses, `"ranef"` otherwise.
#' @param resid,ranef Structure ids to use (default: every id of the registry).
#' @param include Structure ids to keep although the data is unequally spaced.
#' @param exclude Named character vector, `c(AR1 = "reason")`: structures to leave out.
#' @return An `lmm_candidates` (`$table`, `$specs`).
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
#' cands <- lmm_candidates(study, space = "marginal")
#' cands
#' plan <- lmm_plan(cands, engines = "nlme")
#' plan
#' @export
lmm_candidates <- function(study, ..., space = NULL, resid = NULL, ranef = NULL,
                           include = NULL, exclude = NULL) {
  if (!inherits(study, "lmm_study")) .spec_abort("`study` must be an lmm_study (see lmm_roles()).", "study")
  dots <- list(...)
  if (any(c("design", "resid", "ranef") %in% names(dots))) {
    .abort("`design`, `resid` and `ranef` are chosen by the grid; use `space`, `resid` and `ranef` of lmm_candidates().", "lmmlab_bad_arg")
  }
  time_map <- dots$correlation_time
  if (!is.null(names(time_map))) {
    cl <- lmm_cov_list()
    spatial <- cl$id[cl$requires == "time_coordinate"]
    if (!is.character(time_map) || anyNA(names(time_map)) ||
        anyDuplicated(names(time_map)) || !all(names(time_map) %in% spatial)) {
      .abort("A correlation_time map must be a character vector named by unique spatial residual IDs.",
             "lmmlab_bad_arg")
    }
    for (column in time_map) {
      .check_time_column(column, study$data_obj$data, "correlation_time")
    }
    dots$correlation_time <- NULL
  } else time_map <- NULL
  # The default design used to infer family and estimation need not have the requested G/R components.
  common <- dots
  common[c("random_time", "correlation_time", "variance_by")] <- NULL
  base <- do.call(lmm_spec, c(list(study), common))
  gauss <- base$family == "gaussian"
  if (is.null(space)) space <- if (gauss) c("marginal", "ranef") else "ranef"
  if (!all(space %in% c("marginal", "ranef", "mixed"))) .abort("`space` must be from marginal, ranef, mixed.", "lmmlab_bad_arg")
  if (!gauss && any(space != "ranef")) {
    .abort(paste0("Family ", base$family, " supports the space \"ranef\" only."), "lmmlab_bad_arg")
  }
  r_ids <- if (is.null(resid)) lmm_cov_list()$id else resid
  g_ids <- if (is.null(ranef)) .ranef_tbl()$id else ranef
  if (!all(r_ids %in% lmm_cov_list()$id)) .abort("Unknown `resid` id.", "lmmlab_bad_arg")
  if (!all(g_ids %in% .ranef_tbl()$id)) .abort("Unknown `ranef` id.", "lmmlab_bad_arg")
  if (!is.null(exclude)) {
    if (!is.character(exclude) || is.null(names(exclude)) || any(!nzchar(names(exclude))) ||
        any(is.na(exclude) | !nzchar(trimws(exclude)))) {
      .abort("`exclude` must be a named character vector id = reason; every exclusion needs a reason.", "lmmlab_bad_arg")
    }
  }
  grid <- list()
  if ("marginal" %in% space) grid <- c(grid, lapply(r_ids, function(r) list(design = "marginal", resid = r, ranef = NA_character_)))
  if ("ranef" %in% space) grid <- c(grid, lapply(g_ids, function(g) list(design = "ranef", resid = NA_character_, ranef = g)))
  if ("mixed" %in% space) {
    for (g in g_ids) for (r in r_ids) grid <- c(grid, list(list(design = "mixed", resid = r, ranef = g)))
  }
  rows <- list(); specs <- list()
  for (i in seq_along(grid)) {
    cell <- grid[[i]]; id <- .cand_id(i); reason <- NA_character_; sp <- NULL
    args <- list(design = cell$design)
    if (!is.na(cell$resid)) args$resid <- cell$resid
    if (!is.na(cell$ranef)) args$ranef <- cell$ranef
    if (cell$resid %in% names(time_map)) args$correlation_time <- unname(time_map[[cell$resid]])
    sp <- tryCatch(do.call(lmm_spec, c(list(study), dots, args)), error = function(e) e)
    ids <- stats::na.omit(c(cell$resid, cell$ranef))
    if (inherits(sp, "error")) { reason <- conditionMessage(sp); sp <- NULL }
    else if (any(ids %in% names(exclude))) {
      k <- ids[ids %in% names(exclude)][1L]; reason <- paste0("excluded by the user: ", exclude[[k]]); sp <- NULL
    } else if (any(grepl("equally spaced", sp$notes)) && !any(ids %in% include)) {
      reason <- "assumes equally spaced visits but the observed times are unequally spaced (use include = to keep it)"; sp <- NULL
    } else if (!length(.fit_engines(sp))) {
      reason <- paste0("no implemented engine supports it: ",
                       paste(sp$engines$note[sp$engines$status == "unsupported"], collapse = "; ")); sp <- NULL
    }
    kept <- !is.null(sp)
    rows[[i]] <- data.frame(cand = id, design = cell$design, resid = cell$resid, ranef = cell$ranef,
                            status = if (kept) "kept" else "excluded", reason = reason,
                            engines = if (kept) paste(.fit_engines(sp), collapse = ",") else NA_character_,
                            spec_hash = if (kept) sp$hash else NA_character_, stringsAsFactors = FALSE)
    if (kept) specs[[id]] <- sp
  }
  tab <- do.call(rbind, rows); rownames(tab) <- NULL
  structure(list(table = tab, specs = specs, study_hash = study$data_obj$hash, family = base$family,
                 estimation = base$estimation), class = "lmm_candidates")
}

#' @export
print.lmm_candidates <- function(x, ...) {
  t <- x$table; k <- t[t$status == "kept", , drop = FALSE]; ex <- t[t$status == "excluded", , drop = FALSE]
  cat(sprintf("<lmm_candidates> %s, %s: %d kept, %d excluded\n", x$family, x$estimation, nrow(k), nrow(ex)))
  lab <- function(d) ifelse(is.na(d$resid), d$ranef, ifelse(is.na(d$ranef), d$resid, paste(d$ranef, "+", d$resid)))
  if (nrow(k)) cat(sprintf("  %-5s %-9s %-22s %s\n", k$cand, k$design, lab(k), k$engines), sep = "")
  if (nrow(ex)) {
    cat("excluded:\n")
    cat(sprintf("  %-5s %-9s %-22s %s\n", ex$cand, ex$design, lab(ex), substr(gsub("\n", " ", ex$reason), 1, 90)), sep = "")
  }
  invisible(x)
}

#' Fitting plan: which fits will run
#'
#' Expands the kept candidates into jobs (candidate x engine) and reports their number before
#' anything is fitted. By default each candidate uses the engine `lmm_fit()` would choose; pass
#' `engines` to fit every candidate with each of the given engines that supports it (a requested
#' engine that cannot fit a candidate is listed as skipped with the registry's reason). Each job
#' may take up to `rungs` attempts of the optimizer ladder. The elapsed time of every fit is
#' recorded by [lmm_fit_all()]; it is not guessed beforehand because it depends on the data.
#'
#' @param cands An `lmm_candidates`.
#' @param engines Engines to use, or `NULL` for the default engine of each candidate.
#' @param max_fits Upper cap on the number of jobs; a larger plan is refused until the cap is raised.
#' @return An `lmm_plan` (`$jobs`, counts).
#' @export
lmm_plan <- function(cands, engines = NULL, max_fits = 200L) {
  if (!inherits(cands, "lmm_candidates")) .abort("`cands` must be an lmm_candidates.", "lmmlab_bad_arg")
  if (!is.null(engines) && (!is.character(engines) || !all(engines %in% .implemented_engines))) {
    .abort(paste0("`engines` must be from: ", paste(.implemented_engines, collapse = ", "), "."), "lmmlab_bad_arg")
  }
  rows <- list(); n <- 0L
  for (id in names(cands$specs)) {
    sp <- cands$specs[[id]]; sup <- .fit_engines(sp)
    want <- if (is.null(engines)) sup[1L] else engines
    for (e in want) {
      n <- n + 1L
      ok <- e %in% sup
      note <- if (ok) NA_character_ else {
        nt <- sp$engines$note[sp$engines$engine == e]
        paste0("engine ", e, " cannot fit this candidate", if (nzchar(nt)) paste0(": ", nt) else "")
      }
      rows[[n]] <- data.frame(job = .job_id(n), cand = id, engine = e, status = if (ok) "planned" else "skipped",
                              rungs = if (ok) nrow(.ladder_rungs(sp, e)) else NA_integer_, reason = note,
                              stringsAsFactors = FALSE)
    }
  }
  jobs <- if (n) do.call(rbind, rows) else data.frame(job = character(), cand = character(), engine = character(),
                                                       status = character(), rungs = integer(), reason = character())
  rownames(jobs) <- NULL
  pl <- jobs[jobs$status == "planned", , drop = FALSE]
  if (nrow(pl) > max_fits) {
    .abort(sprintf("The plan has %d fits, above the cap of %d. Narrow the candidates or raise `max_fits`.", nrow(pl), max_fits),
           "lmmlab_plan_cap")
  }
  structure(list(jobs = jobs, cands = cands, n_fits = nrow(pl), n_attempts_max = sum(pl$rungs), max_fits = max_fits),
            class = "lmm_plan")
}

#' @export
print.lmm_plan <- function(x, ...) {
  sk <- x$jobs[x$jobs$status == "skipped", , drop = FALSE]
  cat(sprintf("<lmm_plan> %d fits (%d skipped); up to %d optimizer attempts in total; cap %d\n",
              x$n_fits, nrow(sk), x$n_attempts_max, x$max_fits))
  by <- table(x$jobs$engine[x$jobs$status == "planned"])
  if (length(by)) cat("  by engine: ", paste(names(by), by, sep = " = ", collapse = ", "), "\n", sep = "")
  if (nrow(sk)) cat(sprintf("  skipped %s %s: %s\n", sk$job, sk$cand, substr(sk$reason, 1, 80)), sep = "")
  cat("  elapsed time per fit is recorded by lmm_fit_all()\n")
  invisible(x)
}

.fit_row <- function(job, f, spec) {
  ic <- f$ic
  data.frame(job = job$job, cand = job$cand, engine = f$engine, design = spec$design,
             resid = if (is.null(spec$resid)) NA_character_ else spec$resid,
             ranef = if (is.null(spec$ranef)) NA_character_ else spec$ranef,
             family = spec$family, estimation = spec$estimation, status = f$status,
             rung = if (is.null(f$rung)) 1L else f$rung,
             n_attempts = if (is.null(f$attempts)) 1L else nrow(f$attempts),
             logLik = if (is.null(f$logLik)) NA_real_ else f$logLik,
             AIC = if (is.null(ic)) NA_real_ else unname(ic["AIC"]),
             AICc = if (is.null(ic)) NA_real_ else unname(ic["AICc"]),
             BIC = if (is.null(ic)) NA_real_ else unname(ic["BIC"]),
             npar_fixed = if (is.null(f$npar_fixed)) NA_integer_ else as.integer(f$npar_fixed),
             npar_cov = if (is.null(f$npar_cov)) NA_integer_ else as.integer(f$npar_cov),
             spec_hash = spec$hash, stringsAsFactors = FALSE)
}

#' Fit every job of a plan
#'
#' Runs [lmm_fit_ladder()] for each planned job in plan order, one after another, each fit
#' independent of the others. The result table is sorted by job and contains no timings, so two runs
#' on the same data give an identical table; elapsed seconds are kept separately (`$seconds`).
#'
#' @param plan An `lmm_plan`.
#' @param study The `lmm_study` the candidates were built from.
#' @param progress Optional function called after each fit with the completed job row,
#'   its fit, the number completed and the total number of planned fits. It does not
#'   affect the result table or the saved analysis.
#' @return An `lmm_fit_set`: `$table`, `$fits` (named by job), `$seconds`, `$plan`.
#' @examples
#' \donttest{
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
#' plan <- lmm_plan(lmm_candidates(study, space = "marginal"), engines = "nlme")
#' set <- lmm_fit_all(plan, study)
#' lmm_fit_table(set)[, c("job", "resid", "status", "logLik", "BIC")]
#' cmp <- lmm_compare(set)
#' cmp
#' sel <- lmm_select(cmp)
#' sel
#' }
#' @export
lmm_fit_all <- function(plan, study, progress = NULL) {
  if (!inherits(plan, "lmm_plan")) .abort("`plan` must be an lmm_plan.", "lmmlab_bad_arg")
  if (!inherits(study, "lmm_study")) .spec_abort("`study` must be an lmm_study.", "study")
  if (!is.null(progress) && !is.function(progress)) .abort("`progress` must be a function or NULL.", "lmmlab_bad_arg")
  if (!identical(plan$cands$study_hash, study$data_obj$hash)) {
    .abort("The candidates were built from different data than `study` (hash mismatch).", c("lmmlab_hash_mismatch", "lmmlab_bad_spec"))
  }
  jobs <- plan$jobs[plan$jobs$status == "planned", , drop = FALSE]
  fits <- list(); secs <- numeric(); rows <- list()
  for (i in seq_len(nrow(jobs))) {
    j <- jobs[i, ]; sp <- plan$cands$specs[[j$cand]]
    t0 <- proc.time()[["elapsed"]]
    f <- lmm_fit_ladder(sp, study, j$engine)
    secs[j$job] <- proc.time()[["elapsed"]] - t0
    fits[[j$job]] <- f
    rows[[i]] <- .fit_row(j, f, sp)
    if (!is.null(progress)) progress(j, f, i, nrow(jobs))
  }
  tab <- if (length(rows)) do.call(rbind, rows) else NULL
  if (!is.null(tab)) rownames(tab) <- NULL
  structure(list(table = tab, fits = fits, seconds = secs, plan = plan), class = "lmm_fit_set")
}

#' Result table and single fits of a fit set
#'
#' @param set An `lmm_fit_set`.
#' @param job A job id such as `"j001"`.
#' @return `lmm_fit_table()`: the data frame; `lmm_get_fit()`: the `lmm_fit`.
#' @export
lmm_fit_table <- function(set) {
  if (!inherits(set, "lmm_fit_set")) .abort("`set` must be an lmm_fit_set.", "lmmlab_bad_arg")
  set$table
}

#' @rdname lmm_fit_table
#' @export
lmm_get_fit <- function(set, job) {
  if (!inherits(set, "lmm_fit_set")) .abort("`set` must be an lmm_fit_set.", "lmmlab_bad_arg")
  if (!is.character(job) || length(job) != 1L || !job %in% names(set$fits)) {
    .abort(paste0("Unknown job. Known: ", paste(names(set$fits), collapse = ", "), "."), "lmmlab_bad_arg")
  }
  set$fits[[job]]
}

#' @export
print.lmm_fit_set <- function(x, ...) {
  t <- x$table
  cat(sprintf("<lmm_fit_set> %d fits: %s\n", nrow(t), paste(names(table(t$status)), table(t$status), sep = " = ", collapse = ", ")))
  lab <- ifelse(is.na(t$resid), t$ranef, ifelse(is.na(t$ranef), t$resid, paste(t$ranef, "+", t$resid)))
  cat(sprintf("  %-5s %-8s %-22s %-13s %2s %11s %10s\n", "job", "engine", "structure", "status", "r", "logLik", "BIC"))
  cat(sprintf("  %-5s %-8s %-22s %-13s %2d %11.3f %10.3f\n", t$job, t$engine, lab, t$status, t$rung, t$logLik, t$BIC), sep = "")
  cat("  information criteria are comparable only within one engine, family and estimation method\n")
  invisible(x)
}
