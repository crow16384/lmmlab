# L1: data ingestion ------------------------------------------------------------

#' Wrap a data frame for longitudinal modelling
#'
#' Performs role-independent checks (empty data, duplicated rows, constant and
#' all-missing columns, unsupported types, non-syntactic names, wide layout).
#' The data are never modified.
#'
#' @param data A data frame in long format (one row per subject and time).
#' @param name Optional label; defaults to the deparsed argument.
#' @return An object of class `lmm_data`.
#' @examples
#' d <- lmm_data(datasets::Loblolly, name = "Loblolly")
#' d
#' d$issues
#' @export
lmm_data <- function(data, name = NULL) {
  if (is.null(name)) name <- paste(deparse(substitute(data), nlines = 1L), collapse = "")
  if (!is.data.frame(data)) {
    .abort("`data` must be a data frame.", "lmmlab_bad_data")
  }
  .check_column_names(data)
  data <- as.data.frame(data, stringsAsFactors = FALSE)
  info <- .column_info(data)
  structure(
    list(data = data, name = name, n_row = nrow(data), n_col = ncol(data),
         columns = info, hash = .hash_object(data),
         issues = .check_data_level(data, info)),
    class = "lmm_data")
}

.check_column_names <- function(data) {
  nm <- names(data)
  if (length(nm) != ncol(data) || anyNA(nm) || any(!nzchar(nm))) {
    .abort("`data` has missing or empty column names.", "lmmlab_bad_data")
  }
  if (anyDuplicated(nm)) {
    .abort("`data` has duplicated column names.", "lmmlab_bad_data")
  }
}

.supported_type <- function(x) {
  is.numeric(x) || is.logical(x) || is.character(x) || is.factor(x) ||
    inherits(x, c("Date", "POSIXct"))
}

.column_info <- function(data) {
  data.frame(
    name = names(data),
    class = vapply(data, function(z) class(z)[1L], character(1)),
    n_unique = vapply(data, function(z) if (is.list(z)) NA_integer_ else
      length(unique(z[!is.na(z)])), integer(1)),
    n_na = vapply(data, function(z) sum(is.na(z)), integer(1)),
    stringsAsFactors = FALSE, row.names = NULL)
}

# Wide-layout heuristic: >= 3 numeric columns sharing a stem and ending in digits
# (y1, y2, y3 / Week_0, Week_4, Week_8).
.wide_stems <- function(data) {
  nm <- names(data)
  has_digits <- grepl("[0-9]+$", nm) & vapply(data, is.numeric, logical(1))
  if (!any(has_digits)) return(character())
  stem <- sub("[._ ]?[0-9]+$", "", nm[has_digits])
  tab <- table(stem)
  sort(names(tab)[tab >= 3L], method = "radix")
}

.check_data_level <- function(data, info) {
  out <- list()
  push <- function(z) out[[length(out) + 1L]] <<- z
  if (nrow(data) == 0L || ncol(data) == 0L) {
    push(.new_issue("D001"))
    return(do.call(.bind_issues, out))
  }
  has_list <- any(vapply(data, is.list, logical(1)))
  if (!has_list) {
    nd <- sum(duplicated(data))
    if (nd > 0L) push(.new_issue("D002", n = nd, detail = paste0("(", nd, " rows).")))
  }
  stems <- .wide_stems(data)
  if (length(stems)) {
    push(.new_issue("D003", n = length(stems),
                    detail = paste0("Stems: ", paste(stems, collapse = ", "), ".")))
  }
  for (j in seq_len(ncol(data))) {
    nm <- info$name[j]
    if (!.supported_type(data[[j]])) {
      push(.new_issue("D006", where = nm, detail = paste0("(class ", info$class[j], ").")))
      next
    }
    if (info$n_na[j] == nrow(data)) {
      push(.new_issue("D005", where = nm))
    } else if (info$n_unique[j] <= 1L) {
      push(.new_issue("D004", where = nm))
    }
  }
  bad <- info$name[info$name != make.names(info$name)]
  for (nm in bad) push(.new_issue("D007", where = nm))
  do.call(.bind_issues, out)
}

#' @export
print.lmm_data <- function(x, ...) {
  cat("<lmm_data> ", x$name, ": ", x$n_row, " rows x ", x$n_col, " columns\n", sep = "")
  cat("hash: ", x$hash, "\n", sep = "")
  print(x$columns, row.names = FALSE)
  if (nrow(x$issues)) { cat("\n"); print(x$issues) }
  invisible(x)
}
