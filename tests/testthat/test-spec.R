test_that("defaults for a Gaussian study with a visit factor are explicit and recorded", {
  sp <- lmm_spec(fev_study())
  expect_s3_class(sp, "lmm_spec")
  expect_equal(c(sp$design, sp$resid, sp$family, sp$estimation, sp$time$term),
               c("marginal", "UN", "gaussian", "REML", "cat"))
  expect_equal(sp$fixed$formula, "FEV1 ~ ARMCD * AVISIT + FEV1_BL")
  expect_equal(sp$time$levels, c("VIS1", "VIS2", "VIS3", "VIS4"))
  expect_true(any(grepl("resid = UN", sp$defaults)))
  expect_equal(setNames(sp$engines$status, sp$engines$engine),
               c(mmrm = "native", nlme = "emulated", lme4 = "unsupported", glmmTMB = "native"))
  expect_output(print(sp), "defaults applied")
  expect_equal(lmm_spec_engines(sp, installed = FALSE), sp$engines)
  expect_true(all(c("engine", "status", "note", "version") %in% names(lmm_spec_engines(sp))))
})

test_that("hash: deterministic, independent of how options were reached, sensitive to content", {
  st <- fev_study()
  a <- lmm_spec(st)
  b <- lmm_spec(st, family = "gaussian", design = "marginal", resid = "UN", time = "cat")
  expect_equal(a$hash, b$hash)
  expect_equal(a$hash, lmm_spec(fev_study())$hash)
  expect_false(a$hash == lmm_spec(st, resid = "AR1")$hash)
  expect_false(a$hash == lmm_spec(st, estimation = "ML")$hash)
  expect_false(a$hash == lmm_spec(st, interaction = FALSE)$hash)
  expect_false(a$hash == lmm_spec(st, df_method = "Kenward-Roger")$hash)
  d2 <- mmrm::fev_data; d2$FEV1[1] <- d2$FEV1[1] + 1       # different data -> different study hash
  expect_false(a$hash == lmm_spec(lmm_roles(lmm_propose_roles(d2), response = "FEV1"))$hash)
})

test_that("the mean-model builder follows the roles and the options", {
  st <- fev_study()
  f <- function(...) lmm_spec(st, ...)$fixed$formula
  expect_equal(f(interaction = FALSE), "FEV1 ~ ARMCD + AVISIT + FEV1_BL")
  expect_equal(f(baseline_by_time = TRUE), "FEV1 ~ ARMCD * AVISIT + FEV1_BL + FEV1_BL:AVISIT")
  expect_equal(f(time = "cont"), "FEV1 ~ ARMCD * VISITN + FEV1_BL")
  st2 <- lmm_roles(st, covariates = c("SEX", "WEIGHT"))
  expect_equal(lmm_spec(st2)$fixed$formula, "FEV1 ~ ARMCD * AVISIT + FEV1_BL + SEX + WEIGHT")
  # user formulas: one-sided gets the response, two-sided must match it
  expect_equal(f(fixed = ~ ARMCD + AVISIT), "FEV1 ~ ARMCD + AVISIT")
  expect_equal(f(fixed = FEV1 ~ AVISIT * SEX), "FEV1 ~ AVISIT * SEX")
  expect_equal(lmm_spec(st, fixed = ~ ARMCD)$fixed$source, "user")
  expect_error(f(fixed = FEV1 ~ ARMCD + (1 | USUBJID)), class = "lmmlab_spec_fixed")
  expect_error(f(fixed = OTHER ~ ARMCD), class = "lmmlab_spec_fixed")
  expect_error(f(fixed = ~ ARMCD + NOPE), class = "lmmlab_spec_fixed")
  # non-syntactic names are back-ticked
  d <- lme4::sleepstudy; names(d) <- c("Reaction time", "Days", "Subject")
  s3 <- lmm_roles(d, response = "Reaction time", subject = "Subject", time_cont = "Days")
  expect_equal(lmm_spec(s3)$fixed$formula, "`Reaction time` ~ Days")
})

