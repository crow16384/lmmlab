test_that("issue catalogue is well-formed and unique", {
  cat_ <- .issue_catalog()
  expect_false(anyDuplicated(cat_$code) > 0L)
  expect_true(all(cat_$severity %in% .severity_levels))
  expect_error(.new_issue("X999"), class = "lmmlab_internal_error")
})

test_that("catalogue and emitted codes reconcile in both directions", {
  d <- make_long()
  emitted <- character()
  grab <- function(st) emitted <<- union(emitted, codes(st))
  # D001, D002, D004, D005, D006, D007
  grab(lmm_roles(data.frame(), response = "y"))
  dd <- rbind(d, d[1, ]); dd$K <- 1; dd$ALLNA <- NA_real_; dd$`bad name` <- seq_len(nrow(dd))
  grab(lmm_roles(dd, response = "AVAL", subject = "USUBJID", time_cat = "AVISIT"))
  dl <- d; dl$L <- as.list(seq_len(nrow(dl)))
  grab(lmm_roles(dl, response = "AVAL", subject = "USUBJID", time_cat = "AVISIT"))
  # D003
  w <- data.frame(id = 1:5, y1 = 1:5, y2 = 1:5, y3 = 1:5)
  grab(lmm_roles(lmm_data(w), response = "y1", subject = "id", time_cont = "y2"))
  # R001-R003
  grab(lmm_roles(d))
  # R004 R005
  grab(lmm_roles(d, response = "nope", subject = "USUBJID", time_cat = "AVISIT", group = "AVISIT"))
  # R006 R007 R008 R009
  d6 <- d; d6$R <- letters[(seq_len(nrow(d6)) %% 5) + 1L]
  grab(lmm_roles(d6, response = "R", subject = "USUBJID", time_cat = "AVISIT"))
  d7 <- d; d7$T <- as.character(d7$VISITN)
  grab(lmm_roles(d7, response = "AVAL", subject = "USUBJID", time_cont = "T"))
  d8 <- d; d8$AVISIT <- factor("V1")
  grab(lmm_roles(d8, response = "AVAL", subject = "USUBJID", time_cat = "AVISIT"))
  d9 <- make_long(12, 20)
  grab(lmm_roles(d9, response = "AVAL", subject = "USUBJID", time_cat = "AVISIT"))
  # R010 R011 R012
  grab(lmm_roles(make_long(5, 4), response = "AVAL", subject = "USUBJID", time_cont = "VISITN"))
  grab(lmm_roles(make_long(1, 4), response = "AVAL", subject = "USUBJID", time_cont = "VISITN"))
  d_inf <- d; d_inf$VISITN[1L] <- Inf
  grab(roles_ok(d_inf))
  # C001 C002 C003 C004 C005 C006 C007 C008 C009 C010
  dc <- d; dc <- rbind(dc, dc[3, ])
  grab(roles_ok(dc))
  dk <- d; dk$USUBJID[1] <- NA
  grab(roles_ok(dk))
  di <- d; di$AVAL[2] <- Inf; di$AVAL[3] <- NA
  grab(roles_ok(di))
  ds <- d; ds <- ds[!(ds$USUBJID == "S01" & ds$VISITN > 1), ]    # singleton
  grab(roles_ok(ds))
  du <- d; du$VISITN <- c(1, 2, 4, 8)[du$VISITN]               # unequal spacing
  grab(roles_ok(du))
  dg <- d; dg <- dg[!(dg$USUBJID == "S02" & dg$VISITN == 2), ]  # intermittent
  grab(roles_ok(dg))
  dv <- d; dv$ARMCD[1] <- "B"                                   # varying group
  grab(roles_ok(dv))
  dsp <- d[!(d$AVISIT == "V4" & d$USUBJID != "S01"), ]          # sparse level + unbalanced
  grab(roles_ok(dsp))
  cat_codes <- .issue_catalog()$code
  expect_setequal(emitted, cat_codes)
})

test_that("issues are sorted deterministically and severities respected", {
  d <- make_long(); d$AVAL[1] <- NA; d <- rbind(d, d[5, ])
  st <- roles_ok(d)
  iss <- st$issues
  expect_s3_class(iss, "lmm_issues")
  expect_identical(iss$severity, iss$severity[order(match(iss$severity, .severity_levels), method = "radix")])
  expect_true(lmm_has_errors(st))
  expect_false(lmm_has_errors(roles_ok()))
})
