# Build the pkgdown site offline into docs/: Rscript build-docs.R
# Pins: no network calls (CRAN links, downlit CRAN index, release timeline); new_process = FALSE keeps the pins alive;
# install = TRUE renders against the source tree in a temporary library.
main <- function() {
  options(pkgdown.internet = FALSE)
  assignInNamespace("cran_link", function(pkg) NULL, ns = "pkgdown")
  assignInNamespace("CRAN_urls", function() data.frame(Package = character(), URL = character()), ns = "downlit")
  assignInNamespace("pkg_timeline", function(package) NULL, ns = "pkgdown")
  tryCatch(assignInNamespace("read_CRAN_object", function(...) stop("tripwire: network access"), ns = "tools"), error = function(e) NULL)
  fn <- paste(deparse(pkgdown:::convert_markdown_to_html, width.cutoff = 500L), collapse = "\n")
  new <- gsub('paste0("--", config_math_rendering(pkg))', "rmarkdown:::pandoc_math_args(config_math_rendering(pkg))", fn, fixed = TRUE)
  if (!identical(new, fn)) { f <- eval(parse(text = new)); environment(f) <- asNamespace("pkgdown"); assignInNamespace("convert_markdown_to_html", f, ns = "pkgdown") }
  pkgdown::build_site(".", preview = FALSE, new_process = FALSE, install = TRUE, devel = FALSE)
  for (page in c("lmmlab-ru", "app-ru", "model-selection-ru", "structures-atlas-ru", "diagnostics-atlas-ru", "mmrm-trial-ru", "random-slopes-ru", "spatial-structures-ru", "component-times-ru", "../README-ru", "../NEWS-ru")) {
    path <- file.path("docs", "articles", paste0(page, ".html"))
    html <- readLines(path, warn = FALSE, encoding = "UTF-8")
    html <- sub('<html lang="en">', '<html lang="ru">', html, fixed = TRUE)
    writeLines(html, path, useBytes = TRUE)
  }
}
main()
