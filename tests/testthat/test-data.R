test_that("lmm_data wraps without modifying", {
  d <- make_long()
  x <- lmm_data(d)
  expect_s3_class(x, "lmm_data")
  expect_identical(x$data, d)
  expect_identical(x$hash, lmm_data(d)$hash)           # deterministic
  expect_equal(x$n_row, 48L)
  expect_false(lmm_has_errors(x$issues))
})

test_that("bad input is rejected with classed errors", {
  expect_error(lmm_data(1:3), class = "lmmlab_bad_data")
  dd <- data.frame(a = 1, b = 2); names(dd) <- c("a", "a")
  expect_error(lmm_data(dd), class = "lmmlab_bad_data")
  for (missing_name in c("", NA_character_)) {
    names(dd) <- c("a", missing_name)
    expect_error(lmm_data(dd), "missing or empty", class = "lmmlab_bad_data")
  }
})

test_that("data-level checks fire on planted defects", {
  d <- make_long()
  d$K <- 1; d$NA_ <- NA_real_
  x <- lmm_data(d)
  expect_true(all(c("D004", "D005") %in% x$issues$code))
  expect_identical(x$issues$where[x$issues$code == "D004"], "K")
  w <- data.frame(id = 1:5, Week_0 = 1:5, Week_4 = 1:5, Week_8 = 1:5)
  expect_true("D003" %in% lmm_data(w)$issues$code)
})

test_that("hash changes when data change (row order is part of identity)", {
  d <- make_long()
  expect_false(identical(lmm_data(d)$hash, lmm_data(d[nrow(d):1, ])$hash))
})
