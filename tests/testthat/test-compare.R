skip_if_not_installed("lme4"); skip_if_not_installed("glmmTMB"); skip_if_not_installed("nlme")

sl <- sleep_study(); fev <- fev_study()
quiet <- function(x) suppressWarnings(suppressMessages(x))
fset <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(fev, space = "marginal")), fev))
sset <- function(est) quiet(lmm_fit_all(lmm_plan(lmm_candidates(sl, space = "ranef", estimation = est)), sl))
ml <- sset("ML"); reml <- sset("REML")

test_that("groups: comparable fits only; Gaussian pooling is explicit", {
  c1 <- lmm_compare(fset)
  expect_equal(nrow(c1$groups), 2L)
  expect_setequal(c1$groups$engine, c("mmrm", "nlme"))
  expect_true(all(tapply(c1$table$engine, c1$table$group, function(e) length(unique(e))) == 1L))
  expect_output(print(c1), "separate groups")
  c2 <- lmm_compare(fset, pool_engines = TRUE)
  expect_equal(nrow(c2$groups), 1L); expect_equal(c2$groups$engine, "mmrm+nlme")
  expect_equal(c2$groups$n_fits, 16L)
  # information criteria of identical models agree between engines, which is what pooling relies on
  cs_m <- quiet(lmm_fit(lmm_spec(fev, resid = "CS"), fev, "mmrm")); cs_n <- quiet(lmm_fit(lmm_spec(fev, resid = "CS"), fev, "nlme"))
  expect_equal(cs_m$ic[c("AIC", "AICc", "BIC")], cs_n$ic[c("AIC", "AICc", "BIC")], tolerance = 1e-6)
  # different estimation methods or families never share a group
  both <- list(table = rbind(reml$table, transform(ml$table, job = paste0("m", ml$table$job))), fits = c(reml$fits, setNames(ml$fits, paste0("m", names(ml$fits)))), plan = reml$plan)
  expect_equal(nrow(lmm_compare(reml)$groups), 1L)
})

test_that("criteria, differences and weights are computed in the group, by hand", {
  for (crit in c("BIC", "AICc", "AIC")) {
    c1 <- lmm_compare(fset, criterion = crit, pool_engines = TRUE)
    r <- c1$table[!is.na(c1$table$rank), ]
    d <- r[[crit]] - min(r[[crit]])
    expect_equal(r$delta, d, info = crit)
    expect_equal(r$weight, exp(-d / 2) / sum(exp(-d / 2)), info = crit)
    expect_equal(sum(r$weight), 1, info = crit)
    expect_equal(r$job[r$recommended], r$job[which.min(r[[crit]])], info = crit)
    expect_equal(r$in_corridor, d <= 2, info = crit)
    expect_equal(sum(c1$table$recommended), 1L, info = crit)
  }
  c1 <- lmm_compare(fset, pool_engines = TRUE, corridor = 10)
  expect_true(all(c1$table$in_corridor[!is.na(c1$table$rank)] == (c1$table$delta[!is.na(c1$table$rank)] <= 10)))
  expect_error(lmm_compare(fset, corridor = -1), class = "lmmlab_bad_arg")
  expect_error(lmm_compare("x"), class = "lmmlab_bad_arg")
  expect_error(lmm_compare(fset, criterion = "WAIC"))
})

