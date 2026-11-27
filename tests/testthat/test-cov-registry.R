ids <- function() lmm_cov_list()$id

test_that("registry tables are internally consistent", {
  st <- .registry()$structures; en <- .registry()$engines
  expect_false(anyDuplicated(st$id) > 0)
  expect_true(all(st$kind %in% names(.cov_kinds)))
  # exactly one engine row per structure x engine, statuses from the vocabulary
  expect_equal(nrow(en), nrow(st) * length(.engine_names))
  expect_false(anyDuplicated(en[c("id", "engine")]) > 0)
  expect_true(all(en$status %in% .engine_status))
  # supported cells carry syntax; unsupported cells carry a reason
  sup <- en$status %in% c("native", "emulated")
  expect_true(all(nzchar(en$syntax[sup])))
  expect_true(all(nzchar(en$note[en$status == "unsupported"])))
  # lme4 has no residual-side structures at all
  expect_true(all(en$status[en$engine == "lme4"] == "unsupported"))
  # list view mirrors the tables
  expect_equal(lmm_cov_list()$id, st$id)
  expect_output(print(lmm_cov("UN")), "engines:")
})

test_that("nesting closure: acyclic, transitive, strictly larger, expected edges", {
  for (id in ids()) {
    sup <- lmm_cov_nested_in(id)
    expect_false(id %in% sup, info = id)
    for (s in sup) {
      expect_true(all(lmm_cov_nested_in(s) %in% sup), info = paste(id, s))        # transitive
      expect_false(id %in% lmm_cov_nested_in(s), info = paste(id, s))               # acyclic
      expect_gt(lmm_cov_npar(s, 5L), lmm_cov_npar(id, 5L))                          # strictly larger
    }
  }
  expect_equal(lmm_cov_nested_in("AR1"),
               c("ARH1", "TOEP", "TOEPH", "ARMA11", "ANTE1", "ANTE1H", "UN"))
  expect_equal(lmm_cov_nested_in("CS"), c("CSH", "TOEP", "TOEPH", "UN"))
  expect_equal(lmm_cov_nested_in("UN"), character())
  expect_equal(lmm_cov_nested_in("SP_EXP"), character())
  expect_false("UN" %in% lmm_cov_nested_in("SP_EXP"))
})

test_that("every direct nesting edge holds numerically (sub-matrix is a member of the super)", {
  st <- .registry()$structures
  for (i in seq_len(nrow(st))) {
    sup_ids <- strsplit(st$direct_super[i], ";", fixed = TRUE)[[1L]]
    sub <- st[i, ]
    for (sid in sup_ids) {
      sup <- spec_of(sid)
      for (p in 4:5) {
        S <- lmm_cov_matrix(sub$id, lmm_cov_start(sub$id, seq_len(p), sd = 1.7), seq_len(p))
        theta <- if (sup$kind == "arma") c(sqrt(S[1L, 1L]), S[1L, 2L] / S[1L, 1L], 0)  # AR1 = ARMA(phi, theta = 0)
                 else theta_of(sup, S)
        expect_equal(lmm_cov_matrix(sid, theta, seq_len(p)), S, tolerance = 1e-10,
                     info = paste(sub$id, "->", sid, "p =", p))
      }
    }
  }
})

test_that("parameter counts equal theta length; start values build positive-definite matrices", {
  for (p in 2:6) {
    for (id in ids()) {
      if (p < spec_of(id)$min_p) next
      times <- seq_len(p)
      th <- lmm_cov_start(id, times, sd = 2)
      expect_length(th, lmm_cov_npar(id, p))
      m <- lmm_cov_matrix(id, th, times)
      expect_equal(dim(m), c(p, p), info = id)
      expect_equal(m, t(m), info = id)
      expect_gt(min(eigen(m, symmetric = TRUE, only.values = TRUE)$values), 0)
    }
  }
  # published counts (SAS/mmrm conventions): UN p(p+1)/2, TOEP p, TOEPH 2p-1, ANTE p / 2p-1
  expect_equal(c(lmm_cov_npar("UN", 4), lmm_cov_npar("UN", 7)), c(10L, 28L))
  expect_equal(c(lmm_cov_npar("TOEP", 4), lmm_cov_npar("TOEPH", 4)), c(4L, 7L))
  expect_equal(c(lmm_cov_npar("ANTE1", 4), lmm_cov_npar("ANTE1H", 4)), c(4L, 7L))
  expect_equal(c(lmm_cov_npar("CS", 9), lmm_cov_npar("CSH", 4), lmm_cov_npar("VC", 4)), c(2L, 5L, 1L))
})

