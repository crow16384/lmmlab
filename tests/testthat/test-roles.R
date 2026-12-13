test_that("explicit roles produce a clean study on balanced data", {
  st <- roles_ok()
  expect_s3_class(st, "lmm_study")
  expect_false(lmm_has_errors(st))
  expect_equal(st$profile$n_subjects, 12L)
  expect_equal(st$profile$n_obs, 48L)
  expect_identical(st$profile$time_levels, paste0("V", 1:4))
  expect_identical(st$profile$pattern_table$pattern, "XXXX")
  expect_equal(unname(st$profile$subject_classes[["complete"]]), 12L)
  expect_true(st$profile$equal_spacing)
  expect_equal(unname(st$profile$obs_per_subject), c(4, 4, 4))
})

test_that("roles update on an existing study; NULL clears", {
  st <- roles_ok()
  st2 <- lmm_roles(st, covariates = "BASE", baseline = NULL)
  expect_identical(st2$roles$covariates, "BASE")
  expect_true(is.na(st2$roles$baseline))
  expect_identical(st2$roles$group, "ARMCD")                # untouched
  expect_error(lmm_roles(st, nonsense = "x"), class = "lmmlab_bad_roles")
  expect_error(lmm_roles(st, cluster_outer = "SITE"), class = "lmmlab_bad_roles")
  expect_error(lmm_roles(st, weights = "WGT"), class = "lmmlab_bad_roles")
  expect_error(lmm_roles(st, "x"), class = "lmmlab_bad_roles")
  expect_error(lmm_roles(st, response = c("a", "b")), class = "lmmlab_bad_roles")
})

test_that("time_cont and time_cat may share one column; other conflicts error", {
  d <- make_long()
  ok <- lmm_roles(d, response = "AVAL", subject = "USUBJID", time_cat = "AVISIT", time_cont = "AVISIT")
  expect_false("R005" %in% codes(ok))
  bad <- lmm_roles(d, response = "AVAL", subject = "USUBJID", time_cat = "AVISIT", group = "AVISIT")
  expect_true("R005" %in% codes(bad))
  expect_null(bad$profile)                                   # blocked
})

test_that("proposal picks roles by name/type, deterministically", {
  d <- make_long(); d$SEX <- rep(c("F", "M"), length.out = nrow(d))
  st <- lmm_propose_roles(d)
  expect_identical(st$roles$subject, "USUBJID")
  expect_identical(st$roles$time_cat, "AVISIT")
  expect_identical(st$roles$time_cont, "VISITN")
  expect_identical(st$roles$response, "AVAL")
  expect_identical(st$roles$group, "ARMCD")
  expect_identical(st$roles$baseline, "BASE")
  expect_identical(attr(st$roles, "source"), "proposed")
  expect_true("SEX" %in% attr(st$roles, "covariate_candidates"))
  expect_identical(format(lmm_propose_roles(d)$roles), format(st$roles))
})

test_that("proposal does not guess what it cannot match", {
  d <- data.frame(a = rep(1:6, each = 3), b = rep(1:3, 6), c = rnorm(18))
  st <- lmm_propose_roles(d)
  expect_true(is.na(st$roles$subject))
  expect_true("R002" %in% codes(st))
})

test_that("proposal works on reference data", {
  skip_if_not_installed("nlme")
  o <- as.data.frame(nlme::Orthodont)
  o$Subject <- as.character(o$Subject)
  st <- lmm_propose_roles(o)
  expect_identical(st$roles$subject, "Subject")
  expect_identical(st$roles$time_cont, "age")
  skip_if_not_installed("mmrm")
  f <- mmrm::fev_data
  sf <- lmm_propose_roles(f)
  expect_identical(sf$roles$subject, "USUBJID")
  expect_identical(sf$roles$time_cat, "AVISIT")
  expect_identical(sf$roles$group, "ARMCD")
  expect_identical(sf$roles$baseline, "FEV1_BL")
})
