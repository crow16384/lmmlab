#' @importFrom ggplot2 .data
NULL

# One theme for every plot of the package -----------------------------------------------------

#' Plot theme of lmmlab
#'
#' The single theme used by all diagnostic plots: black-and-white base, light grid, bold strip
#' text, legend at the bottom.
#'
#' @param base_size Base font size.
#' @return A ggplot2 theme.
#' @export
theme_lmmlab <- function(base_size = 11) {
  ggplot2::theme_bw(base_size = base_size) +
    ggplot2::theme(panel.grid.minor = ggplot2::element_blank(),
                   strip.background = ggplot2::element_rect(fill = "grey93", colour = "grey70"),
                   strip.text = ggplot2::element_text(face = "bold"),
                   plot.title = ggplot2::element_text(face = "bold"),
                   plot.caption = ggplot2::element_text(colour = "grey40", size = ggplot2::rel(0.8)),
                   legend.position = "bottom")
}

.wrap <- function(x, w = 88L) paste(strwrap(x, w), collapse = "\n")
.col_point <- "#2C6E9E"   # data
.col_model <- "#D95F02"   # model / reference
.cap <- function(d) paste0("lmmlab ", substr(d$fit$spec_hash, 1L, 8L), " | ", d$fit$engine, " | ", d$fit$estimation)
.point_levels <- function(d) levels(.time_key(d$fit$frame))

# Plots: name -> title, availability check (NULL = available, else the reason), builder ----------

.p_resid_fitted <- function(d) {
  r <- d$residuals
  a <- data.frame(type = "marginal (y - X beta)", fitted = r$fitted, residual = r$marginal)
  lv <- "marginal (y - X beta)"
  if (!is.null(d$fit$spec$ranef)) {
    a <- rbind(a, data.frame(type = "conditional (y - X beta - Z b)", fitted = r$fitted_cond, residual = r$conditional))
    lv <- c(lv, "conditional (y - X beta - Z b)")
  }
  a$type <- factor(a$type, levels = lv)
  ggplot2::ggplot(a, ggplot2::aes(.data$fitted, .data$residual)) +
    ggplot2::geom_hline(yintercept = 0, colour = "grey40") +
    ggplot2::geom_point(alpha = 0.45, colour = .col_point) +
    ggplot2::geom_smooth(method = "loess", formula = y ~ x, se = FALSE, colour = .col_model, linewidth = 0.8) +
    ggplot2::facet_wrap(ggplot2::vars(.data$type), scales = "free") +
    ggplot2::labs(title = "Residuals against fitted values", x = "Fitted value", y = "Residual", caption = .cap(d)) +
    theme_lmmlab()
}

.p_qq <- function(d) {
  z <- sort(d$residuals$cholesky); n <- length(z)
  a <- data.frame(theoretical = stats::qnorm(stats::ppoints(n)), sample = z)
  ggplot2::ggplot(a, ggplot2::aes(.data$theoretical, .data$sample)) +
    ggplot2::geom_abline(intercept = 0, slope = 1, colour = .col_model) +
    ggplot2::geom_point(alpha = 0.6, colour = .col_point) +
    ggplot2::labs(title = "Normal QQ plot of the decorrelated residuals",
                  subtitle = .wrap("Standard normal if the mean and the covariance model fit: points on the line"),
                  x = "Standard normal quantile", y = "Decorrelated (Cholesky) residual", caption = .cap(d)) +
    theme_lmmlab()
}

.p_hist <- function(d) {
  a <- data.frame(residual = d$residuals$cholesky)
  ggplot2::ggplot(a, ggplot2::aes(.data$residual)) +
    ggplot2::geom_histogram(ggplot2::aes(y = ggplot2::after_stat(density)), bins = min(40L, max(10L, ceiling(sqrt(nrow(a))))),
                            fill = .col_point, colour = "white", alpha = 0.8) +
    ggplot2::stat_function(fun = stats::dnorm, colour = .col_model, linewidth = 0.9) +
    ggplot2::labs(title = "Distribution of the decorrelated residuals", subtitle = "Curve: standard normal density",
                  x = "Decorrelated (Cholesky) residual", y = "Density", caption = .cap(d)) +
    theme_lmmlab()
}