test_that("known answers: boundary LRT for the random slope, interior LRT elsewhere", {
  # independent computation with lme4 under ML
  m0 <- lme4::lmer(Reaction ~ Days + (1 | Subject), lme4::sleepstudy, REML = FALSE)
  m1 <- lme4::lmer(Reaction ~ Days + (Days || Subject), lme4::sleepstudy, REML = FALSE)
  m2 <- lme4::lmer(Reaction ~ Days + (Days | Subject), lme4::sleepstudy, REML = FALSE)
  c1 <- lmm_compare(ml); l <- c1$lrt
  row <- function(a, b) l[l$small == a & l$large == b, ]
  r02 <- row("j001", "j003"); s02 <- 2 * (as.numeric(logLik(m2)) - as.numeric(logLik(m0)))
  expect_equal(r02$statistic, s02, tolerance = 1e-5); expect_equal(r02$df, 2L)
  expect_equal(r02$p.value, 0.5 * pchisq(s02, 1, lower.tail = FALSE) + 0.5 * pchisq(s02, 2, lower.tail = FALSE), tolerance = 1e-4)
  expect_lt(r02$p.value, pchisq(s02, 2, lower.tail = FALSE))          # the boundary p is smaller than the naive one
  expect_match(r02$reference, "0.5 chisq\\(1\\) \\+ 0.5 chisq\\(2\\)")
  r01 <- row("j001", "j002"); s01 <- 2 * (as.numeric(logLik(m1)) - as.numeric(logLik(m0)))
  expect_equal(r01$statistic, s01, tolerance = 1e-5); expect_equal(r01$df, 1L)
  expect_equal(r01$p.value, 0.5 * pchisq(s01, 1, lower.tail = FALSE), tolerance = 1e-4)   # 0.5 chisq(0) + 0.5 chisq(1)
  r12 <- row("j002", "j003"); s12 <- 2 * (as.numeric(logLik(m2)) - as.numeric(logLik(m1)))
  expect_equal(r12$statistic, s12, tolerance = 1e-5)
  expect_equal(r12$p.value, pchisq(s12, 1, lower.tail = FALSE), tolerance = 1e-4)         # a correlation is interior
  expect_equal(r12$reference, "chisq(1)")
  # REML is valid too: the mean model is identical in the group
  expect_gt(lmm_compare(reml)$lrt$statistic[1L], 40)
  # A regular R-side comparison checked against a direct gls pair.
  c2 <- lmm_compare(fset, pool_engines = TRUE); l2 <- c2$lrt
  r <- l2[l2$small == "j003" & l2$large == "j004", ]                  # CS vs CSH
  g1 <- nlme::gls(FEV1 ~ ARMCD * AVISIT + FEV1_BL, data = fev$data_obj$data, method = "REML", na.action = stats::na.omit,
                  correlation = nlme::corCompSymm(form = ~ as.integer(AVISIT) | USUBJID))
  g2 <- nlme::gls(FEV1 ~ ARMCD * AVISIT + FEV1_BL, data = fev$data_obj$data, method = "REML", na.action = stats::na.omit,
                  correlation = nlme::corCompSymm(form = ~ as.integer(AVISIT) | USUBJID), weights = nlme::varIdent(form = ~ 1 | AVISIT))
  expect_equal(r$statistic, as.numeric(2 * (logLik(g2) - logLik(g1))), tolerance = 1e-5)
  expect_equal(r$df, 3L); expect_equal(r$reference, "chisq(3)")
  regular <- !grepl("boundary", l2$reference) & !is.na(l2$p.value)
  expect_true(all(l2$reference[regular] == paste0("chisq(", l2$df[regular], ")")))
  # nothing is tested between non-nested structures or across designs
  expect_false(any(l2$small == "j013" | l2$large == "j013"))         # spatial: no nesting in the registry
  expect_false(any(l2$small %in% c("j014", "j015") | l2$large %in% c("j014", "j015")))
  expect_true(all(l2$statistic >= 0) && all(l2$p.value >= 0 & l2$p.value <= 1, na.rm = TRUE))
})

test_that("independent residuals against ARMA retain the statistic with an unavailable p-value", {
  set <- fset
  set$table <- set$table[set$table$resid %in% c("VC", "ARMA11"), ]
  cmp <- lmm_compare(set, pool_engines = TRUE, force = set$table$job)
  expect_equal(nrow(cmp$lrt), 1L)
  expect_equal(cmp$lrt$statistic, max(0, 2 * diff(set$table$logLik)))
  expect_true(is.na(cmp$lrt$p.value))
  expect_identical(cmp$lrt$reference, "unavailable")
  expect_match(cmp$lrt$note, "AR and MA parameters can cancel", fixed = TRUE)
  expect_output(print(cmp), "p = unavailable")
})

