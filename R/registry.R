# L4: structure registry ------------------------------------------------------------
# Data live in inst/registry/{structures,engines}.csv; this file loads, validates and
# exposes them. A structure is a correlation KIND (R/cov.R) x a heterogeneity flag, so
# the parameter count and the matrix builder cannot disagree. Engine bindings map the
# MATHEMATICAL structure to engine syntax (glmmTMB `cs` is heterogeneous = CSH, etc.) and
# are reconciled against the stage-0 capability matrix by the test-suite.

.registry_cache <- new.env(parent = emptyenv())

.engine_names <- c("mmrm", "nlme", "glmmTMB", "lme4")
.engine_status <- c("native", "emulated", "unsupported", "unprobed")

.read_registry_csv <- function(file) {
  path <- system.file("registry", file, package = "lmmlab")
  if (!nzchar(path)) .abort(paste0("Registry file not found: ", file), "lmmlab_internal_error")
  utils::read.csv(path, stringsAsFactors = FALSE, na.strings = character(),
                  colClasses = "character")
}

# Direct "id is a special case of super" edges -> full transitive closure, in registry order.
.nesting_closure <- function(ids, direct) {
  sup <- stats::setNames(lapply(direct, function(z) z[nzchar(z)]), ids)
  repeat {
    grown <- FALSE
    for (i in ids) {
      new <- unique(c(sup[[i]], unlist(sup[sup[[i]]], use.names = FALSE)))
      if (length(new) > length(sup[[i]])) { sup[[i]] <- new; grown <- TRUE }
    }
    if (!grown) break
  }
  lapply(sup, function(v) ids[ids %in% v])
}

.load_registry <- function() {
  st <- .read_registry_csv("structures.csv")
  st$hetero <- as.logical(st$hetero)
  st$equal_spacing <- as.logical(st$equal_spacing)
  st$min_p <- as.integer(st$min_p)
  direct <- strsplit(st$direct_super, ";", fixed = TRUE)
  direct <- lapply(direct, function(z) if (length(z)) z else character())
  en <- .read_registry_csv("engines.csv")
  ids <- st$id
  bad <- c(
    if (anyDuplicated(ids)) "duplicate structure ids",
    if (!all(st$kind %in% names(.cov_kinds))) "unknown correlation kind",
    if (!all(unlist(direct) %in% ids)) "direct_super refers to an unknown id",
    if (!all(en$id %in% c(ids, "*"))) "engines.csv refers to an unknown id",
    if (!all(en$engine %in% .engine_names)) "unknown engine name",
    if (!all(en$status %in% .engine_status)) "unknown engine status")
  if (length(bad)) .abort(paste0("Registry corrupt: ", paste(bad, collapse = "; "), "."),
                          "lmmlab_internal_error")
  # expand the "*" wildcard (one row per structure) unless an explicit row exists
  wild <- en[en$id == "*", , drop = FALSE]
  en <- en[en$id != "*", , drop = FALSE]
  for (k in seq_len(nrow(wild))) {
    miss <- setdiff(ids, en$id[en$engine == wild$engine[k]])
    if (length(miss)) {
      add <- wild[rep(k, length(miss)), , drop = FALSE]; add$id <- miss
      en <- rbind(en, add)
    }
  }
  en <- en[order(match(en$id, ids), match(en$engine, .engine_names)), , drop = FALSE]
  rownames(en) <- NULL
  if (anyDuplicated(en[c("id", "engine")]) ||
      nrow(en) != length(ids) * length(.engine_names)) {
    .abort("Registry corrupt: engines.csv must give exactly one row per structure x engine.",
           "lmmlab_internal_error")
  }
  st$nested_in <- I(.nesting_closure(ids, direct))
  list(structures = st, engines = en)
}

.registry <- function() {
  if (is.null(.registry_cache$reg)) .registry_cache$reg <- .load_registry()
  .registry_cache$reg
}

#' List registered covariance structures
#'
#' @return A data frame, one row per structure: id, name, kind, heterogeneity, requirements,
#'   minimum number of time points, parameter count at p = 4, references.
#' @examples
#' lmm_cov_list()[, c("id", "name", "npar_p4")]
#' @export
lmm_cov_list <- function() {
  st <- .registry()$structures
  data.frame(
    id = st$id, name = st$name, kind = st$kind, hetero = st$hetero,
    requires = st$requires, equal_spacing = st$equal_spacing, min_p = st$min_p,
    npar_p4 = vapply(seq_len(nrow(st)), function(i) .npar_cov(st[i, ], 4L), integer(1)),
    refs = st$refs, stringsAsFactors = FALSE)
}