test_that("design resolution", {
  st <- fev_study()
  expect_equal(lmm_spec(st, ranef = "RI")$design, "ranef")
  expect_equal(lmm_spec(st, resid = "AR1", ranef = "RI")$design, "mixed")
  expect_equal(lmm_spec(st, resid = "CS")$design, "marginal")
  sp <- lmm_spec(sleep_study())                       # no time_cat -> ranef + RI
  expect_equal(c(sp$design, sp$ranef, sp$time$term), c("ranef", "RI", "cont"))
  expect_equal(setNames(sp$engines$status, sp$engines$engine),
               c(mmrm = "unsupported", nlme = "native", lme4 = "native", glmmTMB = "native"))
  mx <- lmm_spec(sleep_study(), resid = "SP_EXP", ranef = "RI")
  expect_equal(mx$design, "mixed")
  expect_equal(mx$engines$engine[mx$engines$status != "unsupported"], "nlme")
  expect_match(mx$engines$note[mx$engines$engine == "glmmTMB"], "nlme only")
  # spatial marginal uses time_cont and is available in mmrm, gls and glmmTMB
  s2 <- lmm_spec(lmm_roles(fev_study(), time_cat = "AVISIT"), resid = "SP_EXP")
  expect_true(all(s2$engines$status[s2$engines$engine != "lme4"] != "unsupported"))
  # structures that engines lack are reported per engine
  tp <- lmm_spec(st, resid = "TOEP")
  expect_equal(setNames(tp$engines$status, tp$engines$engine)[["nlme"]], "unsupported")
  expect_match(tp$engines$note[tp$engines$engine == "nlme"], "Toeplitz")
})

test_that("invalid combinations fail early with a reason", {
  st <- fev_study(); sl <- sleep_study()
  expect_error(lmm_spec(st, family = "binomial"), class = "lmmlab_spec_family")
  expect_error(lmm_spec(st, family = "nope"), class = "lmmlab_spec_family")
  expect_error(lmm_spec(st, link = "logit"), class = "lmmlab_spec_family")
  expect_error(lmm_spec(count_study()), class = "lmmlab_spec_family")        # counts: user must choose
  expect_error(lmm_spec(binary_study(), family = "gaussian"), class = "lmmlab_spec_family")
  expect_error(lmm_spec(binary_study(), design = "marginal"), class = "lmmlab_spec_design")
  expect_error(lmm_spec(st, design = "marginal", ranef = "RI"), class = "lmmlab_spec_design")
  expect_error(lmm_spec(st, design = "ranef", resid = "AR1"), class = "lmmlab_spec_design")
  expect_error(lmm_spec(st, design = "mixed", ranef = "RI"), class = "lmmlab_spec_design")
  expect_error(lmm_spec(sl, resid = "AR1"), class = "lmmlab_spec_resid")      # needs a visit factor
  expect_error(lmm_spec(lmm_roles(st, time_cont = NULL), resid = "SP_EXP"), class = "lmmlab_spec_resid")
  expect_error(lmm_spec(lmm_roles(st, time_cont = NULL), ranef = "RI_SLOPE_UN"), class = "lmmlab_spec_ranef")
  expect_error(lmm_spec(st, resid = "NOPE"), class = "lmmlab_spec_resid")
  expect_error(lmm_spec(sl, ranef = "NOPE"), class = "lmmlab_spec_ranef")
  expect_error(lmm_spec(sl, time = "cat"), class = "lmmlab_spec_time")
  expect_error(lmm_spec(st, estimation = "REML", family = "gaussian", df_method = "x"), class = "lmmlab_spec_estimation")
  expect_error(lmm_spec(binary_study(), estimation = "REML"), class = "lmmlab_spec_estimation")
  expect_error(lmm_spec(binary_study(), df_method = "Satterthwaite"), class = "lmmlab_spec_estimation")
  expect_error(lmm_spec(sl, nagq = 5), class = "lmmlab_spec_estimation")
  expect_error(lmm_spec(binary_study(), ranef = "RI_SLOPE_UN", nagq = 5), class = "lmmlab_spec_estimation")
  expect_error(lmm_spec(lmm_roles(lme4::sleepstudy)), class = "lmmlab_spec_study")   # blocking errors
  expect_error(lmm_spec("x"), class = "lmmlab_spec_study")
})

test_that("GLMM specs: family tables, links, engines", {
  b <- lmm_spec(binary_study())
  expect_equal(c(b$design, b$family, b$link, b$estimation, b$ranef), c("ranef", "binomial", "logit", "ML", "RI"))
  expect_equal(setNames(b$engines$status, b$engines$engine),
               c(mmrm = "unsupported", nlme = "unsupported", lme4 = "native", glmmTMB = "native"))
  expect_match(b$engines$note[b$engines$engine == "nlme"], "quasi-likelihood")
  expect_equal(lmm_spec(binary_study(), link = "probit")$link, "probit")
  expect_equal(lmm_spec(binary_study(), ranef = "RI", nagq = 10)$nagq, 10L)
  cs <- count_study()
  expect_equal(lmm_spec(cs, family = "poisson")$link, "log")
  expect_equal(lmm_spec(cs, family = "nbinom2")$family, "nbinom2")
  gm <- lmm_spec(sleep_study(), family = "Gamma")
  expect_equal(gm$link, "log")
  # beta: glmmTMB only
  d <- lme4::cbpp; d$prop <- (d$incidence + 0.5) / (d$size + 1); d$per <- as.numeric(d$period)
  bt <- lmm_spec(lmm_roles(d, response = "prop", subject = "herd", time_cont = "per"))
  expect_equal(bt$family, "beta")
  expect_equal(bt$engines$engine[bt$engines$status != "unsupported"], "glmmTMB")
})

