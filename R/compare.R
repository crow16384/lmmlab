# Compare and select ---------------------------------------------------------------------------

.crit_names <- c("BIC", "AICc", "AIC")

# Supers of every ranef id (transitive), from the registry's direct_super column.
.ranef_supers <- function() {
  t <- .ranef_tbl()
  .nesting_closure(t$id, strsplit(t$direct_super, ";", fixed = TRUE))
}

.struct_label <- function(design, resid, ranef) {
  ifelse(is.na(resid), ranef, ifelse(is.na(ranef), resid, paste(ranef, "+", resid)))
}

# `a` nested in `b` (a is a special case of b), same design; strict in at least one side.
.is_nested <- function(sa, sb) {
  if (!identical(sa$design, sb$design)) return(FALSE)
  if (!identical(sa$time$variance_by, sb$time$variance_by)) return(FALSE)
  spatial <- function(s) !is.null(s$resid) && lmm_cov(s$resid)$requires == "time_coordinate"
  if (spatial(sa) && spatial(sb) &&
      !identical(.correlation_time_var(sa), .correlation_time_var(sb))) return(FALSE)
  slope <- function(s) !is.null(s$ranef) && s$ranef != "RI"
  if (slope(sa) && slope(sb) && !identical(.random_time_var(sa), .random_time_var(sb))) return(FALSE)
  r_eq <- identical(sa$resid, sb$resid)
  g_eq <- identical(sa$ranef, sb$ranef)
  r_ok <- r_eq || (!is.null(sa$resid) && sb$resid %in% lmm_cov_nested_in(sa$resid))
  g_ok <- g_eq || (!is.null(sa$ranef) && sb$ranef %in% .ranef_supers()[[sa$ranef]])
  r_ok && g_ok && !(r_eq && g_eq)
}

# Number of extra variance components (parameters on the boundary of the parameter space)
# when moving from the ranef structure of `sa` to that of `sb`.
.extra_variances <- function(sa, sb) {
  if (is.null(sa$ranef) || is.null(sb$ranef)) return(0L)
  t <- .ranef_tbl()
  as.integer(t$nvar[t$id == sb$ranef]) - as.integer(t$nvar[t$id == sa$ranef])
}

# p-value of a likelihood-ratio statistic: chi-square_d, or, when exactly one variance component
# is tested at zero (Self & Liang 1987; Stram & Lee 1994), 0.5 chi-square_{d-1} + 0.5 chi-square_d.
.lrt_p <- function(stat, d, q) {
  if (!is.finite(stat) || stat <= 0) return(list(p = 1, ref = if (q == 1L) "boundary" else "chisq"))
  if (q == 1L) {
    p <- 0.5 * (if (d - 1L >= 1L) stats::pchisq(stat, d - 1L, lower.tail = FALSE) else 0) +
         0.5 * stats::pchisq(stat, d, lower.tail = FALSE)
    return(list(p = p, ref = sprintf("0.5 chisq(%d) + 0.5 chisq(%d), variance component on the boundary", d - 1L, d)))
  }
  ref <- if (q > 1L) sprintf("chisq(%d), conservative: %d variance components on the boundary", d, q) else sprintf("chisq(%d)", d)
  list(p = stats::pchisq(stat, d, lower.tail = FALSE), ref = ref)
}

