# Internal helpers -------------------------------------------------------------

# Signal a classed error. All package errors carry class "lmmlab_error" plus a
# specific subclass so callers (and tests) can catch them precisely.
.abort <- function(msg, class = NULL, call = NULL, ...) {
  cond <- structure(
    class = c(class, "lmmlab_error", "error", "condition"),
    list(message = msg, call = call, ...)
  )
  stop(cond)
}

# Deterministic content hash of an R object (serialize version 2 -> md5).
.hash_object <- function(x) {
  f <- tempfile(fileext = ".bin")
  on.exit(unlink(f), add = TRUE)
  writeBin(serialize(x, NULL, version = 2L), f)
  unname(tools::md5sum(f))
}

# Sorted unique values with a locale-independent order (radix) so results do not
# depend on the user's collation settings.
.sorted_unique <- function(x) {
  u <- unique(x[!is.na(x)])
  if (is.factor(u)) return(levels(droplevels(u)))
  if (is.character(u)) return(sort(u, method = "radix"))
  sort(u)
}

.is_binary_like <- function(x) {
  if (is.logical(x)) return(TRUE)
  u <- unique(x[!is.na(x)])
  length(u) == 2L && (is.factor(x) || is.character(x) || is.numeric(x))
}
