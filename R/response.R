# Response type detection -------------------------------------------------------

#' Classify a response vector and propose model families
#'
#' Deterministic, rule-based. The proposal is advisory: the family is a user
#' decision made later in the model specification.
#'
#' @param y Response vector.
#' @return A list: `type`, `family_candidates` (first = default), `needs_user_choice`, `detail`.
#' @examples
#' lmm_response_type(datasets::Loblolly$height)
#' lmm_response_type(c(0L, 3L, 1L, 7L))
#' lmm_response_type(c(0, 1, 1, 0))
#' @export
lmm_response_type <- function(y) {
  # Non-finite values are a data defect reported by check C003, not a type.
  y0 <- y[!is.na(y)]
  if (is.numeric(y0)) y0 <- y0[is.finite(y0)]
  res <- function(type, fam, choice = FALSE, detail = "")
    list(type = type, family_candidates = fam, needs_user_choice = choice, detail = detail)
  if (!length(y0)) return(res("empty", character(), TRUE, "no observed values"))
  if (is.logical(y) || ((is.factor(y) || is.character(y)) && .is_binary_like(y)) ||
      (is.numeric(y) && all(y0 %in% c(0, 1)))) {
    return(res("binary", c("binomial"), FALSE, "two distinct values"))
  }
  if (is.factor(y) || is.character(y)) {
    return(res("unsupported", character(), TRUE, "factor/character with more than two levels"))
  }
  if (!is.numeric(y)) return(res("unsupported", character(), TRUE, class(y)[1L]))
  whole <- all(y0 == round(y0))
  if (whole && all(y0 >= 0)) {
    return(res("integer_nonneg", c("poisson", "nbinom2", "gaussian"), TRUE,
               "non-negative whole numbers: count (poisson/nbinom2) or score (gaussian)"))
  }
  if (all(y0 > 0 & y0 < 1)) {
    return(res("proportion", c("beta", "gaussian"), FALSE, "all values in (0, 1)"))
  }
  if (all(y0 > 0)) {
    return(res("positive_continuous", c("gaussian", "Gamma"), FALSE,
               "strictly positive; Gamma(log) is an alternative to gaussian"))
  }
  res("continuous", "gaussian", FALSE, "real-valued")
}