# Same model in two parametrizations (or two candidates that coincide): equal likelihood,
# equal fixed effects and, for Gaussian models, equal marginal covariance matrices.
.equivalent <- function(fa, fb, tol) {
  if (!identical(fa$npar_cov, fb$npar_cov) || !is.finite(fa$logLik) || !is.finite(fb$logLik)) return(FALSE)
  if (abs(fa$logLik - fb$logLik) > tol) return(FALSE)
  ca <- fa$coef$estimate; cb <- fb$coef$estimate
  if (length(ca) != length(cb) || max(abs(ca - cb)) > tol * max(1, max(abs(ca)))) return(FALSE)
  if (identical(fa$family, "gaussian")) {
    ma <- tryCatch(lmm_cov_matrices(fa), error = function(e) NULL)
    mb <- tryCatch(lmm_cov_matrices(fb), error = function(e) NULL)
    if (!is.null(ma) && !is.null(mb)) {
      gap <- vapply(names(ma), function(s) {
        i <- match(ma[[s]]$rows, mb[[s]]$rows)
        a <- ma[[s]]$V; b <- mb[[s]]$V
        if (anyNA(i) || length(i) != nrow(b)) return(Inf)
        max(abs(a - b[i, i, drop = FALSE])) / max(abs(a))
      }, numeric(1))
      return(max(gap) <= tol)
    }
  }
  TRUE
}

