# Atlas of covariance structures: pure functions, no Shiny -------------------------------
# The atlas turns the parameters of a structure into the matrix it implies. It calls the registry
# (lmm_cov_matrix) and invents nothing: the layout of theta is the one of the registry, that is the
# standard deviation(s) first, then the correlation parameters.

# Layout of theta for p visits: number of standard deviations and the labels of the other parameters
.atlas_layout <- function(id, p) {
  cv <- lmm_cov(id)
  n_sd <- if (isTRUE(cv$hetero)) p else 1L
  k <- cv$npar(p) - n_sd
  kind <- cv$kind
  lab <- if (k <= 0L) character()
    else if (kind %in% c("cs", "ar1")) "correlation \u03c1"
    else if (kind == "toep") paste0("correlation at lag ", seq_len(k))
    else if (kind == "ante") paste0("correlation of visits ", seq_len(k), " and ", seq_len(k) + 1L)
    else if (kind == "arma") c("autoregressive \u03c6", "moving average \u03b8")
    else if (grepl("^sp_", kind)) "range (in time units)"
    else paste0("parameter ", seq_len(k))
  list(n_sd = n_sd, k = k, labels = lab, kind = kind, hetero = isTRUE(cv$hetero), un = identical(kind, "un"))
}

# Slider limits of the correlation-type parameters
.atlas_range <- function(id, p, times) {
  ly <- .atlas_layout(id, p)
  if (!ly$k) return(NULL)
  lo <- hi <- numeric(ly$k)
  if (ly$kind == "arma") { lo <- c(0, -0.9); hi <- c(0.95, 0.9) }
  else if (grepl("^sp_", ly$kind)) { lo <- 0.1; hi <- max(1, diff(range(times))) * 2 }
  else { lo[] <- -0.95; hi[] <- 0.95 }
  list(lo = lo, hi = hi, start = utils::tail(lmm_cov_start(id, times, 1), ly$k))
}

# Parameter vector from the controls: sd (first visit), sd_step (change of the sd per visit, heterogeneous
# structures only) and the correlation-type parameters
.atlas_theta <- function(id, p, sd, sd_step, pars) {
  ly <- .atlas_layout(id, p)
  s <- if (ly$n_sd == 1L) sd else pmax(sd + sd_step * (seq_len(p) - 1L), 0.05)
  c(s, if (ly$k) pars)
}

# Matrices of a structure; errors become readable messages
# Returns list(ok, message, cov, cor, theta, times)
.atlas_matrices <- function(id, p, times, sd = 1, sd_step = 0, pars = NULL) {
  ly <- .atlas_layout(id, p)
  if (is.null(pars) && ly$k) pars <- .atlas_range(id, p, times)$start
  theta <- .atlas_theta(id, p, sd, sd_step, pars)
  m <- tryCatch(lmm_cov_matrix(id, theta, times), error = function(e) conditionMessage(e))
  if (!is.matrix(m)) return(list(ok = FALSE, message = m, theta = theta, times = times))
  dimnames(m) <- list(format(times), format(times))
  list(ok = TRUE, message = NULL, cov = m, cor = stats::cov2cor(m), theta = theta, times = times)
}

# Long data frame of a matrix for the heat map
.atlas_long <- function(m, what) {
  g <- expand.grid(row = seq_len(nrow(m)), col = seq_len(ncol(m)))
  data.frame(what = what, row = g$row, col = g$col, value = m[cbind(g$row, g$col)],
             rowlab = rownames(m)[g$row], collab = colnames(m)[g$col])
}

.atlas_plot_matrix <- function(a) {
  d <- rbind(.atlas_long(a$cov, "Covariance"), .atlas_long(a$cor, "Correlation"))
  d$what <- factor(d$what, levels = c("Covariance", "Correlation"))
  d$label <- formatC(d$value, format = "f", digits = 2L)
  big <- a$cov[1L] > 0
  ggplot2::ggplot(d, ggplot2::aes(.data$col, .data$row, fill = .data$value)) +
    ggplot2::geom_tile(colour = "white") +
    ggplot2::geom_text(ggplot2::aes(label = .data$label), size = 3.2, colour = "grey10") +
    ggplot2::facet_wrap(ggplot2::vars(.data$what), scales = "free") +
    ggplot2::scale_y_reverse(breaks = seq_len(nrow(a$cov)), labels = rownames(a$cov)) +
    ggplot2::scale_x_continuous(breaks = seq_len(ncol(a$cov)), labels = colnames(a$cov), position = "top") +
    ggplot2::scale_fill_gradient2(low = "#2C6E9E", mid = "white", high = "#D95F02", midpoint = 0, guide = "none") +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_lmmlab() + ggplot2::theme(panel.grid = ggplot2::element_blank())
}

# Correlation of the first visit with every later one, against the time distance
.atlas_plot_decay <- function(a) {
  t <- a$times
  d <- data.frame(distance = t - t[1L], correlation = a$cor[1L, ])
  ggplot2::ggplot(d, ggplot2::aes(.data$distance, .data$correlation)) +
    ggplot2::geom_hline(yintercept = 0, colour = "grey60") +
    ggplot2::geom_line(colour = .col_model, linewidth = 0.7) +
    ggplot2::geom_point(colour = .col_model, size = 2.4) +
    ggplot2::scale_y_continuous(limits = c(min(-0.1, d$correlation), 1)) +
    ggplot2::labs(x = "Time distance from the first visit", y = "Correlation with the first visit",
                  title = "How the correlation falls with the distance") +
    theme_lmmlab()
}
