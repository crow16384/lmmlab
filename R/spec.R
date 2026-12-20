# L3: model specification -----------------------------------------------------------
# A spec is a plain, hashable description of ONE model: response family, structure of the
# mean (fixed formula built from roles), G-side (random effects) and R-side (residual
# covariance) structure, estimation. Engines are not part of the spec: `lmm_code()` renders
# the same spec for every engine that can fit it.

.spec_schema <- 1L

.families_tbl <- function() {
  if (is.null(.registry_cache$fam)) .registry_cache$fam <- .read_registry_csv("families.csv")
  .registry_cache$fam
}
.ranef_tbl <- function() {
  if (is.null(.registry_cache$ranef)) .registry_cache$ranef <- .read_registry_csv("ranef.csv")
  .registry_cache$ranef
}
.ranef_engine_tbl <- function() {
  if (is.null(.registry_cache$ranef_eng)) .registry_cache$ranef_eng <- .read_registry_csv("ranef_engines.csv")
  .registry_cache$ranef_eng
}

# Back-tick non-syntactic names.
.bq <- function(x) ifelse(make.names(x) == x, x, paste0("`", x, "`"))
.q <- function(x) paste(deparse(x, width.cutoff = 500L, control = "digits17"), collapse = "")

#' Registered random-effect (G-side) structures
#' @return A data frame: id, name, whether a numeric time variable is needed, the structures
#'   that contain it as a special case, references.
#' @examples
#' lmm_ranef_list()[, c("id", "name", "npar")]
#' @export
lmm_ranef_list <- function() {
  r <- .ranef_tbl()
  r$needs_time <- as.logical(r$needs_time)
  r
}

#' Registered response families
#' @return A data frame: family, allowed links, default link, admissible response types and,
#'   per engine, the family call fragment (`-` = unsupported).
#' @examples
#' lmm_family_list()[, c("family", "default_link", "disp")]
#' @export
lmm_family_list <- function() .families_tbl()

# ---- helpers ------------------------------------------------------------------------

.spec_abort <- function(msg, sub = "general") {
  .abort(msg, c(paste0("lmmlab_spec_", sub), "lmmlab_bad_spec"))
}

.time_levels <- function(study) {
  tc <- study$roles$time_cat
  if (is.na(tc)) return(NULL)
  .sorted_unique(study$data_obj$data[[tc]])
}

.build_fixed <- function(roles, tvar, interaction, baseline_by_time) {
  rhs <- if (!is.na(roles$group)) {
    paste(.bq(roles$group), if (interaction) "*" else "+", .bq(tvar))
  } else .bq(tvar)
  if (!is.na(roles$baseline)) {
    rhs <- c(rhs, .bq(roles$baseline))
    if (baseline_by_time) rhs <- c(rhs, paste0(.bq(roles$baseline), ":", .bq(tvar)))
  }
  rhs <- c(rhs, .bq(roles$covariates))
  paste(.bq(roles$response), "~", paste(rhs, collapse = " + "))
}

.user_fixed <- function(fixed, roles, data_names, vis) {
  txt <- if (inherits(fixed, "formula")) paste(deparse(fixed, width.cutoff = 500L), collapse = " ") else as.character(fixed)
  if (length(txt) != 1L) .spec_abort("`fixed` must be one formula.", "fixed")
  if (grepl("|", txt, fixed = TRUE)) {
    .spec_abort("`fixed` must not contain random-effect terms (`|`); use `ranef`/`resid`.", "fixed")
  }
  f <- tryCatch(stats::as.formula(txt), error = function(e) NULL)
  if (is.null(f)) .spec_abort(paste0("`fixed` is not a valid formula: ", txt), "fixed")
  if (length(f) == 2L) f <- stats::as.formula(paste(.bq(roles$response), paste(deparse(f[[2L]], width.cutoff = 500L), collapse = " "), sep = " ~ "))
  lhs <- paste(deparse(f[[2L]], width.cutoff = 500L), collapse = "")
  if (!identical(lhs, .bq(roles$response))) {
    .spec_abort(paste0("Left side of `fixed` (", lhs, ") must be the response role (", roles$response, ")."), "fixed")
  }
  miss <- setdiff(all.vars(f[[3L]]), c(data_names, vis))
  if (length(miss)) .spec_abort(paste0("`fixed` uses variables not in the data: ", paste(miss, collapse = ", "), "."), "fixed")
  paste(deparse(f, width.cutoff = 500L), collapse = " ")
}

