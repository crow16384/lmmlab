# Writes vignettes/diagnostics-atlas.Rmd from the pages of the application (inst/app/help/diagnostics.md), so that the
# vignette and the Atlas of diagnostics tab carry the same text. Run from the package root:
#   Rscript scripts/make-atlas-vignette.R
suppressMessages(pkgload::load_all(".", quiet = TRUE))
A <- .atlas_diag_all()
groups <- .datlas_groups
intro <- c(
  "---", "title: \"Atlas of diagnostics\"", "output: rmarkdown::html_vignette",
  "vignette: >", "  %\\VignetteIndexEntry{Atlas of diagnostics}", "  %\\VignetteEngine{knitr::rmarkdown}", "  %\\VignetteEncoding{UTF-8}", "---", "",
  "```{r setup, include = FALSE}",
  "engines_ok <- all(vapply(c(\"mmrm\", \"nlme\", \"lme4\", \"glmmTMB\", \"ggplot2\"), requireNamespace, NA, quietly = TRUE))",
  "knitr::opts_chunk$set(collapse = TRUE, comment = \"#>\", eval = engines_ok, echo = FALSE, fig.width = 5.2, fig.height = 4.2, out.width = \"75%\")",
  "library(lmmlab)",
  "show <- function(plot, pattern) print(lmmlab:::.atlas_example(plot, pattern)$plot)",
  "numbers <- function(plot, pattern) {",
  "  e <- lmmlab:::.atlas_example(plot, pattern)",
  "  cat(\"*Simulated study:* \", e$scenario, \".\\n\\n\", sep = \"\")",
  "  if (length(e$numbers)) cat(\"*In this example.* \", paste(e$numbers, collapse = \" \"), \"\\n\\n\", sep = \"\")",
  "}",
  "```", "",
  "Every diagnostic plot of the package has a page in this atlas: what the plot checks, how to read it, what it cannot tell you, and",
  "examples. The examples are simulated studies, each with one flaw that is known because it was put there. The data have fixed seeds, the",
  "models are fitted by the package, and the plots are the ones that `lmm_plot()` draws on a `lmm_diagnose()` result. Each flaw is shown next",
  "to a healthy example, with the numbers behind it. The same pages are in the application, in the tab *Atlas of diagnostics*",
  "(`lmm_run()`), where a plot of a model that you fitted links to its page.", "",
  "Read a diagnostic plot as a question, not as a verdict. Small departures are normal, and a plot that looks good can hide a problem that",
  "another plot shows; the pages say which plots cannot see which flaw.", "")
out <- intro
for (g in names(groups)) {
  ids <- groups[[g]][groups[[g]] %in% names(A)]
  if (!length(ids)) next
  out <- c(out, paste("#", g), "")
  for (id in ids) {
    a <- A[[id]]; wide <- identical(a$wide, "yes")
    fig <- if (wide) ", fig.width = 8.4, fig.height = 4.4, out.width = \"100%\"" else ""
    out <- c(out, paste("##", a$title), "", paste0("*Plot id:* `", id, "`.  "), "",
             paste0("**What it checks.** ", a$checks), "", paste0("**How to read it.** ", a$reading), "", paste0("**What it cannot tell you.** ", a$cannot), "")
    for (pt in names(a$patterns)) {
      p <- a$patterns[[pt]]
      out <- c(out, paste("###", if (pt == "healthy") paste0("Healthy: ", tolower(substr(p$title, 1, 1)), substring(p$title, 2)) else p$title), "",
               sprintf("```{r %s-%s%s}", gsub("_", "-", id), pt, fig), sprintf("show(\"%s\", \"%s\")", id, pt), "```", "",
               "```{r, results = 'asis'}", sprintf("numbers(\"%s\", \"%s\")", id, pt), "```", "",
               paste0("**What you see.** ", p$see), "", paste0("**Likely cause.** ", p$cause), "", paste0("**What to try.** ", p$try), "")
    }
  }
}
writeLines(out, "vignettes/diagnostics-atlas.Rmd")
cat("written", length(out), "lines;", sum(grepl("^```\\{r ", out)), "plot chunks\n")
