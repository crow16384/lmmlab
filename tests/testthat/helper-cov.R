# Helpers for the covariance-registry tests --------------------------------------------

# Inverse of the builders for matrices that are ALREADY members of a structure: recover
# theta from a fitted covariance matrix. (Not an estimator; used to check that engine
# output lies in the family the registry claims.)
theta_of <- function(spec, S) {
  S <- unname(as.matrix(S)); p <- nrow(S)
  C <- cov2cor(S); sd <- sqrt(diag(S))
  par <- switch(spec$kind,
    ident = numeric(),
    cs = C[1L, 2L], ar1 = C[1L, 2L],
    toep = C[1L, -1L],
    ante = C[cbind(seq_len(p - 1L), seq_len(p - 1L) + 1L)],
    un = { L <- t(chol(C)); Tm <- L / diag(L); Tm[lower.tri(Tm)] },
    stop("theta_of: unsupported kind ", spec$kind))
  c(if (spec$hetero) sd else sd[1L], par)
}

spec_of <- function(id) .registry()$structures[match(id, .registry()$structures$id), ]

# Deterministic planted positive-definite matrices (no RNG).
planted_pd <- function(p) {
  A <- outer(seq_len(p), seq_len(p), function(i, j) 1 / (1 + abs(i - j))) + diag(seq_len(p) / 10)
  A %*% diag(1 + seq_len(p) / 5) %*% t(A) / p
}

# fev_data in the shape every engine accepts (complete cases, factor visit, numeric index)
fev_long <- function() {
  d <- mmrm::fev_data
  d <- d[!is.na(d$FEV1), ]
  d$AVISIT <- factor(d$AVISIT)
  d$VISITN <- as.numeric(d$AVISIT)
  d$tt <- d$VISITN
  d$USUBJID <- factor(d$USUBJID)
  d <- d[order(d$USUBJID, d$VISITN), ]
  if (requireNamespace("glmmTMB", quietly = TRUE)) d$times <- glmmTMB::numFactor(d$VISITN)
  d
}

# Registry syntax placeholders -> fev_long() column names
fill_syntax <- function(s) {
  map <- c(visit = "AVISIT", subject = "USUBJID", index = "VISITN", time = "tt", times = "times")
  for (nm in names(map)) s <- gsub(paste0("<", nm, ">"), map[[nm]], s, fixed = TRUE)
  s
}
