# Code generation: one spec -> self-contained R code per engine ---------------------------

.nlme_fns <- c("corSymm", "corCompSymm", "corAR1", "corARMA", "corExp", "corGaus", "corSpher",
               "corLin", "varIdent", "pdDiag")

.qualify_nlme <- function(s) {
  gsub(paste0("\\b(", paste(.nlme_fns, collapse = "|"), ")\\("), "nlme::\\1(", s, perl = TRUE)
}

.fill <- function(s, spec, time_var = .correlation_time_var(spec)) {
  tm <- spec$time
  subs <- c(subject = .bq(spec$roles$subject),
            # without a visit variable (numeric time only) the glmmTMB form of VC groups by the values of the time
            visit = if (is.null(tm$vis_var) || is.na(tm$vis_var)) ".lmm_visit" else .bq(tm$vis_var),
            index = ".lmm_index",
            time = if (is.na(time_var)) "" else .bq(time_var),
            times = ".lmm_times", link = spec$link)
  for (nm in names(subs)) s <- gsub(paste0("<", nm, ">"), subs[[nm]], s, fixed = TRUE)
  s
}

# Split "a = f(x, y), b = g(z)" at top-level commas.
.split_args <- function(s) {
  ch <- strsplit(s, "", fixed = TRUE)[[1L]]; depth <- 0L; cut <- 0L; out <- character()
  for (i in seq_along(ch)) {
    if (ch[i] == "(") depth <- depth + 1L else if (ch[i] == ")") depth <- depth - 1L
    else if (ch[i] == "," && depth == 0L) { out <- c(out, substr(s, cut + 1L, i - 1L)); cut <- i }
  }
  trimws(c(out, substr(s, cut + 1L, nchar(s))))
}

.resid_syntax <- function(spec, engine) {
  en <- lmm_cov(spec$resid)$engine(engine)
  list(syntax = .fill(en$syntax, spec), args = .fill(en$args, spec))
}

.ranef_row <- function(spec, engine) {
  g <- .ranef_engine_tbl()
  g <- g[g$id == spec$ranef & g$engine == engine, , drop = FALSE]
  list(syntax = .fill(g$syntax, spec, .random_time_var(spec)), args = g$args)
}

.needs_visit <- function(spec) {
  spec$time$term == "cat" ||
    (identical(spec$time$vis_var, ".lmm_visit") &&
       ".lmm_visit" %in% all.vars(stats::as.formula(spec$fixed$formula))) ||
    (!is.null(spec$resid) && lmm_cov(spec$resid)$requires == "visit_index")
}

.code_prelude <- function(spec, engine, rows_only = FALSE) {
  r <- spec$roles; tm <- spec$time; out <- character()
  out <- c(out, sprintf("data[[%s]] <- factor(data[[%s]])", .q(r$subject), .q(r$subject)))
  tmb_disp <- engine == "glmmTMB" && .tmb_grouped_dispersion(spec$resid, tm$variance_by)
  if (.needs_visit(spec) || (engine == "glmmTMB" && identical(spec$resid, "VC") && !tmb_disp && !is.na(tm$vis_var))) {
    out <- c(out, sprintf("data[[%s]] <- factor(data[[%s]], levels = %s)", .q(tm$vis_var), .q(tm$cat_var), .q(tm$levels)))
  }
  if (!is.null(tm$variance_by)) {
    out <- c(out, sprintf("data[[%s]] <- factor(data[[%s]])", .q(tm$variance_by), .q(tm$variance_by)))
  }
  if (tmb_disp && is.null(spec$ranef)) {
    out <- c(out, sprintf("data <- data[!is.na(data[[%s]]), , drop = FALSE]", .q(r$subject)))
  }
  rq <- if (!is.null(spec$resid)) lmm_cov(spec$resid)$requires else "none"
  if (rq == "visit_index" && engine == "nlme") {
    out <- c(out, sprintf("data$.lmm_index <- as.integer(data[[%s]])", .q(tm$vis_var)))
  }
  if (rq == "none" && engine == "glmmTMB" && !tmb_disp && !is.null(spec$resid) && (is.null(tm$vis_var) || is.na(tm$vis_var)) && !is.na(tm$cont_var)) {
    out <- c(out, sprintf("data$.lmm_visit <- factor(data[[%s]])", .q(tm$cont_var)))
  }
  if (!rows_only && rq == "time_coordinate" && engine == "glmmTMB") {
    out <- c(out, sprintf("data$.lmm_times <- glmmTMB::numFactor(data[[%s]])", .q(.correlation_time_var(spec))))
  }
  if (rq != "none" && engine == "nlme") {   # nlme correlation classes are row-order dependent
    ord <- if (rq == "visit_index") "data$.lmm_index" else sprintf("data[[%s]]", .q(.correlation_time_var(spec)))
    out <- c(out, sprintf("data <- data[order(data[[%s]], %s), , drop = FALSE]", .q(r$subject), ord))
  }
  if (spec$family == "binomial" && !spec$response_numeric) {
    out <- c(out, sprintf("# binary response: the second level (sorted) is coded 1 = event"),
             sprintf("data[[%s]] <- as.integer(factor(data[[%s]], levels = sort(unique(as.character(data[[%s]])), method = \"radix\"))) - 1L",
                     .q(r$response), .q(r$response), .q(r$response)))
  }
  out
}