test_that("generated code: exact text for representative specs", {
  code <- lmm_code(lmm_spec(fev_study()), "mmrm")
  expect_equal(unclass(code)[3:10], c(
    "data[[\"USUBJID\"]] <- factor(data[[\"USUBJID\"]])",
    "data[[\"AVISIT\"]] <- factor(data[[\"AVISIT\"]], levels = c(\"VIS1\", \"VIS2\", \"VIS3\", \"VIS4\"))",
    "fit <- mmrm::mmrm(",
    "  formula = FEV1 ~ ARMCD * AVISIT + FEV1_BL + us(AVISIT | USUBJID),",
    "  data = data,",
    "  reml = TRUE,",
    "  control = mmrm::mmrm_control(method = \"Satterthwaite\")",
    ")"))
  gl <- unclass(lmm_code(lmm_spec(fev_study(), resid = "CSH"), "glmmTMB"))
  expect_true("  formula = FEV1 ~ ARMCD * AVISIT + FEV1_BL + cs(0 + AVISIT | USUBJID)," %in% gl)
  expect_true("  dispformula = ~ 0" %in% gl)
  expect_true("  REML = TRUE," %in% gl)
  gl2 <- unclass(lmm_code(lmm_spec(fev_study(), resid = "CS"), "glmmTMB"))
  expect_true(any(grepl("homcs(0 + AVISIT | USUBJID)", gl2, fixed = TRUE)))   # math CS, not glmmTMB `cs`
  gl3 <- unclass(lmm_code(lmm_spec(fev_study(), resid = "TOEP"), "glmmTMB"))
  expect_true(any(grepl("homtoep(0 + AVISIT | USUBJID)", gl3, fixed = TRUE)))
  nl <- unclass(lmm_code(lmm_spec(fev_study(), resid = "ARH1"), "nlme"))
  expect_true("  correlation = nlme::corAR1(form = ~ .lmm_index | USUBJID)," %in% nl)
  expect_true("  weights = nlme::varIdent(form = ~ 1 | AVISIT)," %in% nl)
  expect_true("data$.lmm_index <- as.integer(data[[\"AVISIT\"]])" %in% nl)
  expect_true(any(grepl("order(data[[\"USUBJID\"]], data$.lmm_index)", nl, fixed = TRUE)))
  vc <- unclass(lmm_code(lmm_spec(fev_study(), resid = "VC"), "nlme"))
  expect_false(any(grepl("correlation", vc)))
  sl <- sleep_study()
  expect_true("  formula = Reaction ~ Days + (Days || Subject)," %in% unclass(lmm_code(lmm_spec(sl, ranef = "RI_SLOPE_DIAG"), "lme4")))
  expect_true("  random = ~ Days | Subject," %in% unclass(lmm_code(lmm_spec(sl, ranef = "RI_SLOPE_UN"), "nlme")))
  expect_true("  random = list(Subject = nlme::pdDiag(~ Days))," %in% unclass(lmm_code(lmm_spec(sl, ranef = "RI_SLOPE_DIAG"), "nlme")))
  mx <- unclass(lmm_code(lmm_spec(sl, resid = "SP_EXP", ranef = "RI"), "nlme"))
  expect_true("  correlation = nlme::corExp(form = ~ Days | Subject)," %in% mx)
  expect_true("  random = ~ 1 | Subject," %in% mx)
  b <- unclass(lmm_code(lmm_spec(binary_study()), "lme4"))
  expect_true("  family = binomial(link = \"logit\")" %in% b)
  expect_true(any(grepl("lme4::glmer(", b, fixed = TRUE)))
  b10 <- unclass(lmm_code(lmm_spec(binary_study(), nagq = 10), "lme4"))
  expect_true("  nAGQ = 10" %in% b10); expect_true("  family = binomial(link = \"logit\")," %in% b10)
  expect_true(any(grepl("glmer.nb", unclass(lmm_code(lmm_spec(count_study(), family = "nbinom2"), "lme4")))))
  expect_true("  family = glmmTMB::nbinom2(link = \"log\")" %in% unclass(lmm_code(lmm_spec(count_study(), family = "nbinom2"), "glmmTMB")))
  expect_false(any(grepl("REML", unclass(lmm_code(lmm_spec(count_study(), family = "poisson"), "glmmTMB")))))
})