.spec_of <- function(id) {
  if (!is.character(id) || length(id) != 1L || is.na(id)) {
    .abort("`id` must be a single string.", "lmmlab_bad_arg")
  }
  st <- .registry()$structures
  i <- match(id, st$id)
  if (is.na(i)) .abort(paste0("Unknown structure id: ", id, ". See lmm_cov_list()."),
                       "lmmlab_unknown_cov")
  st[i, , drop = FALSE]
}

#' Covariance structure specification
#'
#' @param id Registry id, see [lmm_cov_list()].
#' @return An `lmm_cov` object: metadata, `$build(theta, times)`, `$npar(p)`,
#'   `$start(times, sd)`, `$engine(engine)`, `$nested_in`.
#' @export
lmm_cov <- function(id) {
  spec <- .spec_of(id)
  en <- .registry()$engines
  en <- en[en$id == id, c("engine", "status", "syntax", "args", "note"), drop = FALSE]
  rownames(en) <- NULL
  structure(list(
    id = id, name = spec$name, kind = spec$kind, hetero = spec$hetero,
    requires = spec$requires, equal_spacing = spec$equal_spacing, min_p = spec$min_p,
    refs = spec$refs, note = spec$note, nested_in = spec$nested_in[[1L]],
    build = function(theta, times) .build_cov(spec, theta, times),
    npar = function(p) .npar_cov(spec, as.integer(p)),
    start = function(times, sd = 1) .start_cov(spec, .check_times(times, spec$min_p, id), sd),
    engine = function(engine = NULL) {
      if (is.null(engine)) return(en)
      if (!engine %in% .engine_names) {
        .abort(paste0("Unknown engine: ", engine, ". Known: ",
                      paste(.engine_names, collapse = ", "), "."), "lmmlab_bad_arg")
      }
      en[en$engine == engine, , drop = FALSE]
    }),
    class = "lmm_cov")
}

#' Number of covariance parameters at `p` time points
#' @inheritParams lmm_cov
#' @param p Number of time points.
#' @return Integer scalar.
#' @examples
#' lmm_cov_npar("UN", p = 4)
#' lmm_cov_npar("AR1", p = 4)
#' @export
lmm_cov_npar <- function(id, p) lmm_cov(id)$npar(p)

#' Build a covariance matrix
#' @inheritParams lmm_cov
#' @param theta Parameter vector: standard deviation(s) first, then correlation parameters
#'   (see the `note` of the structure and [lmm_cov_start()]).
#' @param times Numeric visit indices (index-based structures) or time coordinates (spatial).
#' @return A `p x p` symmetric positive-definite matrix; classed errors otherwise.
#' @examples
#' th <- lmm_cov_start("AR1", times = 1:4)
#' lmm_cov_matrix("AR1", th, times = 1:4)
#' @export
lmm_cov_matrix <- function(id, theta, times) lmm_cov(id)$build(theta, times)

#' Deterministic admissible start values
#' @inheritParams lmm_cov_matrix
#' @param sd Standard deviation used for the variance part.
#' @return A parameter vector accepted by [lmm_cov_matrix()].
#' @export
lmm_cov_start <- function(id, times, sd = 1) lmm_cov(id)$start(times, sd)

#' Structures that contain `id` as a special case
#'
#' Transitive closure of the direct edges in the registry; these are the valid targets of
#' a likelihood-ratio test of `id` against a larger structure (same mean model, same
#' estimation method).
#' @inheritParams lmm_cov
#' @return Character vector of ids, in registry order.
#' @examples
#' lmm_cov_nested_in("CS")
#' @export
lmm_cov_nested_in <- function(id) lmm_cov(id)$nested_in

#' @export
print.lmm_cov <- function(x, ...) {
  cat("<lmm_cov> ", x$id, " - ", x$name, "\n", sep = "")
  cat("  kind: ", x$kind, if (x$hetero) " (heterogeneous variances)" else " (homogeneous variance)",
      "  requires: ", x$requires, "  min p: ", x$min_p,
      if (x$equal_spacing) "  (assumes equal spacing)" else "", "\n", sep = "")
  cat("  theta: ", x$note, "\n", sep = "")
  cat("  nested in: ", if (length(x$nested_in)) paste(x$nested_in, collapse = ", ") else "-", "\n", sep = "")
  cat("  refs: ", x$refs, "\n  engines:\n", sep = "")
  en <- x$engine()
  cat(sprintf("    %-8s %-11s %s%s%s\n", en$engine, en$status,
              ifelse(nzchar(en$syntax), en$syntax, "-"),
              ifelse(nzchar(en$args), paste0("  [", en$args, "]"), ""),
              ifelse(nzchar(en$note), paste0("  # ", en$note), "")), sep = "")
  invisible(x)
}