test_that("closed forms: hand-computed values", {
  t4 <- 1:4
  expect_equal(lmm_cov_matrix("CS", c(2, 0.6), t4), 4 * (matrix(0.6, 4, 4) + diag(0.4, 4)))
  expect_equal(lmm_cov_matrix("AR1", c(2, 0.5), t4), 4 * 0.5^abs(outer(1:4, 1:4, "-")))
  S <- lmm_cov_matrix("CSH", c(1, 2, 3, 4, 0.5), t4)                      # sd_i sd_j rho
  expect_equal(S[2, 3], 2 * 3 * 0.5); expect_equal(S[4, 4], 16)
  S <- lmm_cov_matrix("TOEP", c(1, 0.6, 0.3, 0.1), t4)
  expect_equal(S[1, 2], 0.6); expect_equal(S[2, 4], 0.3); expect_equal(S[1, 4], 0.1)
  # ARMA(1,1): r1 = (1 + .5*.3)(.5 + .3)/(1 + 2*.5*.3 + .09); r_k = .5^(k-1) r1
  r1 <- (1 + 0.15) * 0.8 / (1 + 0.3 + 0.09)
  S <- lmm_cov_matrix("ARMA11", c(1, 0.5, 0.3), t4)
  expect_equal(c(S[1, 2], S[1, 3], S[1, 4]), r1 * c(1, 0.5, 0.25))
  # ante-dependence: product of adjacent correlations
  S <- lmm_cov_matrix("ANTE1", c(1, 0.8, 0.5, 0.9), t4)
  expect_equal(c(S[1, 3], S[2, 4], S[1, 4]), c(0.8 * 0.5, 0.5 * 0.9, 0.8 * 0.5 * 0.9))
  # ANTE with constant factors is AR1
  expect_equal(lmm_cov_matrix("ANTE1", c(2, 0.7, 0.7, 0.7), t4), lmm_cov_matrix("AR1", c(2, 0.7), t4))
  # spatial kernels at dt = range / 2 and dt = range, unequal spacing
  tt <- c(0, 1, 3); rng <- 2
  E <- lmm_cov_matrix("SP_EXP", c(1, rng), tt); expect_equal(E[1, 2], exp(-0.5)); expect_equal(E[1, 3], exp(-1.5))
  Ga <- lmm_cov_matrix("SP_GAU", c(1, rng), tt); expect_equal(Ga[1, 2], exp(-0.25))
  Sp <- lmm_cov_matrix("SP_SPH", c(1, rng), tt); expect_equal(Sp[1, 2], 1 - 0.75 + 0.5 * 0.125); expect_equal(Sp[1, 3], 0)
  Li <- lmm_cov_matrix("SP_LIN", c(1, rng), tt); expect_equal(Li[1, 2], 0.5); expect_equal(Li[1, 3], 0)
  # index-based structures ignore the time VALUES, spatial ones use them
  expect_equal(lmm_cov_matrix("AR1", c(1, 0.5), c(0.5, 3, 9)), lmm_cov_matrix("AR1", c(1, 0.5), 1:3))
  expect_false(isTRUE(all.equal(lmm_cov_matrix("SP_EXP", c(1, 2), c(0.5, 3, 9)),
                                lmm_cov_matrix("SP_EXP", c(1, 2), 1:3))))
})