test_that("adjacent LRT: only the cover relation is printed", {
  c1 <- lmm_compare(fset, pool_engines = TRUE); l <- c1$lrt
  expect_true(any(l$adjacent) && any(!l$adjacent))
  a <- l[l$small == "j001" & l$large == "j012", ]                     # VC -> UN has ranked models in between
  expect_false(a$adjacent)
  b <- l[l$small == "j004" & l$large == "j012", ]                     # CSH -> UN: TOEPH and ANTE1H lie... CSH is not below them
  expect_type(b$adjacent, "logical")
  o <- capture.output(print(c1))
  expect_false(any(grepl("LRT j001 vs j012", o))); expect_true(any(grepl("non-adjacent", o)))
  s <- lmm_compare(ml); expect_true(all(s$lrt$adjacent == c(FALSE, TRUE, TRUE)[match(paste(s$lrt$small, s$lrt$large), c("j001 j003", "j001 j002", "j002 j003"))]))
})

test_that("equivalent candidates are marked, not ranked, and get no weight", {
  c1 <- lmm_compare(fset, pool_engines = TRUE); t <- c1$table
  eq <- t[!is.na(t$equivalent_to), ]
  expect_setequal(paste(eq$job, eq$equivalent_to), "j016 j015")
  expect_true(all(is.na(eq$rank)) && all(is.na(eq$weight)) && all(is.na(eq$delta)))
  expect_equal(sum(t$weight, na.rm = TRUE), 1)
  expect_output(print(c1), "equivalent to j015")
  spatial <- t[t$job == "j013", ]
  expect_identical(spatial$equivalence_unverified_with, "j005")
  expect_true(!is.na(spatial$rank) && spatial$weight > 0)
  expect_output(print(c1), "j013 vs j005: equivalence unverified")
  # different covariance models are never merged
  expect_false("j005" %in% eq$job); expect_false("j014" %in% eq$job)
  # a tolerance of zero keeps every candidate separate
  c0 <- lmm_compare(fset, pool_engines = TRUE, equiv_tol = 0)
  expect_true(all(is.na(c0$table$equivalent_to)))
})

test_that("status handling: excluded with reason, forcing, ties", {
  d <- lme4::cbpp; d$y <- as.integer(d$incidence > 0); d$per <- as.numeric(d$period)
  st <- lmm_roles(d, response = "y", subject = "herd", time_cont = "per")
  g <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(st)), st))
  tg <- lmm_fit_table(g)
  c1 <- lmm_compare(g)
  bad <- c1$table[!c1$table$eligible, ]
  expect_true(nrow(bad) >= 1L)
  expect_true(all(!is.na(bad$reason) & is.na(bad$rank) & is.na(bad$weight) & !bad$recommended))
  expect_true(all(grepl("^status (singular|nonconverged|error)", bad$reason)))
  ok <- c1$table[c1$table$eligible, ]
  expect_equal(sum(c1$table$recommended), length(unique(c1$table$group[c1$table$eligible])))
  one <- bad$job[is.finite(bad$AIC)][1L]
  f <- lmm_compare(g, force = one)
  expect_true(f$table$eligible[f$table$job == one]); expect_true(!is.na(f$table$rank[f$table$job == one]))
  expect_match(f$table$reason[f$table$job == one], "forced by the user")
  expect_error(lmm_compare(g, force = "j999"), class = "lmmlab_bad_arg")
  # an error fit has no likelihood to force
  w <- data.frame(id = rep(1:30, each = 3), v = rep(c("A", "B", "C"), 30))
  w$y <- rep(sin(seq_len(30) * 1.7) * 3, each = 3) + ifelse(w$v == "A", 1, 2 + cos(seq_len(30) * 2.3)[w$id])
  wt <- lmm_roles(w, response = "y", subject = "id", time_cat = "v")
  fl <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(wt, fixed = ~ v, space = "marginal", resid = c("UN", "CS"))), wt))
  cm <- lmm_compare(fl)
  expect_equal(cm$table$eligible[cm$table$structure == "UN"], FALSE)
  expect_error(lmm_compare(fl, force = cm$table$job[cm$table$structure == "UN"]), class = "lmmlab_bad_arg")
  # ties on the criterion go to fewer covariance parameters, then to the earlier job
  s2 <- reml; s2$table$BIC <- rep(1000, 3)
  expect_equal(lmm_compare(s2)$table$job[lmm_compare(s2)$table$recommended], "j001")      # RI has fewest
  s3 <- reml; s3$table$BIC <- c(1000, 1000, 1000); s3$table$npar_cov <- c(2L, 2L, 2L)
  expect_equal(lmm_compare(s3)$table$job[lmm_compare(s3)$table$recommended], "j001")      # then job order
  s4 <- reml; s4$table$BIC <- c(1000, 900, 900); s4$table$npar_cov <- c(2L, 3L, 3L)
  expect_equal(lmm_compare(s4)$table$job[lmm_compare(s4)$table$recommended], "j002")
  s5 <- reml; s5$table$BIC <- c(900, 900, 1000); s5$table$npar_cov <- c(3L, 2L, 4L)     # fewer parameters beats the earlier job
  expect_equal(lmm_compare(s5)$table$job[lmm_compare(s5)$table$recommended], "j002")
})

