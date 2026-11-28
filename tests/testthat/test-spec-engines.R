# Engine grounding for lmm_code(): the generated code is EXECUTED and compared across engines
# and against hand-written calls. Slow (several minutes): opt in with LMMLAB_ENGINE_TESTS=1.
skip_if_not(identical(Sys.getenv("LMMLAB_ENGINE_TESTS"), "1"), "set LMMLAB_ENGINE_TESTS=1 to run")
for (p in c("mmrm", "nlme", "lme4", "glmmTMB")) skip_if_not_installed(p)

run_code <- function(spec, engine, data) {
  env <- new.env(parent = globalenv()); env$data <- data
  eval(parse(text = unclass(lmm_code(spec, engine))), env)
  env$fit
}
ll_of <- function(f) as.numeric(logLik(f))
beta_of <- function(f) {
  b <- if (inherits(f, "glmmTMB")) glmmTMB::fixef(f)$cond
       else if (inherits(f, "merMod")) lme4::fixef(f)
       else if (inherits(f, "lme")) nlme::fixef(f)
       else stats::coef(f)
  b[order(names(b))]
}
fits_for <- function(spec, data) {
  ok <- spec$engines$engine[spec$engines$status != "unsupported"]
  stats::setNames(lapply(ok, function(e) suppressWarnings(suppressMessages(run_code(spec, e, data)))), ok)
}
expect_agree <- function(fits, tol_ll = 1e-6, tol_b = 1e-3, info = "", loglik = TRUE) {
  expect_gte(length(fits), 2L)
  ll <- vapply(fits, ll_of, numeric(1))
  if (loglik) expect_equal(unname(ll), rep(unname(ll[1L]), length(ll)), tolerance = tol_ll, info = paste(info, "logLik", paste(names(ll), collapse = "/")))
  b1 <- beta_of(fits[[1L]])
  for (k in names(fits)[-1L]) expect_equal(beta_of(fits[[k]]), b1, tolerance = tol_b, info = paste(info, "fixed effects", k))
}

fev <- fev_study(); fd <- fev$data_obj$data

test_that("marginal Gaussian: generated code gives the same model in mmrm, gls and glmmTMB", {
  for (rs in c("UN", "CSH", "AR1", "ARH1", "CS", "VC")) {
    sp <- lmm_spec(fev, resid = rs)
    f <- fits_for(sp, fd)
    expect_gte(length(f), 2L, label = rs)
    expect_agree(f, info = rs)
    if (rs != "VC") for (e in names(f)) {
      npar_cov <- switch(e, mmrm = length(f[[e]]$theta_est),
                         nlme = attr(logLik(f[[e]]), "df") - length(coef(f[[e]])),
                         glmmTMB = attr(logLik(f[[e]]), "df") - length(glmmTMB::fixef(f[[e]])$cond))
      expect_equal(unname(npar_cov), lmm_cov_npar(rs, 4L), info = paste(rs, e))
    }
  }
})

test_that("marginal: ML, other df methods, covariates, spatial structure and mmrm-only structures", {
  expect_agree(fits_for(lmm_spec(fev, resid = "UN", estimation = "ML"), fd), info = "UN ML")
  kr <- run_code(lmm_spec(fev, df_method = "Kenward-Roger"), "mmrm", fd)
  expect_equal(ll_of(kr), ll_of(run_code(lmm_spec(fev), "mmrm", fd)), tolerance = 1e-8)
  st2 <- lmm_roles(fev, covariates = c("SEX", "WEIGHT"))
  expect_agree(fits_for(lmm_spec(st2, resid = "CSH"), fd), info = "covariates")
  expect_agree(fits_for(lmm_spec(lmm_roles(fev, time_cat = "AVISIT"), resid = "SP_EXP"), fd), info = "SP_EXP")
  # ante-dependence and Toeplitz exist in mmrm (and TOEP in glmmTMB); compare where two engines exist
  expect_agree(fits_for(lmm_spec(fev, resid = "TOEP"), fd), info = "TOEP")
  expect_agree(fits_for(lmm_spec(fev, resid = "TOEPH"), fd), info = "TOEPH")
  an <- fits_for(lmm_spec(fev, resid = "ANTE1H"), fd)
  expect_equal(names(an), "mmrm"); expect_true(is.finite(ll_of(an$mmrm)))
})