test_that("time_cat and time_cont naming one column get a separate visit factor", {
  s <- lmm_roles(lme4::sleepstudy, response = "Reaction", subject = "Subject", time_cont = "Days", time_cat = "Days")
  sp <- lmm_spec(s, resid = "AR1")
  expect_equal(sp$time$vis_var, ".lmm_visit")
  expect_equal(sp$fixed$formula, "Reaction ~ .lmm_visit")
  code <- unclass(lmm_code(sp, "mmrm"))
  expect_true(any(grepl("data[[\".lmm_visit\"]] <- factor(data[[\"Days\"]]", code, fixed = TRUE)))
  expect_true(any(grepl("ar1(.lmm_visit | Subject)", code, fixed = TRUE)))
})

test_that("a character binary response is recoded explicitly", {
  s <- lme4::sleepstudy; s$yn <- ifelse(s$Reaction > 290, "yes", "no")
  code <- unclass(lmm_code(lmm_spec(lmm_roles(s, response = "yn", subject = "Subject", time_cont = "Days")), "lme4"))
  expect_true(any(grepl("second level \\(sorted\\) is coded 1", code)))
  expect_true(any(grepl("data[[\"yn\"]] <- as.integer(factor(", code, fixed = TRUE)))
})

test_that("generated code is syntactically valid for every supported engine of a spec grid", {
  specs <- list(
    lmm_spec(fev_study()), lmm_spec(fev_study(), resid = "AR1"), lmm_spec(fev_study(), resid = "TOEPH", estimation = "ML"),
    lmm_spec(fev_study(), resid = "ANTE1"), lmm_spec(fev_study(), resid = "SP_GAU"),
    lmm_spec(sleep_study()), lmm_spec(sleep_study(), ranef = "RI_SLOPE_UN"),
    lmm_spec(sleep_study(), resid = "SP_LIN", ranef = "RI_SLOPE_DIAG"),
    lmm_spec(binary_study()), lmm_spec(count_study(), family = "poisson"),
    lmm_spec(count_study(), family = "nbinom2", fixed = ~ YEAR + HEIGHT),
    lmm_spec(sleep_study(), family = "Gamma", ranef = "RI_SLOPE_UN"))
  for (sp in specs) {
    set <- lmm_code(sp)
    expect_gt(length(set), 0L)
    for (k in names(set)) {
      expect_error(parse(text = unclass(set[[k]])), NA, info = paste(sp$design, sp$family, k))
      expect_equal(attr(set[[k]], "spec_hash"), sp$hash)
    }
  }
  expect_output(print(lmm_code(specs[[1L]])), "engine: glmmTMB")
})

test_that("lmm_code reports unsupported and unknown engines", {
  sp <- lmm_spec(fev_study())
  expect_error(lmm_code(sp, "lme4"), class = "lmmlab_spec_engine")
  expect_error(lmm_code(sp, "sas"), class = "lmmlab_bad_arg")
  expect_error(lmm_code("x"), class = "lmmlab_bad_spec")
  expect_error(lmm_code(lmm_spec(binary_study()), "nlme"), "quasi-likelihood")
})

test_that("registry tables for families and G structures are consistent", {
  fam <- lmm_family_list()
  expect_false(anyDuplicated(fam$family) > 0)
  for (i in seq_len(nrow(fam))) {
    expect_true(fam$default_link[i] %in% strsplit(fam$links[i], ";")[[1L]])
    types <- strsplit(fam$types[i], ";")[[1L]]
    expect_true(all(types %in% c("binary", "integer_nonneg", "proportion", "positive_continuous", "continuous")))
  }
  expect_true(all(fam[fam$family != "gaussian", c("mmrm", "nlme")] == "-"))
  g <- lmm_ranef_list(); ge <- .ranef_engine_tbl()
  expect_equal(nrow(ge), nrow(g) * 4L)
  expect_false(anyDuplicated(ge[c("id", "engine")]) > 0)
  expect_true(all(ge$status[ge$engine == "mmrm"] == "unsupported"))
  expect_true(all(nzchar(ge$syntax[ge$status != "unsupported"])))
  expect_true(all(setdiff(unlist(strsplit(g$direct_super, ";")), "") %in% g$id))
})
