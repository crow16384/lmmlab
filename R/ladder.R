# Optimizer ladder: deterministic sequence of attempts per engine ------------------------------

.ladder_tbl <- function() {
  if (is.null(.registry_cache$ladder)) .registry_cache$ladder <- .read_registry_csv("ladder.csv")
  .registry_cache$ladder
}

# Statuses at which the ladder stops: the optimizer is not the problem (a singular fit is a
# property of the data and model, so another optimizer cannot change it).
.ladder_accept <- c("ok", "warning", "singular")

.ladder_rungs <- function(spec, engine) {
  t <- .ladder_tbl(); t <- t[t$engine == engine, , drop = FALSE]
  t <- t[order(as.integer(t$rung)), , drop = FALSE]
  gauss <- spec$family == "gaussian"
  ctl <- t$control
  ctl <- gsub("<lme4ctl>", if (gauss) "lmerControl" else "glmerControl", ctl, fixed = TRUE)
  ctl <- gsub("<nlmectl>", if (is.null(spec$ranef)) "glsControl" else "lmeControl", ctl, fixed = TRUE)
  data.frame(rung = as.integer(t$rung), label = t$label, control = ifelse(nzchar(ctl), ctl, NA_character_),
             stringsAsFactors = FALSE)
}

# Which attempt is returned: the first with an accepted status; if none, the attempt with the best
# status, ties to the earliest. Pure function of the status vector.
.ladder_pick <- function(status) {
  acc <- which(status %in% .ladder_accept)
  if (length(acc)) return(acc[1L])
  ord <- match(status, .status_order)
  which(ord == min(ord))[1L]
}

.attempt_row <- function(rung, label, control, f) {
  data.frame(rung = rung, label = label, control = if (is.na(control)) NA_character_ else control,
             status = f$status,
             logLik = if (is.null(f$logLik)) NA_real_ else f$logLik,
             reason = if (nrow(f$reasons)) f$reasons$text[1L] else NA_character_,
             stringsAsFactors = FALSE)
}

#' Fit with a deterministic optimizer ladder
#'
#' Fits one specification with one engine, then, only while the result is `nonconverged` or
#' `error`, repeats the fit with the next optimizer setting of the engine's ladder
#' (`inst/registry/ladder.csv`). The sequence is fixed, there are no random starts and no automatic
#' simplification of the model. The first attempt that ends `ok`, `warning` or `singular` is
#' returned; if none does, the attempt with the best status (ties: the earliest) is returned. The
#' record lists every attempt (`attempts`) and which one was used (`rung`).
#'
#' When all attempts fail but the finite log-likelihoods of the attempts agree (relative 1e-6),
#' the note says that the flag does not depend on the optimizer.
#'
#' @inheritParams lmm_fit
#' @return An `lmm_fit` with the extra fields `rung`, `attempts` (data frame: rung, label, control,
#'   status, logLik, reason) and `ladder_note`.
#' @export
lmm_fit_ladder <- function(spec, study, engine = NULL) {
  base <- lmm_fit(spec, study, engine)          # validates; the first attempt
  .ladder_core(spec, study$data_obj$data, base$engine, base$engine_default, base)
}

# The ladder on any prepared data frame (used by lmm_fit_ladder() and by the influence refits).
.ladder_core <- function(spec, data, eng, engine_default, base) {
  rungs <- .ladder_rungs(spec, eng)
  fits <- list(base)
  att <- list(.attempt_row(1L, rungs$label[1L], NA_character_, base))
  i <- 1L
  while (!(fits[[i]]$status %in% .ladder_accept) && i < nrow(rungs)) {
    i <- i + 1L
    f <- .run_fit(spec, data, eng, FALSE, rungs$control[i], cohort_rows = base$cohort_rows)
    fits[[i]] <- f
    att[[i]] <- .attempt_row(rungs$rung[i], rungs$label[i], rungs$control[i], f)
  }
  att <- do.call(rbind, att)
  use <- .ladder_pick(att$status)
  accepted <- which(att$status %in% .ladder_accept)
  out <- fits[[use]]
  note <- NA_character_
  if (nrow(att) > 1L && !length(accepted)) {
    ll <- att$logLik[is.finite(att$logLik)]
    note <- if (length(ll) >= 2L && diff(range(ll)) <= 1e-6 * max(1, abs(ll[1L]))) {
      "all attempts failed the status rules but their finite log-likelihoods agree: the flag does not depend on the optimizer"
    } else "all attempts failed the status rules"
  }
  out$engine_default <- engine_default
  out$rung <- as.integer(att$rung[use]); out$attempts <- att; out$ladder_note <- note
  rownames(out$attempts) <- NULL
  out
}