.p_resid_visit <- function(d) {
  r <- d$residuals; k <- .time_key(r)
  if (nlevels(k) > 20L) k <- cut(r$time, breaks = 10L, dig.lab = 3)
  a <- data.frame(point = k, pearson = r$pearson)
  ggplot2::ggplot(a, ggplot2::aes(.data$point, .data$pearson)) +
    ggplot2::geom_hline(yintercept = 0, colour = "grey40") +
    ggplot2::geom_boxplot(fill = "grey92", colour = .col_point, outlier.alpha = 0.5) +
    ggplot2::labs(title = "Standardised residuals by visit", subtitle = .wrap("Marginal residual divided by the model standard deviation of its observation"),
                  x = if (all(is.na(r$visit))) "Time" else "Visit", y = "Pearson residual", caption = .cap(d)) +
    theme_lmmlab()
}

.p_variogram <- function(d) {
  v <- d$variogram
  ggplot2::ggplot(v, ggplot2::aes(.data$lag)) +
    ggplot2::geom_line(ggplot2::aes(y = .data$model, colour = "model"), linewidth = 0.9) +
    ggplot2::geom_point(ggplot2::aes(y = .data$empirical, size = .data$n, colour = "empirical"), alpha = 0.8) +
    ggplot2::scale_colour_manual(values = c(empirical = .col_point, model = .col_model), name = NULL) +
    ggplot2::scale_size_area(max_size = 4, name = "pairs") +
    ggplot2::guides(colour = ggplot2::guide_legend(order = 1),
                    size = ggplot2::guide_legend(order = 2, override.aes = list(colour = "grey35"))) +
    ggplot2::expand_limits(y = 0) +
    ggplot2::labs(title = "Semivariogram of the marginal residuals",
                  subtitle = .wrap("Half the mean squared difference of two residuals of one subject; model value over the same pairs"),
                  x = "Time lag", y = "Semivariance", caption = .cap(d)) +
    theme_lmmlab()
}

.p_acf <- function(d) {
  a <- d$acf
  ggplot2::ggplot(a, ggplot2::aes(.data$lag, .data$acf)) +
    ggplot2::geom_hline(yintercept = 0, colour = "grey40") +
    ggplot2::geom_col(fill = .col_point, width = 0.5) +
    ggplot2::geom_line(ggplot2::aes(y = .data$bound), colour = .col_model, linetype = "dashed") +
    ggplot2::geom_line(ggplot2::aes(y = -.data$bound), colour = .col_model, linetype = "dashed") +
    ggplot2::scale_x_continuous(breaks = a$lag) +
    ggplot2::labs(title = "Autocorrelation of the decorrelated residuals",
                  subtitle = .wrap("Pooled within-subject lag correlation; dashed: approximate 95% bounds"),
                  x = "Lag (observations)", y = "Autocorrelation", caption = .cap(d)) +
    theme_lmmlab()
}

.p_blup_qq <- function(d) {
  b <- d$ranef
  a <- do.call(rbind, lapply(setdiff(names(b), "subject"), function(n) data.frame(term = n, value = b[[n]])))
  ggplot2::ggplot(a, ggplot2::aes(sample = .data$value)) +
    ggplot2::geom_qq_line(colour = .col_model) + ggplot2::geom_qq(colour = .col_point, alpha = 0.8) +
    ggplot2::facet_wrap(ggplot2::vars(.data$term), scales = "free") +
    ggplot2::labs(title = "Normal QQ plot of the predicted random effects", x = "Standard normal quantile",
                  y = "Predicted random effect", caption = .cap(d)) +
    theme_lmmlab()
}

.p_blup_pairs <- function(d) {
  b <- d$ranef; nm <- setdiff(names(b), "subject")[1:2]
  a <- data.frame(x = b[[nm[1L]]], y = b[[nm[2L]]], subject = b$subject)
  ggplot2::ggplot(a, ggplot2::aes(.data$x, .data$y)) +
    ggplot2::geom_hline(yintercept = 0, colour = "grey70") + ggplot2::geom_vline(xintercept = 0, colour = "grey70") +
    ggplot2::geom_point(colour = .col_point, alpha = 0.8) +
    ggplot2::labs(title = "Predicted random effects", x = nm[1L], y = nm[2L], caption = .cap(d)) +
    theme_lmmlab()
}

