test_that("monotone dropout, intermittent gaps and late entry are classified", {
  d <- make_long(12, 4)
  d <- d[!(d$USUBJID == "S01" & d$VISITN >= 3), ]            # dropout after V2
  d <- d[!(d$USUBJID == "S02" & d$VISITN == 2), ]            # gap
  d <- d[!(d$USUBJID == "S03" & d$VISITN == 1), ]            # late entry
  st <- roles_ok(d)
  cl <- st$profile$subject_classes
  expect_equal(unname(cl[["monotone_dropout"]]), 1L)
  expect_equal(unname(cl[["intermittent"]]), 1L)
  expect_equal(unname(cl[["late_entry"]]), 1L)
  expect_equal(unname(cl[["complete"]]), 9L)
  pt <- st$profile$pattern_table
  expect_identical(pt$pattern[1], "XXXX")
  expect_equal(pt$n[1], 9L)
  expect_setequal(pt$pattern, c("XXXX", "XX..", "X.XX", ".XXX"))
  expect_true(all(c("C007", "C009") %in% codes(st)))
})

test_that("profile is invariant to row order", {
  d <- make_long(12, 4)
  d <- d[!(d$USUBJID == "S02" & d$VISITN == 2), ]
  a <- roles_ok(d)
  b <- roles_ok(d[rev(seq_len(nrow(d))), ])
  expect_identical(a$profile, b$profile)
  expect_identical(a$issues, b$issues)
})

test_that("unequal spacing is reported on the global time grid", {
  d <- make_long(); d$VISITN <- c(0, 1, 2, 4)[d$VISITN]
  st <- roles_ok(d)
  expect_false(st$profile$equal_spacing)
  expect_true("C006" %in% codes(st))
  expect_identical(st$profile$time_grid, c(0, 1, 2, 4))
})

test_that("time_cont only: grid-based levels, no categorical profile when too many", {
  d <- make_long(12, 4)
  st <- lmm_roles(d, response = "AVAL", subject = "USUBJID", time_cont = "VISITN")
  expect_identical(st$profile$time_levels, c("1", "2", "3", "4"))
  d$VISITN <- d$VISITN + seq_len(nrow(d)) / 1000            # ~48 distinct values
  st2 <- lmm_roles(d, response = "AVAL", subject = "USUBJID", time_cont = "VISITN")
  expect_null(st2$profile$time_levels)
  expect_null(st2$profile$pattern_table)
})

test_that("missing responses and sparse levels are counted", {
  d <- make_long(12, 4); d$AVAL[c(1, 6, 11)] <- NA
  st <- roles_ok(d)
  expect_equal(st$profile$n_response_na, 3L)
  expect_equal(st$profile$n_obs, 45L)
  expect_true("C004" %in% codes(st))
})

test_that("print methods run and are stable", {
  st <- roles_ok()
  out <- capture.output(print(st))
  expect_true(any(grepl("<lmm_study>", out)))
  expect_true(any(grepl("subject classes", out)))
  expect_identical(capture.output(print(st)), out)
})
