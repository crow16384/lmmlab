# Synthetic longitudinal data with planted, hand-checkable structure -----------------

# n subjects x visits, fully balanced, 2 arms; deterministic (no RNG).
make_long <- function(n = 12, visits = 4) {
  id <- rep(sprintf("S%02d", seq_len(n)), each = visits)
  vis <- rep(seq_len(visits), times = n)
  data.frame(
    USUBJID = id,
    AVISIT  = factor(paste0("V", vis), levels = paste0("V", seq_len(visits))),
    VISITN  = vis,
    ARMCD   = rep(rep(c("A", "B"), length.out = n), each = visits),
    BASE    = rep(10 + seq_len(n), each = visits),
    AVAL    = 10 + 0.5 * vis + 0.1 * rep(seq_len(n), each = visits) + 0.01 * (seq_along(id) %% 7),
    stringsAsFactors = FALSE)
}

roles_ok <- function(d = make_long(), ...) {
  lmm_roles(d, response = "AVAL", subject = "USUBJID", time_cat = "AVISIT",
            time_cont = "VISITN", group = "ARMCD", baseline = "BASE", ...)
}

codes <- function(study) study$issues$code