.p_obs_pred <- function(d) {
  r <- d$residuals
  ggplot2::ggplot(r, ggplot2::aes(.data$fitted, .data$observed)) +
    ggplot2::geom_abline(intercept = 0, slope = 1, colour = .col_model) +
    ggplot2::geom_point(alpha = 0.45, colour = .col_point) +
    ggplot2::labs(title = "Observed against fitted", subtitle = "Fitted: population-level mean (random effects at zero)",
                  x = "Fitted value", y = "Observed value", caption = .cap(d)) +
    theme_lmmlab()
}

.p_profiles <- function(d) {
  r <- d$residuals; has_g <- "group" %in% names(r)
  r$grp <- if (has_g) as.character(r$group) else "all"
  key <- paste(r$grp, r$time)
  m <- stats::aggregate(cbind(observed, fitted) ~ grp + time, data = r, FUN = mean)
  p <- ggplot2::ggplot(r, ggplot2::aes(.data$time, .data$observed)) +
    ggplot2::geom_line(ggplot2::aes(group = .data$subject), colour = "grey70", alpha = 0.5, linewidth = 0.3) +
    ggplot2::geom_line(data = m, ggplot2::aes(y = .data$fitted, colour = "model mean"), linewidth = 1) +
    ggplot2::geom_point(data = m, ggplot2::aes(y = .data$observed, colour = "observed mean"), size = 2) +
    ggplot2::scale_colour_manual(values = c(`model mean` = .col_model, `observed mean` = .col_point), name = NULL) +
    ggplot2::labs(title = "Individual profiles with observed and model means", x = if (all(is.na(r$visit))) "Time" else "Visit",
                  y = "Response", caption = .cap(d)) +
    theme_lmmlab()
  if (!all(is.na(r$visit))) {
    ax <- unique(r[, c("time", "visit")]); ax <- ax[order(ax$time), ]
    p <- p + ggplot2::scale_x_continuous(breaks = ax$time, labels = ax$visit)
  }
  if (has_g) p <- p + ggplot2::facet_wrap(ggplot2::vars(.data$grp))
  p
}

.heat <- function(mat, panel) {
  lv <- rownames(mat)
  data.frame(panel = panel, row = factor(rep(lv, times = length(lv)), levels = rev(lv)),
             col = factor(rep(lv, each = length(lv)), levels = lv), value = as.numeric(mat))
}

.p_cov_heatmap <- function(d, cor = FALSE) {
  cc <- d$cov_compare
  m <- cc$model; e <- cc$empirical
  if (cor) { m <- stats::cov2cor(m); e <- stats::cov2cor(ifelse(is.na(e), 0, e)) }
  a <- rbind(.heat(m, "model"), .heat(e, "empirical"))
  a$label <- ifelse(is.na(a$value), "", formatC(a$value, format = "f", digits = if (cor) 2L else 1L))
  a$panel <- factor(a$panel, levels = c("model", "empirical"))
  ggplot2::ggplot(a, ggplot2::aes(.data$col, .data$row, fill = .data$value)) +
    ggplot2::geom_tile(colour = "white") +
    {if (nlevels(a$col) <= 8L) ggplot2::geom_text(ggplot2::aes(label = .data$label), size = 3)} +
    ggplot2::scale_fill_gradient2(low = "#2C6E9E", mid = "white", high = .col_model, midpoint = 0, na.value = "grey90",
                                  limits = if (cor) c(-1, 1) else NULL, name = if (cor) "correlation" else "covariance") +
    ggplot2::facet_wrap(ggplot2::vars(.data$panel)) +
    ggplot2::labs(title = if (cor) "Correlation by visit: model and empirical" else "Covariance by visit: model and empirical",
                  subtitle = .wrap("Model: mean of the implied matrix over the subjects with both visits. Empirical: mean product of the marginal residuals."),
                  x = NULL, y = NULL, caption = .cap(d)) +
    theme_lmmlab() + ggplot2::theme(panel.grid = ggplot2::element_blank())
}
.p_cor_heatmap <- function(d) .p_cov_heatmap(d, cor = TRUE)