test_that("UN is the full unstructured family: round-trips planted positive-definite matrices", {
  for (p in 2:6) {
    S <- planted_pd(p)
    th <- theta_of(spec_of("UN"), S)
    expect_length(th, lmm_cov_npar("UN", p))
    expect_equal(lmm_cov_matrix("UN", th, seq_len(p)), S, tolerance = 1e-10, info = paste("p =", p))
  }
  # heterogeneous variances: diagonal is sd^2, correlations free
  S <- lmm_cov_matrix("UN", c(1, 2, 0.4), 1:2)      # sd_1 = 1, sd_2 = 2, one free correlation
  expect_equal(diag(S), c(1, 4)); expect_gt(abs(S[1, 2]), 0)
})

test_that("builders agree with nlme corStruct matrices to machine precision", {
  cm <- function(x) { m <- nlme::corMatrix(x); if (is.list(m)) m[[1L]] else m }
  p <- 5; idx <- data.frame(g = 1, t = seq_len(p)); tu <- c(0.5, 1.2, 2.9, 4.0, 7.5)
  du <- data.frame(g = 1, t = tu)
  init <- function(obj, data) nlme::Initialize(obj, data = data)
  expect_equal(cov2cor(lmm_cov_matrix("AR1", c(1, 0.6), seq_len(p))),
               cm(init(nlme::corAR1(0.6, form = ~ 1 | g), idx)), tolerance = 1e-12)
  expect_equal(cov2cor(lmm_cov_matrix("CS", c(1, 0.4), seq_len(p))),
               cm(init(nlme::corCompSymm(0.4, form = ~ 1 | g), idx)), tolerance = 1e-12)
  expect_equal(cov2cor(lmm_cov_matrix("ARMA11", c(1, 0.6, 0.3), seq_len(p))),
               cm(init(nlme::corARMA(c(0.6, 0.3), p = 1, q = 1, form = ~ 1 | g), idx)), tolerance = 1e-12)
  kernels <- c(SP_EXP = "corExp", SP_GAU = "corGaus", SP_SPH = "corSpher", SP_LIN = "corLin")
  for (id in names(kernels)) {
    cl <- get(kernels[[id]], asNamespace("nlme"))
    expect_equal(lmm_cov_matrix(id, c(1, 3), tu),
                 cm(init(cl(value = 3, form = ~ t | g), du)), tolerance = 1e-12, info = id)
  }
})

test_that("invalid input gives classed errors", {
  expect_error(lmm_cov_matrix("AR1", c(2, 0.5, 0.1), 1:4), class = "lmmlab_bad_theta")      # wrong length
  expect_error(lmm_cov_matrix("CS", c(2, 1), 1:4), class = "lmmlab_bad_theta")               # |rho| = 1
  expect_error(lmm_cov_matrix("CS", c(2, -0.5), 1:4), class = "lmmlab_not_positive_definite")  # rho < -1/(p-1)
  expect_error(lmm_cov_matrix("VC", 0, 1:4), class = "lmmlab_bad_theta")
  expect_error(lmm_cov_matrix("UN", c(1, 2), 1:2), class = "lmmlab_bad_theta")               # needs 3
  expect_error(lmm_cov_matrix("SP_EXP", c(2, -1), 1:4), class = "lmmlab_bad_theta")
  expect_error(lmm_cov_matrix("TOEP", c(1, 0.9, 0.1, -0.95), 1:4), class = "lmmlab_not_positive_definite")
  expect_error(lmm_cov_matrix("CS", c(2, 0.5), "a"), class = "lmmlab_bad_times")
  expect_error(lmm_cov_matrix("CS", c(2, 0.5), c(1, NA)), class = "lmmlab_bad_times")
  expect_error(lmm_cov_matrix("TOEP", c(1, 0.5), 1:2), class = "lmmlab_too_few_times")      # needs p >= 3
  expect_error(lmm_cov("NOPE"), class = "lmmlab_unknown_cov")
  expect_error(lmm_cov("UN")$engine("sas"), class = "lmmlab_bad_arg")
})