.mean_time <- function(roles, design, time) {
  has_cat <- !is.na(roles$time_cat)
  has_cont <- !is.na(roles$time_cont)
  if (is.null(time)) time <- if (design == "marginal" && has_cat) "cat" else if (has_cont) "cont" else "cat"
  if (!time %in% c("cat", "cont")) .spec_abort("`time` must be \"cat\" or \"cont\".", "time")
  if (time == "cat" && !has_cat) .spec_abort("time = \"cat\" needs a time_cat role (visit factor).", "time")
  if (time == "cont" && !has_cont) .spec_abort("time = \"cont\" needs a time_cont role (numeric time).", "time")
  time
}

.mean_formula <- function(roles, data_names, time, fixed = NULL, interaction = TRUE, baseline_by_time = FALSE,
                          random_time = NULL, correlation_time = NULL) {
  vis <- roles$time_cat
  if (!is.na(vis) && vis %in% c(roles$time_cont, random_time, correlation_time)) vis <- ".lmm_visit"
  tvar <- if (time == "cat") vis else roles$time_cont
  formula <- if (is.null(fixed)) .build_fixed(roles, tvar, interaction, baseline_by_time)
             else .user_fixed(fixed, roles, data_names, vis)
  list(formula = formula, visit = vis, source = if (is.null(fixed)) "built" else "user")
}

# Effective coordinate, also for specs serialized before the overrides were added.
.random_time_var <- function(spec) {
  if (is.null(spec$time$random_var)) spec$time$cont_var else spec$time$random_var
}

.correlation_time_var <- function(spec) {
  if (is.null(spec$time$correlation_var)) spec$time$cont_var else spec$time$correlation_var
}

.has_time_overrides <- function(spec) {
  any(c("random_var", "correlation_var", "variance_by") %in% names(spec$time))
}

.time_component_columns <- function(d) {
  numeric <- names(d)[vapply(d, function(x) is.numeric(x) && is.null(dim(x)) &&
                               !any(is.infinite(x)), logical(1))]
  groups <- names(d)[vapply(d, function(x) is.null(dim(x)) &&
                              (is.factor(x) || is.character(x) || is.logical(x)), logical(1))]
  list(random_time = numeric, correlation_time = numeric, variance_by = groups)
}

.check_time_column <- function(value, data, arg, numeric_only = TRUE) {
  if (is.null(value)) return(invisible(NULL))
  if (!is.character(value) || length(value) != 1L || is.na(value) || !value %in% names(data)) {
    .spec_abort(paste0("`", arg, "` must name one data column."), arg)
  }
  x <- data[[value]]
  if (numeric_only && (!is.numeric(x) || !is.null(dim(x)) || any(is.infinite(x)))) {
    .spec_abort(paste0("`", arg, "` must name a numeric column without infinite values."), arg)
  }
  if (!numeric_only && (!is.null(dim(x)) || !(is.factor(x) || is.character(x) || is.logical(x)))) {
    .spec_abort("`variance_by` must name a factor, character, or logical column.", arg)
  }
}

# Per-engine support of one specification: engine, status (native/emulated/unsupported), note.
.tmb_grouped_dispersion <- function(resid, variance_by) {
  identical(resid, "VC") && !is.null(variance_by)
}