.p_cov_diff <- function(d) {
  cc <- d$cov_compare
  a <- .heat(cc$empirical - cc$model, "difference")
  a$label <- ifelse(is.na(a$value), "", formatC(a$value, format = "f", digits = 2L))
  lim <- max(abs(a$value), na.rm = TRUE)
  ggplot2::ggplot(a, ggplot2::aes(.data$col, .data$row, fill = .data$value)) +
    ggplot2::geom_tile(colour = "white") +
    {if (nlevels(a$col) <= 8L) ggplot2::geom_text(ggplot2::aes(label = .data$label), size = 3)} +
    ggplot2::scale_fill_gradient2(low = "#2C6E9E", mid = "white", high = .col_model, midpoint = 0, limits = c(-lim, lim),
                                  na.value = "grey90", name = "empirical - model") +
    ggplot2::labs(title = "Empirical minus model covariance by visit",
                  subtitle = .wrap(sprintf("Largest absolute difference %.2f (%.1f%% of the largest model covariance); its own colour scale.", cc$max_abs_diff, 100 * cc$rel_diff)),
                  x = NULL, y = NULL, caption = .cap(d)) +
    theme_lmmlab() + ggplot2::theme(panel.grid = ggplot2::element_blank())
}

.subject_mats <- function(d, subject) {
  m <- lmm_cov_matrices(d$fit)
  s <- if (is.null(subject)) names(m)[which.max(vapply(m, function(z) nrow(z$V), 1L))] else subject
  if (!s %in% names(m)) .abort("Unknown subject.", "lmmlab_bad_arg")
  list(subject = s, z = m[[s]])
}
.lab_mat <- function(M) { n <- nrow(M); nm <- if (is.null(rownames(M))) as.character(seq_len(n)) else rownames(M); dimnames(M) <- list(nm, nm); M }

.p_matrices <- function(d, subject = NULL) {
  sm <- .subject_mats(d, subject); z <- sm$z
  parts <- if (is.null(d$fit$spec$ranef)) list(.heat(.lab_mat(z$V), "V = R (marginal)"))
           else list(.heat(.lab_mat(z$R), "R (residual)"), .heat(.lab_mat(z$V), "V = Z G Z' + R"))
  a <- do.call(rbind, parts); a$panel <- factor(a$panel, levels = unique(a$panel))
  a$label <- formatC(a$value, format = "f", digits = 1L)
  ggplot2::ggplot(a, ggplot2::aes(.data$col, .data$row, fill = .data$value)) +
    ggplot2::geom_tile(colour = "white") +
    {if (nlevels(a$col) <= 8L) ggplot2::geom_text(ggplot2::aes(label = .data$label), size = 3)} +
    ggplot2::scale_fill_gradient2(low = "#2C6E9E", mid = "white", high = .col_model, midpoint = 0, name = "covariance") +
    ggplot2::facet_wrap(ggplot2::vars(.data$panel)) +
    ggplot2::labs(title = paste0("Covariance matrices of subject ", sm$subject), x = NULL, y = NULL, caption = .cap(d)) +
    theme_lmmlab() + ggplot2::theme(panel.grid = ggplot2::element_blank())
}

.p_G_matrix <- function(d) {
  G <- .lab_mat(d$fit$varcomp$G)
  a <- .heat(G, "G"); a$label <- formatC(a$value, format = "f", digits = 2L)
  ggplot2::ggplot(a, ggplot2::aes(.data$col, .data$row, fill = .data$value)) +
    ggplot2::geom_tile(colour = "white") + ggplot2::geom_text(ggplot2::aes(label = .data$label), size = 3.5) +
    ggplot2::scale_fill_gradient2(low = "#2C6E9E", mid = "white", high = .col_model, midpoint = 0, name = "covariance") +
    ggplot2::labs(title = "Covariance matrix of the random effects (G)", x = NULL, y = NULL, caption = .cap(d)) +
    theme_lmmlab() + ggplot2::theme(panel.grid = ggplot2::element_blank())
}