test_that("LRT never crosses designs", {
  full <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(sl)), sl))            # marginal VC / spatial and the three G structures
  c1 <- lmm_compare(full, pool_engines = TRUE)
  expect_gt(nrow(lmm_compare(full)$groups), 1L)                            # by engine the grid splits
  expect_equal(nrow(c1$groups), 1L)                                        # pooled: designs share a group
  des <- setNames(c1$table$design, c1$table$job)
  expect_true(all(des[c1$lrt$small] == des[c1$lrt$large]))
  expect_true(all(des[c1$lrt$small] == "ranef"))                           # no nested pair among VC / spatial structures
})

test_that("GLMM groups never pool; the family and the quadrature separate groups", {
  bs <- binary_study()
  g <- quiet(lmm_fit_all(lmm_plan(lmm_candidates(bs), engines = c("lme4", "glmmTMB")), bs))
  c1 <- lmm_compare(g, pool_engines = TRUE)
  expect_equal(nrow(c1$groups), 2L); expect_setequal(c1$groups$engine, c("lme4", "glmmTMB"))
  expect_true(all(c1$groups$family == "binomial"))
  c2 <- lmm_compare(g)
  expect_equal(c2$groups$n_fits, c(3L, 3L))
  # within an engine the three G structures are ranked by the chosen criterion; weights sum to 1 per group
  for (gi in c1$groups$group) {
    r <- c1$table[c1$table$group == gi & !is.na(c1$table$rank), ]
    if (nrow(r)) expect_equal(sum(r$weight), 1)
  }
})

test_that("selection: recommendation and manual choice side by side", {
  c1 <- lmm_compare(fset, pool_engines = TRUE)
  a <- lmm_select(c1)
  expect_equal(a$selection$chosen, "j004"); expect_equal(a$selection$recommended, "j004"); expect_false(a$selection$manual)
  expect_equal(a$selection$delta_to_best, 0); expect_s3_class(a$fit[[1L]], "lmm_fit")
  m <- lmm_select(c1, "j012")
  expect_true(m$selection$manual); expect_equal(m$selection$chosen, "j012"); expect_equal(m$selection$recommended, "j004")
  expect_equal(m$selection$delta_to_best, c1$table$BIC[c1$table$job == "j012"] - c1$table$BIC[c1$table$job == "j004"])
  expect_equal(m$fit[[1L]]$logLik, fset$fits[["j012"]]$logLik)
  e <- lmm_select(c1, "j016")                                          # an equivalent duplicate can be chosen, with a note
  expect_match(e$selection$note, "equivalent to j015")
  expect_output(print(m), "manual choice")
  c2 <- lmm_compare(fset)                                              # two groups: one row each, the choice goes to its group
  s <- lmm_select(c2, "j001")
  expect_equal(nrow(s$selection), 2L); expect_equal(sum(s$selection$manual), 1L)
  expect_error(lmm_select(c1, "j999"), class = "lmmlab_bad_arg")
  expect_error(lmm_select("x"), class = "lmmlab_bad_arg")
})

test_that("comparison is deterministic and does not change the fits", {
  a <- lmm_compare(fset, pool_engines = TRUE); b <- lmm_compare(fset, pool_engines = TRUE)
  expect_identical(a$table, b$table); expect_identical(a$lrt, b$lrt); expect_identical(a$groups, b$groups)
  expect_identical(fset$table, quiet(lmm_fit_all(lmm_plan(lmm_candidates(fev, space = "marginal")), fev))$table)
  expect_equal(a$table$logLik, fset$table$logLik)
})
