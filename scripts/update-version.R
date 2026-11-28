# Stamp the package version: Rscript scripts/update-version.R <version>
# Edits the current-version slots only (DESCRIPTION, the top NEWS heading), then audits the tree for the
# previous version. The version has three numeric components for a release.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L || !grepl("^[0-9]+[.][0-9]+[.][0-9]+$", args)) stop("usage: update-version.R <x.y.z>")
new <- args
desc <- readLines("DESCRIPTION", warn = FALSE)
i <- grep("^Version:", desc); stopifnot(length(i) == 1L)
old <- trimws(sub("^Version:", "", desc[i]))
pkg <- trimws(sub("^Package:", "", desc[grep("^Package:", desc)]))
desc[i] <- paste0("Version: ", new); writeLines(desc, "DESCRIPTION")
news <- readLines("NEWS.md", warn = FALSE)
j <- grep(paste0("^# ", pkg, " "), news)[1L]; stopifnot(!is.na(j))
news[j] <- paste0("# ", pkg, " ", new); writeLines(news, "NEWS.md")
# audit: the old version as a fixed string, outside generated and history places
if (old != new) {
  out <- suppressWarnings(system2("grep", c("-rInF", "--exclude-dir=.git", "--exclude-dir=docs", "--exclude-dir=design",
                                            "--exclude-dir=project-docs", "--exclude-dir=pkgdown", "--exclude=*.tar.gz", shQuote(old), "."), stdout = TRUE))
  out <- out[!grepl("^[.]/NEWS[.]md:", out)]
  if (length(out)) { cat("stale references to", old, ":\n", paste(out, collapse = "\n"), "\n"); quit(status = 1L) }
}
cat(pkg, old, "->", new, "\n")