.p_influence <- function(d) {
  i <- d$influence; i$index <- seq_len(nrow(i)); thr <- 4 / nrow(i)
  ggplot2::ggplot(i, ggplot2::aes(.data$index, .data$cook_beta)) +
    ggplot2::geom_hline(yintercept = thr, colour = .col_model, linetype = "dashed", linewidth = 0.7) +
    ggplot2::geom_segment(ggplot2::aes(xend = .data$index, yend = 0), colour = "grey60") +
    ggplot2::geom_point(ggplot2::aes(colour = .data$flag), size = 1.8) +
    ggplot2::geom_text(data = i[i$flag %in% TRUE, ], ggplot2::aes(label = .data$subject), vjust = -0.7, size = 3, check_overlap = TRUE) +
    ggplot2::scale_colour_manual(values = c(`FALSE` = .col_point, `TRUE` = .col_model), guide = "none") +
    ggplot2::labs(title = "Influence of subjects on the fixed effects",
                  subtitle = "Cook's distance from leaving one subject out; dashed: 4 / number of subjects",
                  x = "Subject (sorted)", y = "Cook's distance", caption = .cap(d)) +
    theme_lmmlab()
}

.diag_plots <- function() {
  list(
    resid_fitted = list(title = "Residuals against fitted values", build = .p_resid_fitted, need = function(d) NULL),
    qq = list(title = "QQ plot of decorrelated residuals", build = .p_qq, need = function(d) NULL),
    hist = list(title = "Histogram of decorrelated residuals", build = .p_hist, need = function(d) NULL),
    resid_visit = list(title = "Standardised residuals by visit", build = .p_resid_visit, need = function(d) NULL),
    variogram = list(title = "Semivariogram", build = .p_variogram,
                     need = function(d) if (!nrow(d$variogram)) "no within-subject pairs" else NULL),
    acf = list(title = "Autocorrelation of decorrelated residuals", build = .p_acf,
               need = function(d) if (!nrow(d$acf)) "no subject has two observations" else NULL),
    blup_qq = list(title = "QQ plot of random effects", build = .p_blup_qq,
                   need = function(d) if (is.null(d$ranef)) "the model has no random effects" else NULL),
    blup_pairs = list(title = "Random effects scatter", build = .p_blup_pairs,
                      need = function(d) if (is.null(d$ranef) || ncol(d$ranef) < 3L) "needs a model with two random-effect terms" else NULL),
    obs_pred = list(title = "Observed against fitted", build = .p_obs_pred, need = function(d) NULL),
    profiles = list(title = "Profiles with model means", build = .p_profiles, need = function(d) NULL),
    cov_heatmap = list(title = "Covariance by visit, model and empirical", build = .p_cov_heatmap,
                       need = function(d) if (is.null(d$cov_compare)) "needs a visit factor and per-subject matrices" else NULL),
    cor_heatmap = list(title = "Correlation by visit, model and empirical", build = .p_cor_heatmap,
                       need = function(d) if (is.null(d$cov_compare)) "needs a visit factor and per-subject matrices" else NULL),
    cov_diff = list(title = "Empirical minus model covariance", build = .p_cov_diff,
                    need = function(d) if (is.null(d$cov_compare)) "needs a visit factor and per-subject matrices" else NULL),
    matrices = list(title = "R and V of one subject", build = .p_matrices, need = function(d) NULL),
    G_matrix = list(title = "Covariance matrix of the random effects", build = .p_G_matrix,
                    need = function(d) if (is.null(d$fit$varcomp$G)) "the model has no random effects" else NULL),
    influence = list(title = "Influence of subjects", build = .p_influence,
                     need = function(d) if (is.null(d$influence)) paste0("influence was not run (", d$influence_note, ")") else NULL)
  )
}

