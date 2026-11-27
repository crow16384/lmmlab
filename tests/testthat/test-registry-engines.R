# Engine grounding: the syntax stored in the registry is EXECUTED on mmrm::fev_data and
# compared across engines. Slow (tens of fits): opt in with LMMLAB_ENGINE_TESTS=1.
skip_if_not(identical(Sys.getenv("LMMLAB_ENGINE_TESTS"), "1"), "set LMMLAB_ENGINE_TESTS=1 to run")
skip_if_not_installed("mmrm"); skip_if_not_installed("glmmTMB"); skip_if_not_installed("nlme")

d <- fev_long()
p <- 4L
fx <- "FEV1 ~ ARMCD * AVISIT"

fit_cell <- function(row) {
  syn <- fill_syntax(row$syntax)
  text <- switch(row$engine,
    mmrm = paste0("mmrm::mmrm(", fx, " + ", syn, ", data = d)"),
    nlme = {
      args <- sub("^gls\\((.*)\\)$", "\\1", syn)
      paste0("gls(", fx, ", data = d, method = 'REML'", if (nzchar(args)) paste0(", ", args), ")")
    },
    glmmTMB = paste0("glmmTMB::glmmTMB(", fx, " + ", syn, ", data = d, ", row$args, ", REML = TRUE)"))
  env <- list2env(list(d = d), parent = if (row$engine == "nlme") asNamespace("nlme") else globalenv())
  suppressWarnings(suppressMessages(eval(parse(text = text), env)))
}
cov_df <- function(fit, engine) switch(engine,
  mmrm = length(fit$theta_est),
  nlme = attr(logLik(fit), "df") - length(stats::coef(fit)),
  glmmTMB = attr(logLik(fit), "df") - length(glmmTMB::fixef(fit)$cond))

en <- .registry()$engines
en <- en[en$status %in% c("native", "emulated"), , drop = FALSE]
fits <- lapply(seq_len(nrow(en)), function(k) tryCatch(fit_cell(en[k, ]), error = function(e) e))
names(fits) <- paste(en$id, en$engine)

test_that("every executable registry cell fits", {
  for (nm in names(fits)) expect_false(inherits(fits[[nm]], "error"), info = paste(nm, if (inherits(fits[[nm]], "error")) conditionMessage(fits[[nm]])))
})

test_that("covariance parameter counts match the engines (p = 4)", {
  for (k in seq_len(nrow(en))) {
    f <- fits[[k]]; if (inherits(f, "error")) next
    expect_equal(cov_df(f, en$engine[k]), lmm_cov_npar(en$id[k], p), info = names(fits)[k])
  }
})

test_that("REML logLik agrees across engines for the same structure", {
  for (id in unique(en$id)) {
    ix <- which(en$id == id & !vapply(fits, inherits, logical(1), "error"))
    if (length(ix) < 2L) next
    ll <- vapply(ix, function(i) as.numeric(logLik(fits[[i]])), numeric(1))
    expect_equal(unname(ll), rep(unname(ll[1L]), length(ll)), tolerance = 1e-6,
                 info = paste(id, paste(en$engine[ix], collapse = "/")))
  }
})

test_that("mmrm fitted covariance lies in the registry family (index-based structures)", {
  for (k in which(en$engine == "mmrm")) {
    spec <- spec_of(en$id[k])
    if (spec$requires != "visit_index" || inherits(fits[[k]], "error")) next
    S <- unname(as.matrix(fits[[k]]$cov))
    expect_equal(lmm_cov_matrix(spec$id, theta_of(spec, S), seq_len(p)), S, tolerance = 1e-6,
                 info = spec$id)
  }
})

test_that("name traps recorded in the registry are real: glmmTMB cs / toep are heterogeneous", {
  sds <- function(id) unname(diag(as.matrix(glmmTMB::VarCorr(fits[[paste(id, "glmmTMB")]])$cond[[1L]])))
  const <- function(v) isTRUE(all.equal(v, rep(v[1L], length(v)), tolerance = 1e-3))
  expect_false(const(sds("CSH")));   expect_true(const(sds("CS")))      # cs = CSH, homcs = CS
  expect_false(const(sds("TOEPH"))); expect_true(const(sds("TOEP")))    # toep = TOEPH, homtoep = TOEP
})