#' Compare the fits of a fit set
#'
#' Builds, for each comparable group of fits, a table with the information criteria, differences,
#' weights and a recommendation, and the likelihood-ratio tests between nested candidates.
#'
#' Fits are comparable when they share the family, link, estimation method, quadrature, mean model
#' (fixed part and time term), the same observation IDs and the engine. Information criteria are never compared across
#' engines unless `pool_engines = TRUE`, which is allowed for Gaussian models only (their
#' likelihoods were verified to agree between engines). Models fitted on a compressed visit lag
#' grid are kept within their engine; every non-Gaussian group also stays within one engine.
#'
#' Only fits with status `ok` or `warning` and finite criteria are ranked. `nonconverged`,
#' `singular` and `error` fits are listed with the reason; `force` puts a fit with finite criteria
#' back. A fit that duplicates an earlier candidate (equal likelihood, fixed effects and
#' covariance within `equiv_tol`) is marked `equivalent_to` and neither ranked nor given weight.
#'
#' `delta` is the criterion minus its minimum in the group; `weight` is `exp(-delta / 2)`
#' normalised in the group (for BIC an approximate posterior model probability). The `corridor`
#' marks models within that many units of the best one; it is a convention for "near-equivalent",
#' not a test. Ties are broken by fewer covariance parameters, then by job order.
#'
#' Likelihood-ratio tests are made for every nested pair of ranked candidates of the same design
#' (registry nesting): the statistic is twice the log-likelihood difference with the covariance
#' parameter difference as degrees of freedom. When exactly one variance component is tested at
#' zero (random intercept against random slope) the reference is the mixture
#' 0.5 chisq(d - 1) + 0.5 chisq(d), and the row says so. The mean model is identical within a
#' group, so REML likelihoods are valid for these tests.
#'
#' @param set An `lmm_fit_set`.
#' @param criterion `"BIC"` (default), `"AICc"` or `"AIC"`.
#' @param corridor Width of the near-equivalence corridor, in criterion units.
#' @param force Job ids to rank although their status excludes them.
#' @param pool_engines Compare Gaussian fits across engines.
#' @param equiv_tol Tolerance for equivalent candidates.
#' @return An `lmm_compare` (`$table`, `$groups`, `$lrt`).
#' @export
lmm_compare <- function(set, criterion = c("BIC", "AICc", "AIC"), corridor = 2, force = NULL,
                        pool_engines = FALSE, equiv_tol = 1e-3) {
  if (!inherits(set, "lmm_fit_set")) .abort("`set` must be an lmm_fit_set.", "lmmlab_bad_arg")
  criterion <- match.arg(criterion)
  if (!is.numeric(corridor) || length(corridor) != 1L || corridor < 0) .abort("`corridor` must be a non-negative number.", "lmmlab_bad_arg")
  t <- set$table
  if (is.null(t) || !nrow(t)) .abort("The fit set is empty.", "lmmlab_bad_arg")
  if (!is.null(force)) {
    if (!is.character(force) || !all(force %in% t$job)) .abort("`force` must be job ids of the fit set.", "lmmlab_bad_arg")
    bad <- force[!is.finite(t[[criterion]][match(force, t$job)])]
    if (length(bad)) .abort(paste0("Cannot force ", paste(bad, collapse = ", "), ": no finite ", criterion, " (the fit has no usable likelihood)."), "lmmlab_bad_arg")
  }
  specs <- lapply(t$cand, function(cd) set$plan$cands$specs[[cd]])
  compressed_grid <- vapply(set$fits[t$job], function(f) {
    if (!is.null(f$compressed_visit_grid)) return(f$compressed_visit_grid)
    if (is.null(f$native)) return(FALSE)
    .has_compressed_visit_grid(f$spec, f$engine, .fitted_visit_levels(f))
  }, logical(1))
  gkey <- vapply(seq_len(nrow(t)), function(i) {
    s <- specs[[i]]
    f <- set$fits[[t$job[i]]]
    compressed <- compressed_grid[[i]]
    eng <- if (isTRUE(pool_engines) && s$family == "gaussian" && !compressed) "pooled" else t$engine[i]
    rows <- sort(as.character(f$frame$.row), method = "radix")
    sample_key <- if (length(rows) && length(rows) == f$nobs && !anyNA(rows)) {
      .hash_object(list(f$spec$study_hash, rows))
    } else paste0("unknown:", t$job[i])
    .hash_object(list(s$family, s$link, s$estimation, s$nagq, s$time$term, s$fixed$formula, eng, sample_key, compressed))
  }, "")
  gid <- match(gkey, unique(gkey))
  t$group <- sprintf("g%d", gid)
  forced <- t$job %in% force
  t$eligible <- (t$status %in% c("ok", "warning") & is.finite(t[[criterion]])) | forced
  t$reason <- NA_character_
  for (i in which(!t$eligible)) {
    f <- set$fits[[t$job[i]]]
    t$reason[i] <- paste0("status ", t$status[i], if (nrow(f$reasons)) paste0(": ", substr(gsub("\n", " ", f$reasons$text[1L]), 1, 80)) else "")
  }
  t$reason[forced & !(t$status %in% c("ok", "warning"))] <- paste0("forced by the user (status ", t$status[forced & !(t$status %in% c("ok", "warning"))], ")")
  t$structure <- .struct_label(t$design, t$resid, t$ranef)
  t$equivalent_to <- NA_character_
  # equivalent candidates: keep the earliest job, mark the later ones
  for (g in unique(t$group)) {
    ix <- which(t$group == g & t$eligible)
    for (a in seq_along(ix)) for (b in seq_len(a - 1L)) {
      ia <- ix[a]; ib <- ix[b]
      if (is.na(t$equivalent_to[ib]) && .equivalent(set$fits[[t$job[ib]]], set$fits[[t$job[ia]]], equiv_tol)) {
        t$equivalent_to[ia] <- t$job[ib]; break
      }
    }
  }
  t$ranked <- t$eligible & is.na(t$equivalent_to)
  t$delta <- NA_real_; t$weight <- NA_real_; t$rank <- NA_integer_
  t$in_corridor <- NA; t$recommended <- FALSE
  for (g in unique(t$group)) {
    ix <- which(t$group == g & t$ranked)
    if (!length(ix)) next
    cr <- t[[criterion]][ix]
    ord <- order(cr, t$npar_cov[ix], t$job[ix])
    d <- cr - min(cr)
    t$delta[ix] <- d; w <- exp(-d / 2); t$weight[ix] <- w / sum(w)
    t$rank[ix[ord]] <- seq_along(ix)
    t$in_corridor[ix] <- d <= corridor
    t$recommended[ix[ord[1L]]] <- TRUE
  }
  # likelihood-ratio tests between nested, ranked candidates of one group
  lrt <- list()
  for (g in unique(t$group)) {
    ix <- which(t$group == g & t$ranked)
    for (a in ix) for (b in ix) {
      if (a == b || !.is_nested(specs[[a]], specs[[b]])) next
      d <- t$npar_cov[b] - t$npar_cov[a]
      if (is.na(d) || d < 1L) next
      stat <- 2 * (t$logLik[b] - t$logLik[a]); q <- .extra_variances(specs[[a]], specs[[b]])
      pv <- .lrt_p(stat, d, q)
      note <- if (stat < -1e-6 * max(1, abs(t$logLik[a]))) "the larger model has the lower likelihood: a fit has probably not reached its optimum" else NA_character_
      lrt[[length(lrt) + 1L]] <- data.frame(group = g, small = t$job[a], large = t$job[b], df = d,
                                            statistic = max(stat, 0), p.value = pv$p, reference = pv$ref, note = note,
                                            stringsAsFactors = FALSE)
    }
  }
  lrt <- if (length(lrt)) do.call(rbind, lrt) else
    data.frame(group = character(), small = character(), large = character(), df = integer(), statistic = numeric(),
               p.value = numeric(), reference = character(), note = character(), stringsAsFactors = FALSE)
  rownames(lrt) <- NULL
  # adjacent = no ranked candidate lies strictly between the two models (the cover relation)
  lrt$adjacent <- vapply(seq_len(nrow(lrt)), function(i) {
    a <- match(lrt$small[i], t$job); b <- match(lrt$large[i], t$job)
    mid <- which(t$group == t$group[a] & t$ranked)
    !any(vapply(mid, function(m) m != a && m != b && .is_nested(specs[[a]], specs[[m]]) && .is_nested(specs[[m]], specs[[b]]), NA))
  }, NA)
  groups <- do.call(rbind, lapply(unique(t$group), function(g) {
    i <- which(t$group == g)[1L]; s <- specs[[i]]
    data.frame(group = g, family = s$family, link = s$link, estimation = s$estimation, nagq = s$nagq,
               engine = if (isTRUE(pool_engines) && s$family == "gaussian") paste(sort(unique(t$engine[t$group == g])), collapse = "+") else t$engine[i],
               mean_model = as.character(s$fixed$formula),
               nobs = set$fits[[t$job[i]]]$nobs,
               compressed_visit_grid = unname(compressed_grid[i]),
               n_fits = sum(t$group == g), n_ranked = sum(t$group == g & t$ranked),
               best = t$job[t$group == g & t$recommended][1L], stringsAsFactors = FALSE)
  }))
  rownames(t) <- NULL
  keep <- c("job", "cand", "group", "engine", "design", "structure", "status", "eligible", "reason", "equivalent_to",
            "npar_cov", "logLik", "AIC", "AICc", "BIC", "delta", "weight", "rank", "in_corridor", "recommended")
  structure(list(table = t[, keep], groups = groups, lrt = lrt, criterion = criterion, corridor = corridor,
                 force = force, pool_engines = isTRUE(pool_engines), equiv_tol = equiv_tol, set = set), class = "lmm_compare")
}