#' Diagnostic plots
#'
#' `lmm_plot()` returns one ggplot2 plot of a diagnosis; `lmm_plots()` returns every plot that
#' applies to the model as a named list; `plot()` draws them. Nothing is drawn as a side effect of
#' building. Available names: `resid_fitted`, `qq`, `hist`, `resid_visit`, `variogram`, `acf`,
#' `blup_qq`, `blup_pairs`, `obs_pred`, `profiles`, `cov_heatmap`, `cor_heatmap`, `cov_diff`, `matrices`, `G_matrix`,
#' `influence`. A plot that does not apply (for example `blup_qq` for a marginal model) is refused
#' with the reason.
#'
#' @param x An `lmm_diagnosis`.
#' @param which Plot name(s).
#' @param ... Further arguments of the plot (`matrices`: `subject`).
#' @return A ggplot object; a named list of them for `lmm_plots()`.
#' @export
lmm_plot <- function(x, which, ...) {
  if (!inherits(x, "lmm_diagnosis")) .abort("`x` must be an lmm_diagnosis (see lmm_diagnose()).", "lmmlab_bad_arg")
  reg <- .diag_plots()
  if (!is.character(which) || length(which) != 1L || !which %in% names(reg)) {
    .abort(paste0("Unknown plot. Available: ", paste(names(reg), collapse = ", "), "."), "lmmlab_bad_arg")
  }
  why <- reg[[which]]$need(x)
  if (!is.null(why)) .abort(paste0("Plot '", which, "' is not available: ", why, "."), "lmmlab_not_available")
  if (identical(which, "matrices")) reg[[which]]$build(x, ...) else reg[[which]]$build(x)
}

#' @rdname lmm_plot
#' @export
lmm_plots <- function(x) {
  if (!inherits(x, "lmm_diagnosis")) .abort("`x` must be an lmm_diagnosis (see lmm_diagnose()).", "lmmlab_bad_arg")
  reg <- .diag_plots()
  ok <- names(reg)[vapply(reg, function(r) is.null(r$need(x)), NA)]
  stats::setNames(lapply(ok, function(n) lmm_plot(x, n)), ok)
}

#' @rdname lmm_plot
#' @export
plot.lmm_diagnosis <- function(x, which = NULL, ...) {
  pl <- if (is.null(which)) lmm_plots(x) else stats::setNames(lapply(which, function(w) lmm_plot(x, w)), which)
  for (p in pl) print(p)
  invisible(pl)
}

#' Dot plot of the criterion differences of a comparison
#'
#' One panel per comparison group: the ranked candidates by criterion difference from the best one,
#' the corridor shaded and the recommended model marked.
#'
#' @param x An `lmm_compare`.
#' @param ... unused.
#' @return A ggplot object.
#' @export
plot.lmm_compare <- function(x, ...) {
  t <- x$table[!is.na(x$table$rank), ]
  if (!nrow(t)) .abort("No ranked candidates to plot.", "lmmlab_not_available")
  t$label <- paste0(t$job, "  ", t$structure)
  t$label <- stats::reorder(factor(paste(t$group, t$label)), -t$delta)
  gl <- stats::setNames(paste0(x$groups$group, ": ", x$groups$engine, "\n", x$groups$family, ", ", x$groups$estimation), x$groups$group)
  ggplot2::ggplot(t, ggplot2::aes(.data$delta, .data$label)) +
    ggplot2::annotate("rect", xmin = -Inf, xmax = x$corridor, ymin = -Inf, ymax = Inf, fill = "grey82", alpha = 0.7) +
    ggplot2::geom_vline(xintercept = x$corridor, colour = "grey50", linetype = "dotted") +
    ggplot2::geom_point(ggplot2::aes(shape = .data$recommended, colour = .data$recommended), size = 2.8) +
    ggplot2::geom_text(ggplot2::aes(label = formatC(.data$delta, format = "f", digits = 1L)), hjust = -0.35, size = 3, colour = "grey30") +
    ggplot2::scale_shape_manual(values = c(`FALSE` = 16, `TRUE` = 17), guide = "none") +
    ggplot2::scale_colour_manual(values = c(`FALSE` = .col_point, `TRUE` = .col_model), guide = "none") +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.02, 0.12))) +
    ggplot2::scale_y_discrete(labels = function(z) sub("^g[0-9]+ ", "", z)) +
    ggplot2::facet_grid(rows = ggplot2::vars(.data$group), scales = "free_y", space = "free_y", labeller = ggplot2::labeller(group = gl)) +
    ggplot2::labs(title = paste0("Candidates by ", x$criterion, " difference from the best model"),
                  subtitle = .wrap(paste0("Shaded: within ", x$corridor, " units of the best (a convention, not a test). Triangle: recommended.")),
                  x = paste0(x$criterion, " - minimum in the group"), y = NULL) +
    theme_lmmlab() + ggplot2::theme(strip.text.y = ggplot2::element_text(angle = 0))
}