.family_arg <- function(spec, engine) {
  fam <- .families_tbl(); f <- fam[fam$family == spec$family, engine]
  gsub("<link>", spec$link, f, fixed = TRUE)
}

#' Generate R code for a specification
#'
#' Renders one `lmm_spec` as plain, self-contained R code for an engine (or for every engine
#' that supports it). The code expects the study data in a data frame called `data`, uses
#' fully qualified calls and creates the helper columns it needs. Nothing is executed.
#'
#' @param spec An `lmm_spec`.
#' @param engine `"mmrm"`, `"nlme"`, `"lme4"`, `"glmmTMB"`, or `NULL` for all supported ones.
#' @param control Optional optimizer-control argument for one engine, a single string of the form
#'   `"control = <call>"` (for example `"control = nlme::lmeControl(opt = \"optim\")"`). It is
#'   written into the generated call, so the code stays reproducible on its own. The optimizer
#'   ladder of `lmm_fit_ladder()` supplies it; it is not part of the specification hash.
#' @return An `lmm_code` (character vector, one engine) or a named list of them.
#' @examples
#' trees <- as.data.frame(datasets::Loblolly)
#' trees$Seed <- as.character(trees$Seed)
#' study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
#' spec <- lmm_spec(study, resid = "SP_EXP")
#' lmm_code(spec, "nlme")
#' @export
lmm_code <- function(spec, engine = NULL, control = NULL) {
  if (!inherits(spec, "lmm_spec")) .spec_abort("`spec` must be an lmm_spec.", "spec")
  if (!is.null(control) && !(is.character(control) && length(control) == 1L && !is.na(control) &&
                              grepl("^control = .+", control))) {
    .abort("`control` must be a single string of the form \"control = <call>\".", "lmmlab_bad_arg")
  }
  e <- spec$engines
  if (is.null(engine)) {
    if (!is.null(control)) .abort("`control` needs a single `engine`.", "lmmlab_bad_arg")
    ok <- e$engine[e$status != "unsupported"]
    out <- stats::setNames(lapply(ok, function(k) lmm_code(spec, k)), ok)
    return(structure(out, class = "lmm_code_set"))
  }
  if (!is.character(engine) || length(engine) != 1L || !engine %in% e$engine) {
    .abort(paste0("Unknown engine. Known: ", paste(e$engine, collapse = ", "), "."), "lmmlab_bad_arg")
  }
  st <- e[e$engine == engine, ]
  if (st$status == "unsupported") {
    .spec_abort(paste0("Engine ", engine, " cannot fit this specification: ", st$note), "engine")
  }
  F <- spec$fixed$formula
  gauss <- spec$family == "gaussian"
  reml <- spec$estimation == "REML"
  head <- c(sprintf("# lmmlab spec %s | %s | %s (%s link) | engine: %s", substr(spec$hash, 1L, 8L),
                    spec$design, spec$family, spec$link, engine),
            "# expects a long-format data frame called `data`")
  body <- .code_prelude(spec, engine)
  call <- switch(engine,
    mmrm = {
      rs <- .resid_syntax(spec, "mmrm")
      c("fit <- mmrm::mmrm(",
        sprintf("  formula = %s + %s,", F, rs$syntax),
        "  data = data,",
        sprintf("  reml = %s,", if (reml) "TRUE" else "FALSE"),
        sprintf("  control = mmrm::mmrm_control(method = %s)", .q(spec$df_method)),
        ")")
    },
    nlme = {
      args <- character()
      if (!is.null(spec$resid)) {
        rs <- .resid_syntax(spec, "nlme")
        inner <- .qualify_nlme(sub("^gls\\((.*)\\)$", "\\1", rs$syntax))
        if (nzchar(inner)) args <- paste0("  ", .split_args(inner), ",")
      }
      if (!is.null(spec$time$variance_by)) {
        args <- c(args, sprintf("  weights = nlme::varIdent(form = ~ 1 | %s),", .bq(spec$time$variance_by)))
      }
      if (is.null(spec$ranef)) {
        c("fit <- nlme::gls(",
          sprintf("  model = %s,", F), "  data = data,", args,
          sprintf("  method = %s,", .q(spec$estimation)), "  na.action = stats::na.omit", ")")
      } else {
        g <- .ranef_row(spec, "nlme")
        c("fit <- nlme::lme(",
          sprintf("  fixed = %s,", F), "  data = data,",
          sprintf("  random = %s,", g$syntax), args,
          sprintf("  method = %s,", .q(spec$estimation)), "  na.action = stats::na.omit", ")")
      }
    },
    lme4 = {
      g <- .ranef_row(spec, "lme4")
      form <- sprintf("  formula = %s + %s,", F, g$syntax)
      if (gauss) {
        c("fit <- lme4::lmer(", form, "  data = data,",
          sprintf("  REML = %s", if (reml) "TRUE" else "FALSE"), ")")
      } else if (spec$family == "nbinom2") {
        c("fit <- lme4::glmer.nb(", form, if (spec$nagq > 1L) "  data = data," else "  data = data",
          if (spec$nagq > 1L) sprintf("  nAGQ = %d", spec$nagq), ")")
      } else {
        c("fit <- lme4::glmer(", form, "  data = data,",
          sprintf("  family = %s%s", .family_arg(spec, "lme4"), if (spec$nagq > 1L) "," else ""),
          if (spec$nagq > 1L) sprintf("  nAGQ = %d", spec$nagq), ")")
      }
    },
    glmmTMB = {
      terms <- character(); extra <- character()
      if (!is.null(spec$ranef)) terms <- c(terms, .ranef_row(spec, "glmmTMB")$syntax)
      if (.tmb_grouped_dispersion(spec$resid, spec$time$variance_by)) {
        extra <- c(sprintf("dispformula = ~ %s", .bq(spec$time$variance_by)), "na.action = stats::na.omit")
      } else if (!is.null(spec$resid)) {
        rs <- .resid_syntax(spec, "glmmTMB"); terms <- c(terms, rs$syntax)
        if (nzchar(rs$args)) extra <- c(extra, sub(";.*$", "", rs$args))   # `dispformula = ~ 0`
      }
      lines <- c(paste0("  formula = ", paste(c(F, terms), collapse = " + ")), "  data = data")
      if (!gauss) lines <- c(lines, sprintf("  family = %s", .family_arg(spec, "glmmTMB")))
      if (gauss) lines <- c(lines, sprintf("  REML = %s", if (reml) "TRUE" else "FALSE"))
      if (length(extra)) lines <- c(lines, paste0("  ", extra))
      lines <- paste0(lines, c(rep(",", length(lines) - 1L), ""))
      c("fit <- glmmTMB::glmmTMB(", lines, ")")
    })
  call <- .apply_control(call, engine, control)
  if (gauss && engine != "mmrm") {
    body <- c(body, sprintf("# df method: not controlled by lmmlab for %s (spec df_method applies to mmrm)", engine))
  }
  structure(c(head, body, call), class = "lmm_code", engine = engine, spec_hash = spec$hash)
}

# Insert one `control = ...` argument as the last argument of the generated call. mmrm already
# carries a control argument (df method); the supplied one replaces it and must keep `method`.
.apply_control <- function(call, engine, control) {
  if (is.null(control)) return(call)
  n <- length(call)
  if (engine == "mmrm") {
    i <- grep("^  control = ", call)
    call[i] <- paste0("  ", control)
    return(call)
  }
  c(call[seq_len(n - 2L)], paste0(call[n - 1L], ","), paste0("  ", control), call[n])
}

#' @export
print.lmm_code <- function(x, ...) { cat(unclass(x), sep = "\n"); invisible(x) }

#' @export
print.lmm_code_set <- function(x, ...) {
  for (k in names(x)) { print(x[[k]]); cat("\n") }
  invisible(x)
}
