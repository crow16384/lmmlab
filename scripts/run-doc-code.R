# Runs the R code of one or more documents (vignettes, README) in order, in one environment, without
# rendering: code chunks and inline `r ...` expressions are evaluated; plots go to a null device.
# Usage: Rscript scripts/run-doc-code.R vignettes/mmrm-trial.Rmd [more files]
# DOC_SHOW=1 prints the output of every chunk.
# This is a check of the examples, not a build: nothing is knitted or written except the console output.
args <- commandArgs(trailingOnly = TRUE)
if (!length(args)) stop("give at least one .Rmd/.md file")
suppressMessages(pkgload::load_all(".", quiet = TRUE))
grDevices::pdf(NULL)
for (f in args) {
  cat("==== ", f, "\n", sep = "")
  lines <- readLines(f, warn = FALSE)
  env <- new.env(parent = globalenv())
  open <- grepl("^```(\\{r|r$)", lines); close <- which(lines == "```")
  starts <- which(open); n_chunk <- 0L
  for (s in starts) {
    e <- close[close > s][1L]
    hdr <- lines[s]
    params_text <- sub("^```\\{r\\s*", "", sub("\\}$", "", hdr))
    params <- knitr:::parse_params(params_text)
    if (identical(params$eval, FALSE)) next
    code <- lines[(s + 1L):(e - 1L)]
    # knitr evaluates a chunk's `code=` option in place of its literal body.
    if (!is.null(params$code)) {
      code <- eval(parse(text = params$code), envir = env)
      if (is.expression(code)) code <- as.character(code)
      if (!is.character(code)) stop("chunk `code=` must evaluate to character code: ", hdr)
    }
    if (length(code) && grepl("^# *(interactive|not run)", code[1L])) next  # cannot run unattended
    n_chunk <- n_chunk + 1L
    t0 <- proc.time()[[3]]
    show <- identical(Sys.getenv("DOC_SHOW"), "1")
    res <- tryCatch({
      withCallingHandlers({
        for (ex in parse(text = code, keep.source = FALSE)) {          # like knitr: evaluate, print what is visible
          v <- withVisible(eval(ex, env))
          if (v$visible) { if (show) print(v$value) else utils::capture.output(print(v$value)) }
        }
      }, warning = function(w) invokeRestart("muffleWarning"))
      NULL
    }, error = function(err) conditionMessage(err))
    if (!is.null(res)) { cat("ERROR in chunk starting at line ", s, " (", hdr, "):\n  ", res, "\n", sep = ""); quit(status = 1) }
    cat(sprintf("  chunk %2d (line %3d) ok  %5.1fs\n", n_chunk, s, proc.time()[[3]] - t0))
  }
  # inline expressions outside chunks
  inside <- rep(FALSE, length(lines)); for (s in starts) inside[s:close[close > s][1L]] <- TRUE
  txt <- lines[!inside]; k <- 0L
  m <- regmatches(txt, gregexpr("`r [^`]+`", txt))
  for (x in unlist(m)) {
    expr <- sub("^`r ", "", sub("`$", "", x)); k <- k + 1L
    res <- tryCatch(paste(format(eval(parse(text = expr), env)), collapse = " "), error = function(err) paste0("ERROR: ", conditionMessage(err)))
    cat(sprintf("  inline %2d: %-60s -> %s\n", k, substr(expr, 1L, 60L), res))
    if (grepl("^ERROR", res)) quit(status = 1)
  }
}
