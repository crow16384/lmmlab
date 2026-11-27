cap_path <- function() system.file("capability", "capability-matrix.csv", package = "lmmlab")

test_that("engine map and capability matrix reconcile in BOTH directions (gaussian R-side cells)", {
  skip_if_not(nzchar(cap_path()), "capability matrix not installed")
  cap <- utils::read.csv(cap_path(), stringsAsFactors = FALSE)
  A <- cap[cap$model == "A_marginal_fev", , drop = FALSE]
  en <- .registry()$engines
  en <- en[en$engine != "lme4", , drop = FALSE]
  supported <- c("ok", "ok_with_messages", "nonconverged")   # fit produced; flag kept separately
  # registry -> capability
  for (k in seq_len(nrow(en))) {
    cell <- A[A$structure == en$id[k] & A$engine == en$probe_engine[k], , drop = FALSE]
    info <- paste(en$id[k], en$engine[k])
    switch(en$status[k],
      native = , emulated = {
        expect_equal(nrow(cell), 1L, info = info)
        expect_true(cell$status %in% supported, info = info)
        expect_true(is.finite(cell$logLik), info = info)
      },
      unsupported = {
        expect_equal(nrow(cell), 1L, info = info)
        expect_equal(cell$status, "unsupported_by_design", info = info)
      },
      unprobed = expect_equal(nrow(cell), 0L, info = info))
  }
  # capability -> registry (no probed cell may be missing from the registry)
  ids <- lmm_cov_list()$id
  alias <- c(CAR1 = "SP_EXP")      # nlme corCAR1 = exp(-d/range) family, same logLik as corExp
  engine_of <- c(mmrm = "mmrm", nlme_gls = "nlme", glmmTMB = "glmmTMB", lme4 = "lme4")
  for (k in seq_len(nrow(A))) {
    id <- A$structure[k]
    if (id %in% names(alias) || A$engine[k] == "lme4") next      # alias / wildcard rows handled below
    expect_true(id %in% ids, info = paste("capability cell not in registry:", id, A$engine[k]))
    r <- en[en$id == id & en$engine == engine_of[[A$engine[k]]], ]
    expect_equal(nrow(r), 1L, info = paste(id, A$engine[k]))
    expect_equal(r$status %in% c("native", "emulated"), A$status[k] %in% supported,
                 info = paste(id, A$engine[k]))
  }
  # lme4: probed as unsupported for R-side structures
  expect_true(any(cap$engine == "lme4" & cap$structure == "ALL_R_STRUCTURES" &
                  cap$status == "unsupported_by_design"))
  # CAR1 is registered as an alias of SP_EXP: probed logLik must equal corExp
  ll <- function(s, e) A$logLik[A$structure == s & A$engine == e]
  expect_equal(ll("CAR1", "nlme_gls"), ll("SP_EXP", "nlme_gls"), tolerance = 1e-8)
})

test_that("probed cross-engine logLik agreement is recorded in the matrix", {
  skip_if_not(nzchar(cap_path()), "capability matrix not installed")
  cap <- utils::read.csv(cap_path(), stringsAsFactors = FALSE)
  A <- cap[cap$model == "A_marginal_fev" & is.finite(cap$logLik), , drop = FALSE]
  for (id in unique(A$structure)) {
    ll <- A$logLik[A$structure == id]
    if (length(ll) > 1L) expect_lt(max(ll) - min(ll), 5e-3, label = paste("logLik spread", id))
  }
})