.engine_support <- function(family, design, resid, ranef, variance_by = NULL) {
  engines <- c("mmrm", "nlme", "lme4", "glmmTMB")
  fam <- .families_tbl(); fr <- fam[fam$family == family, , drop = FALSE]
  rs <- if (!is.null(resid)) .registry()$engines
  re <- if (!is.null(ranef)) .ranef_engine_tbl()
  rows <- lapply(engines, function(e) {
    why <- character(); notes <- character(); emu <- FALSE
    fc <- fr[[e]]
    if (identical(fc, "-") || identical(fc, "")) {
      why <- c(why, switch(e,
        mmrm = "mmrm fits Gaussian marginal models only",
        nlme = "nlme is not used for non-Gaussian models (glmmPQL is quasi-likelihood; no valid logLik/AIC)",
        paste0("family ", family, " is not available in ", e)))
    }
    if (!is.null(resid)) {
      r <- rs[rs$id == resid & rs$engine == e, , drop = FALSE]
      if (r$status == "unsupported") why <- c(why, r$note)
      else { emu <- emu || r$status == "emulated"; if (nzchar(r$note)) notes <- c(notes, r$note) }
    }
    if (!is.null(ranef)) {
      g <- re[re$id == ranef & re$engine == e, , drop = FALSE]
      if (g$status == "unsupported") why <- c(why, g$note)
      else if (nzchar(g$note)) notes <- c(notes, g$note)
    }
    tmb_disp <- e == "glmmTMB" && .tmb_grouped_dispersion(resid, variance_by)
    if (!is.null(variance_by) && e != "nlme" && !tmb_disp) {
      why <- c(why, "Separate residual variance groups (variance_by) are supported by nlme and by glmmTMB with VC.")
    }
    if (design == "mixed" && e != "nlme" && !tmb_disp) {
      why <- c(why, "G+R (random effects plus residual structure) for this specification is implemented for nlme only")
    }
    data.frame(engine = e,
               status = if (length(why)) "unsupported" else if (emu) "emulated" else "native",
               note = paste(unique(c(why, notes)), collapse = "; "), stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

#' Model specification
#'
#' Builds one explicit, hashable description of a model from a study (data + roles). Nothing
#' is guessed silently: every default that was applied is recorded in `$defaults` and printed.
#'
#' Designs: `"marginal"` (no random effects; residual structure over visits; Gaussian),
#' `"ranef"` (random effects, independent residuals; Gaussian or GLMM), `"mixed"` (random
#' effects plus residual structure; Gaussian, see engine support below).
#'
#' @param study An `lmm_study` without blocking errors (see [lmm_roles()]).
#' @param family Response family, see [lmm_family_list()]. Default: the first candidate of the
#'   response type; an error when the type needs a user choice (counts).
#' @param design `"marginal"`, `"ranef"` or `"mixed"`. Default from `resid`/`ranef`; if both
#'   are `NULL`: Gaussian with a visit factor -> marginal + `UN`, otherwise `ranef` + `RI`.
#' @param resid Residual (R-side) structure id, see [lmm_cov_list()].
#' @param ranef Random-effect (G-side) structure id, see [lmm_ranef_list()].
#' @param time Time term in the mean model: `"cat"` (visit factor) or `"cont"` (numeric).
#'   Default: `"cat"` for marginal, else `"cont"` when a continuous time exists.
#' @param interaction Include group x time (default) or only the additive terms.
#' @param baseline_by_time Add baseline x time.
#' @param fixed Optional formula overriding the built mean model (response on the left or
#'   one-sided; no random-effect terms).
#' @param estimation `"REML"` (default for Gaussian) or `"ML"`; non-Gaussian is always `"ML"`.
#' @param df_method Degrees of freedom for tests, used by mmrm: `"Satterthwaite"` (default),
#'   `"Kenward-Roger"`, `"Residual"`, `"Between-Within"`; other engines use their own default.
#' @param link Link function; default per family, see [lmm_family_list()].
#' @param nagq Adaptive Gauss-Hermite points for lme4 GLMM with a single random intercept.
#' @param random_time Optional numeric column for the random slope (defaults to the
#'   continuous time role). Requires a random slope structure.
#' @param correlation_time Optional numeric column for a spatial residual correlation
#'   structure (defaults to the continuous time role).
#' @param variance_by Optional factor, character, or logical column for separate residual
#'   standard deviations in Gaussian models. nlme supports homogeneous residual
#'   structures such as `"VC"` or `"SP_EXP"`. glmmTMB supports `resid = "VC"`
#'   with or without random effects, using a log link for the residual standard deviation.
#'
#' With `time = "cat"`, a visit factor can define the mean while `random_time`
#' defines the slope and `correlation_time` defines distances in the residual
#' correlation. `variance_by` changes the residual scale, not the correlation
#' coordinate. For a fitted model, the marginal covariance is `Z G Z' + R`,
#' where `Z` uses the random slope time and `R = D C D` combines the within-subject
#' correlation matrix `C` and the grouped residual standard deviations in `D`.
#' @return An `lmm_spec`.
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
#' spec <- lmm_spec(study, resid = "SP_EXP")
#' spec
#' lmm_spec_engines(spec)
#' @export
lmm_spec <- function(study, family = NULL, design = NULL, resid = NULL, ranef = NULL,
                     time = NULL, interaction = TRUE, baseline_by_time = FALSE, fixed = NULL,
                     estimation = NULL, df_method = NULL, link = NULL, nagq = 1L,
                     random_time = NULL, correlation_time = NULL, variance_by = NULL) {
  if (!inherits(study, "lmm_study")) .spec_abort("`study` must be an lmm_study (see lmm_roles()).", "study")
  if (lmm_has_errors(study$issues)) {
    .spec_abort("The study has blocking errors; see lmm_issues(study).", "study")
  }
  roles <- study$roles; d <- study$data_obj$data; prof <- study$profile; rt <- study$response_type
  defaults <- character(); notes <- character()
  # ---- family and link --------------------------------------------------------------
  fam <- .families_tbl()
  if (is.null(family)) {
    if (isTRUE(rt$needs_user_choice) || !length(rt$family_candidates)) {
      .spec_abort(paste0("The response (", rt$type, ") needs an explicit `family`; candidates: ",
                         paste(rt$family_candidates, collapse = ", "), "."), "family")
    }
    family <- rt$family_candidates[1L]
    defaults <- c(defaults, paste0("family = ", family, " (response type ", rt$type, ")"))
  }
  if (!is.character(family) || length(family) != 1L || !family %in% fam$family) {
    .spec_abort(paste0("Unknown family. Available: ", paste(fam$family, collapse = ", "), "."), "family")
  }
  fr <- fam[fam$family == family, , drop = FALSE]
  if (!rt$type %in% strsplit(fr$types, ";", fixed = TRUE)[[1L]]) {
    .spec_abort(paste0("Family ", family, " does not fit a ", rt$type, " response (allowed: ",
                       gsub(";", ", ", fr$types), "). Suggested: ",
                       paste(rt$family_candidates, collapse = ", "), "."), "family")
  }
  links <- strsplit(fr$links, ";", fixed = TRUE)[[1L]]
  if (is.null(link)) link <- fr$default_link
  if (!link %in% links) .spec_abort(paste0("Link ", link, " is not available for ", family, " (", paste(links, collapse = ", "), ")."), "family")
  gaussian <- family == "gaussian"
  # ---- design, resid, ranef ---------------------------------------------------------
  rr_ids <- lmm_cov_list()$id; gg_ids <- .ranef_tbl()$id
  if (!is.null(resid) && (!is.character(resid) || length(resid) != 1L || !resid %in% rr_ids)) {
    .spec_abort(paste0("Unknown resid structure. See lmm_cov_list(): ", paste(rr_ids, collapse = ", "), "."), "resid")
  }
  if (!is.null(ranef) && (!is.character(ranef) || length(ranef) != 1L || !ranef %in% gg_ids)) {
    .spec_abort(paste0("Unknown ranef structure. See lmm_ranef_list(): ", paste(gg_ids, collapse = ", "), "."), "ranef")
  }
  if (is.null(design)) {
    design <- if (!is.null(resid) && !is.null(ranef)) "mixed"
              else if (!is.null(resid)) "marginal"
              else if (!is.null(ranef)) "ranef"
              else if (gaussian && !is.na(roles$time_cat)) "marginal"
              else "ranef"
    defaults <- c(defaults, paste0("design = ", design))
  }
  if (!design %in% c("marginal", "ranef", "mixed")) .spec_abort("`design` must be marginal, ranef or mixed.", "design")
  if (!gaussian && design != "ranef") {
    .spec_abort(paste0("Family ", family, " supports design = \"ranef\" only: R-side structures do not exist ",
                       "for non-Gaussian models; within-subject correlation is modelled on the G side."), "design")
  }
  if (design == "marginal") {
    if (!is.null(ranef)) .spec_abort("A marginal design has no random effects; use design = \"mixed\" or drop `ranef`.", "design")
    if (is.null(resid)) { resid <- "UN"; defaults <- c(defaults, "resid = UN") }
  } else if (design == "ranef") {
    if (!is.null(resid)) .spec_abort("design = \"ranef\" has independent residuals; use design = \"mixed\" to add `resid`.", "design")
    if (is.null(ranef)) { ranef <- "RI"; defaults <- c(defaults, "ranef = RI") }
  } else {
    if (is.null(resid)) .spec_abort("design = \"mixed\" needs `resid` (residual structure).", "design")
    if (is.null(ranef)) { ranef <- "RI"; defaults <- c(defaults, "ranef = RI") }
  }
  # ---- time term --------------------------------------------------------------------
  has_cat <- !is.na(roles$time_cat); has_cont <- !is.na(roles$time_cont)
  default_time <- is.null(time)
  time <- .mean_time(roles, design, time)
  if (default_time) defaults <- c(defaults, paste0("time = ", time))
  # ---- structure requirements against the data --------------------------------------
  .check_time_column(random_time, d, "random_time")
  .check_time_column(correlation_time, d, "correlation_time")
  .check_time_column(variance_by, d, "variance_by", numeric_only = FALSE)
  slope <- !is.null(ranef) && isTRUE(as.logical(.ranef_tbl()$needs_time[.ranef_tbl()$id == ranef]))
  if (!is.null(random_time) && !slope) .spec_abort("`random_time` requires a random slope.", "random_time")
  if (!is.null(correlation_time) && (is.null(resid) || lmm_cov(resid)$requires != "time_coordinate")) {
    .spec_abort("`correlation_time` requires a spatial residual structure.", "correlation_time")
  }
  if (!is.null(variance_by) && (!gaussian || is.null(resid) || isTRUE(lmm_cov(resid)$hetero))) {
    .spec_abort("`variance_by` requires a Gaussian model with a homogeneous residual structure.", "variance_by")
  }
  if (!is.null(ranef) && identical(resid, "CS") && is.null(variance_by)) {
    .spec_abort("A subject random intercept and homogeneous compound symmetry are redundant at the same subject level.",
                "redundant_covariance")
  }
  if (!is.null(ranef) && identical(resid, "UN")) {
    .spec_abort("Unstructured residual covariance already spans the covariance of a subject random intercept.",
                "redundant_covariance")
  }
  lv <- .time_levels(study); p <- length(lv)
  if (!is.null(resid)) {
    rs <- lmm_cov(resid)
    if (rs$requires == "visit_index" && !has_cat) {
      .spec_abort(paste0(resid, " works on the visit index and needs a time_cat role."), "resid")
    }
    if (rs$requires == "time_coordinate" && !has_cont && is.null(correlation_time)) {
      .spec_abort(paste0(resid, " uses time coordinates and needs a time_cont role."), "resid")
    }
    pp <- if (rs$requires == "visit_index") p else if (!is.null(correlation_time)) {
      length(unique(d[[correlation_time]][!is.na(d[[roles$response]]) & !is.na(d[[correlation_time]])]))
    } else length(prof$time_grid)
    if (rs$requires != "none" && pp < rs$min_p) {
      .spec_abort(paste0(resid, " needs at least ", rs$min_p, " time points; the data has ", pp, "."), "resid")
    }
    if (isTRUE(rs$equal_spacing) && isFALSE(prof$equal_spacing)) {
      notes <- c(notes, paste0(resid, " assumes equally spaced visits; observed times are unequally spaced (check C006)."))
    }
  }
  if (slope && !has_cont && is.null(random_time)) {
    .spec_abort(paste0(ranef, " has a random slope and needs a numeric time_cont role."), "ranef")
  }
  # ---- estimation, df, nAGQ ---------------------------------------------------------
  if (is.null(estimation)) estimation <- if (gaussian) "REML" else "ML"
  if (!estimation %in% c("REML", "ML")) .spec_abort("`estimation` must be \"REML\" or \"ML\".", "estimation")
  if (!gaussian && estimation == "REML") .spec_abort("REML exists for Gaussian models only; GLMM uses ML (Laplace).", "estimation")
  if (is.null(df_method)) {
    df_method <- if (gaussian) "Satterthwaite" else NA_character_
    if (gaussian) defaults <- c(defaults, "df_method = Satterthwaite (mmrm only)")
  } else if (!gaussian) {
    .spec_abort("`df_method` applies to Gaussian models.", "estimation")
  } else if (!df_method %in% c("Satterthwaite", "Kenward-Roger", "Residual", "Between-Within")) {
    .spec_abort("`df_method` must be Satterthwaite, Kenward-Roger, Residual or Between-Within.", "estimation")
  }
  nagq <- as.integer(nagq)
  if (is.na(nagq) || nagq < 1L) .spec_abort("`nagq` must be a positive integer.", "estimation")
  if (nagq > 1L && (gaussian || !identical(ranef, "RI"))) {
    .spec_abort("nagq > 1 is available for non-Gaussian models with a single random intercept (ranef = \"RI\").", "estimation")
  }
  # ---- fixed part -------------------------------------------------------------------
  mean <- .mean_formula(roles, names(d), time, fixed, interaction, baseline_by_time, random_time, correlation_time)
  # ---- engines ----------------------------------------------------------------------
  eng <- .engine_support(family, design, resid, ranef, variance_by)
  if (!any(eng$status != "unsupported")) {
    .spec_abort(paste0("No engine can fit this specification:\n",
                       paste0("  ", eng$engine, ": ", eng$note, collapse = "\n")), "engine")
  }
  core <- list(
    schema = .spec_schema, study_hash = study$data_obj$hash, roles = { r <- roles; attributes(r) <- list(names = .role_slots); r },
    family = family, link = link, design = design, resid = resid, ranef = ranef,
    time = list(term = time, cat_var = roles$time_cat, cont_var = roles$time_cont, vis_var = mean$visit, levels = lv),
    fixed = list(formula = mean$formula, source = mean$source, interaction = interaction, baseline_by_time = baseline_by_time),
    estimation = estimation, df_method = df_method, nagq = nagq,
    response_numeric = is.numeric(d[[roles$response]]) || is.logical(d[[roles$response]]))
  if (!is.null(random_time)) core$time$random_var <- random_time
  if (!is.null(correlation_time)) core$time$correlation_var <- correlation_time
  if (!is.null(variance_by)) core$time$variance_by <- variance_by
  # Keep the schema-one hash layout independent of the public role slots.
  hash_core <- core
  hash_core$roles <- append(core$roles, list(cluster_outer = NA_character_, weights = NA_character_),
                            after = match("covariates", names(core$roles)))
  if (identical(mean$source, "user")) {
    hash_core$fixed$interaction <- TRUE
    hash_core$fixed$baseline_by_time <- FALSE
  }
  structure(c(core, list(hash = .hash_object(hash_core), engines = eng, defaults = defaults, notes = notes,
                         study_name = study$data_obj$name)),
            class = "lmm_spec")
}

#' Engines that can fit a specification
#' @param spec An `lmm_spec`.
#' @param installed Add columns telling whether the engine package is installed (and its version).
#' @return Data frame: engine, status (`native`, `emulated`, `unsupported`), note.
#' @export
lmm_spec_engines <- function(spec, installed = TRUE) {
  if (!inherits(spec, "lmm_spec")) .spec_abort("`spec` must be an lmm_spec.", "spec")
  e <- spec$engines
  if (installed) {
    pkg <- c(mmrm = "mmrm", nlme = "nlme", lme4 = "lme4", glmmTMB = "glmmTMB")[e$engine]
    e$version <- vapply(pkg, function(p) if (requireNamespace(p, quietly = TRUE)) as.character(utils::packageVersion(p)) else NA_character_, character(1))
  }
  e
}

#' @export
print.lmm_spec <- function(x, ...) {
  cat("<lmm_spec> ", substr(x$hash, 1L, 8L), "  (study: ", x$study_name, ")\n", sep = "")
  cat("  design:     ", x$design, "\n", sep = "")
  cat("  response:   ", x$roles$response, "  family: ", x$family, " (", x$link, " link)\n", sep = "")
  cat("  mean model: ", x$fixed$formula, "  [", x$fixed$source, "]\n", sep = "")
  if (!is.null(x$ranef)) cat("  G (random): ", x$ranef, "\n", sep = "")
  if (!is.null(x$resid)) cat("  R (resid):  ", x$resid, "\n", sep = "")
  if (!is.null(x$time$random_var)) cat("  slope time: ", x$time$random_var, "\n", sep = "")
  if (!is.null(x$time$correlation_var)) cat("  correlation time: ", x$time$correlation_var, "\n", sep = "")
  if (!is.null(x$time$variance_by)) cat("  residual variance by: ", x$time$variance_by, "\n", sep = "")
  cat("  estimation: ", x$estimation, if (!is.na(x$df_method)) paste0("   df: ", x$df_method, " (mmrm; other engines use their default)") else "", "\n", sep = "")
  if (x$nagq > 1L) cat("  nAGQ:       ", x$nagq, " (lme4)\n", sep = "")
  cat("  engines:\n")
  e <- x$engines
  cat(sprintf("    %-8s %-11s %s\n", e$engine, e$status, e$note), sep = "")
  if (length(x$defaults)) cat("  defaults applied: ", paste(x$defaults, collapse = "; "), "\n", sep = "")
  if (length(x$notes)) cat(paste0("  note: ", x$notes, "\n"), sep = "")
  invisible(x)
}
