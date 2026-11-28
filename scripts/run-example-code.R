# Runs the examples of every help page (including \donttest blocks) without R CMD check.
# Usage: Rscript scripts/run-example-code.R
suppressMessages(pkgload::load_all(".", quiet = TRUE))
grDevices::pdf(NULL)
bad <- 0L
for (f in sort(list.files("man", pattern = "[.]Rd$", full.names = TRUE))) {
  out <- tempfile(fileext = ".R")
  tools::Rd2ex(f, out, commentDonttest = FALSE)
  if (!file.exists(out)) next
  t0 <- proc.time()[[3]]
  res <- tryCatch({
    env <- new.env(parent = globalenv())
    for (ex in parse(out, keep.source = FALSE)) { v <- withVisible(eval(ex, env)); if (v$visible) utils::capture.output(print(v$value)) }
    NULL
  }, error = function(e) conditionMessage(e), warning = function(w) NULL)
  cat(sprintf("%-34s %s  %.1fs\n", basename(f), if (is.null(res)) "ok" else paste("ERROR:", res), proc.time()[[3]] - t0))
  if (!is.null(res)) bad <- bad + 1L
}
cat("pages with failing examples:", bad, "\n"); quit(status = as.integer(bad > 0))