#' @export
print.lmm_compare <- function(x, ...) {
  cat(sprintf("<lmm_compare> criterion %s, corridor %g; %d group(s)\n", x$criterion, x$corridor, nrow(x$groups)))
  for (g in x$groups$group) {
    gi <- x$groups[x$groups$group == g, ]; t <- x$table[x$table$group == g, ]
    cat(sprintf("\n[%s] %s, %s link, %s, engine %s: %d fits, %d ranked\n", g, gi$family, gi$link, gi$estimation, gi$engine, gi$n_fits, gi$n_ranked))
    if (length(gi$nobs) && !is.na(gi$nobs)) cat(sprintf("  fitted observations: %d\n", gi$nobs))
    if (isTRUE(gi$compressed_visit_grid)) cat("  a fitted lag grid omitted an interior visit; cross-engine pooling is disabled\n")
    r <- t[!is.na(t$rank), ]; r <- r[order(r$rank), ]
    if (nrow(r)) cat(sprintf("  %-1s %2d %-5s %-22s %-6s %3d %10.3f %9.2f %7.3f %s\n", ifelse(r$recommended, "*", " "), r$rank, r$job,
                             r$structure, r$engine, r$npar_cov, r[[x$criterion]], r$delta, r$weight, ifelse(r$in_corridor, "corridor", "")), sep = "")
    o <- t[is.na(t$rank), ]
    if (nrow(o)) cat(sprintf("    - %-5s %-22s %s\n", o$job, o$structure,
                             ifelse(!is.na(o$equivalent_to), paste0("equivalent to ", o$equivalent_to, " (same model, not counted twice)"), o$reason)), sep = "")
    l <- x$lrt[x$lrt$group == g & x$lrt$adjacent, ]
    if (nrow(l)) cat(sprintf("  LRT %s vs %s: chisq = %.3f, df = %d, p = %.4g  [%s]\n", l$small, l$large, l$statistic, l$df, l$p.value, l$reference), sep = "")
    if (any(x$lrt$group == g & !x$lrt$adjacent)) cat("  (LRT between non-adjacent nested models are in $lrt)\n")
  }
  if (!x$pool_engines && length(unique(x$groups$engine)) > 1L) {
    cat("\nFits of different engines are in separate groups; pool_engines = TRUE pools Gaussian ones.\n")
  }
  invisible(x)
}