sl <- sleep_study(); sd <- sl$data_obj$data
test_that("random effects Gaussian: lme4, lme and glmmTMB agree", {
  for (g in c("RI", "RI_SLOPE_UN")) {
    f <- fits_for(lmm_spec(sl, ranef = g), sd)
    expect_equal(sort(names(f)), c("glmmTMB", "lme4", "nlme"), info = g)
    expect_agree(f, tol_ll = 1e-5, info = g)
  }
  # RI_SLOPE_DIAG: REML puts the intercept SD on the boundary (0.02); glmmTMB then returns a
  # non-positive-definite Hessian and logLik NA. lme4 and lme agree; under ML all three agree.
  f <- fits_for(lmm_spec(sl, ranef = "RI_SLOPE_DIAG"), sd)
  expect_agree(f[c("lme4", "nlme")], tol_ll = 1e-5, info = "RI_SLOPE_DIAG REML")
  expect_false(isTRUE(f$glmmTMB$sdr$pdHess))
  expect_true(is.na(ll_of(f$glmmTMB)))
  expect_agree(fits_for(lmm_spec(sl, ranef = "RI_SLOPE_DIAG", estimation = "ML"), sd), tol_ll = 1e-5,
               info = "RI_SLOPE_DIAG ML")
  expect_equal(ll_of(run_code(lmm_spec(sl, ranef = "RI"), "lme4", sd)), -893.2325, tolerance = 1e-6)  # known REML value
})

test_that("mixed G + R (nlme) runs exactly the intended model", {
  sp <- lmm_spec(sl, resid = "SP_EXP", ranef = "RI")
  got <- run_code(sp, "nlme", sd)
  ref <- nlme::lme(Reaction ~ Days, data = sd, random = ~ 1 | Subject,
                   correlation = nlme::corExp(form = ~ Days | Subject), method = "REML")
  expect_equal(ll_of(got), ll_of(ref), tolerance = 1e-10)
  expect_equal(unname(beta_of(got)), unname(beta_of(ref)), tolerance = 1e-8)
  s2 <- lmm_roles(sl, time_cat = "Days")
  got2 <- run_code(lmm_spec(s2, resid = "AR1", ranef = "RI"), "nlme", sd)
  sd2 <- sd; sd2$.v <- as.integer(factor(sd2$Days))
  ref2 <- nlme::lme(Reaction ~ Days, data = sd2, random = ~ 1 | Subject,
                    correlation = nlme::corAR1(form = ~ .v | Subject), method = "REML")
  expect_equal(ll_of(got2), ll_of(ref2), tolerance = 1e-10)
})

test_that("GLMM: binomial, Gamma, poisson, nbinom2, beta", {
  bs <- binary_study(); bd <- bs$data_obj$data
  expect_gt(mean(bd$slow), 0.05); expect_lt(mean(bd$slow), 0.95)
  f <- fits_for(lmm_spec(bs), bd)
  expect_equal(sort(names(f)), c("glmmTMB", "lme4"))
  expect_agree(f, tol_ll = 1e-3, tol_b = 5e-3, info = "binomial RI")
  a10 <- run_code(lmm_spec(bs, nagq = 10), "lme4", bd)
  ref <- lme4::glmer(slow ~ Days + (1 | Subject), data = bd, family = binomial(link = "logit"), nAGQ = 10)
  expect_equal(ll_of(a10), ll_of(ref), tolerance = 1e-10)
  expect_false(isTRUE(all.equal(ll_of(a10), ll_of(f$lme4), tolerance = 1e-8)))   # nAGQ is honoured
  # Gamma: coefficients agree, but logLik differs between engines (lme4 -863.97, glmmTMB -866.02;
  # dispersion estimates differ) -> information criteria are never compared across engines.
  gm <- fits_for(lmm_spec(sl, family = "Gamma", ranef = "RI_SLOPE_UN"), sd)
  expect_agree(gm, tol_b = 5e-3, info = "Gamma", loglik = FALSE)
  expect_gt(abs(ll_of(gm$lme4) - ll_of(gm$glmmTMB)), 1)
  cs <- count_study(); cd <- cs$data_obj$data
  expect_agree(fits_for(lmm_spec(cs, family = "poisson", fixed = ~ YEAR + HEIGHT), cd), tol_ll = 1e-3, tol_b = 5e-3, info = "poisson")
  nb <- fits_for(lmm_spec(cs, family = "nbinom2", fixed = ~ YEAR + HEIGHT), cd)
  expect_equal(sort(names(nb)), c("glmmTMB", "lme4"))
  expect_lt(abs(ll_of(nb$lme4) - ll_of(nb$glmmTMB)), 0.5)   # glmer.nb alternates theta; glmmTMB is joint (not identical by design)
  d <- lme4::cbpp; d$prop <- (d$incidence + 0.5) / (d$size + 1); d$per <- as.numeric(d$period)
  bt <- lmm_spec(lmm_roles(d, response = "prop", subject = "herd", time_cont = "per"))
  fb <- fits_for(bt, d)
  expect_equal(names(fb), "glmmTMB"); expect_true(is.finite(ll_of(fb$glmmTMB)))
})

test_that("same column as time_cat and time_cont: visit factor helper column works", {
  s <- lmm_roles(sl, time_cat = "Days")
  sp <- lmm_spec(s, resid = "UN", time = "cat")
  f <- fits_for(sp, sd)
  expect_gte(length(f), 2L)
  expect_agree(f, info = "same-column time")
})