#' Choose a model: the recommendation and a manual choice, side by side
#'
#' Without `id` the automatic recommendation of every group is returned. With `id` (a job) that
#' fit is recorded as the choice of its group next to the recommendation, with its difference from
#' the best one; a fit that was not ranked can be chosen too and the reason is kept.
#'
#' @param cmp An `lmm_compare`.
#' @param id A job id, or `NULL`.
#' @return An `lmm_selection` (`$selection`, one row per group, and `$fit` for the chosen fits).
#' @export
lmm_select <- function(cmp, id = NULL) {
  if (!inherits(cmp, "lmm_compare")) .abort("`cmp` must be an lmm_compare.", "lmmlab_bad_arg")
  t <- cmp$table
  if (!is.null(id)) {
    if (!is.character(id) || length(id) != 1L || !id %in% t$job) .abort("`id` must be one job id of the comparison.", "lmmlab_bad_arg")
  }
  rows <- lapply(cmp$groups$group, function(g) {
    best <- t$job[t$group == g & t$recommended]
    pick <- if (!is.null(id) && t$group[t$job == id] == g) id else best
    if (!length(pick)) {
      return(data.frame(group = g, recommended = NA_character_, chosen = NA_character_, manual = FALSE,
                        criterion = cmp$criterion, value = NA_real_, delta_to_best = NA_real_,
                        note = "no eligible model in this group", stringsAsFactors = FALSE))
    }
    manual <- !identical(pick, best)
    r <- t[t$job == pick, ]
    note <- if (!manual) "automatic recommendation" else if (!is.na(r$reason)) paste0("manual choice; ", r$reason)
            else if (!is.na(r$equivalent_to)) paste0("manual choice; equivalent to ", r$equivalent_to)
            else "manual choice"
    data.frame(group = g, recommended = if (length(best)) best else NA_character_, chosen = pick, manual = manual,
               criterion = cmp$criterion, value = r[[cmp$criterion]],
               delta_to_best = if (length(best)) r[[cmp$criterion]] - t[[cmp$criterion]][t$job == best] else NA_real_,
               note = note, stringsAsFactors = FALSE)
  })
  sel <- do.call(rbind, rows); rownames(sel) <- NULL
  chosen <- !is.na(sel$chosen)
  structure(list(selection = sel, fit = stats::setNames(cmp$set$fits[sel$chosen[chosen]], sel$group[chosen])),
            class = "lmm_selection")
}

#' @export
print.lmm_selection <- function(x, ...) {
  s <- x$selection
  cat("<lmm_selection>\n")
  cat(sprintf("  [%s] chosen %s (%s); recommended %s; %s = %.3f, delta %.3f\n", s$group, s$chosen, s$note, s$recommended,
              s$criterion, s$value, s$delta_to_best), sep = "")
  invisible(x)
}
