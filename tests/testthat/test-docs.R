# The documentation matches the code: every export has a help page, the documents only use what exists,
# and the prose carries no history (stages, dates, defect stories).

root <- testthat::test_path("..", "..")
has_src <- dir.exists(file.path(root, "vignettes")) && file.exists(file.path(root, "README.md"))
docs <- function() {
  f <- c(file.path(root, "README.md"), file.path(root, "NEWS.md"), list.files(file.path(root, "vignettes"), pattern = "[.]Rmd$", full.names = TRUE))
  f[file.exists(f)]
}
chunks_of <- function(path) {
  l <- readLines(path, warn = FALSE)
  st <- which(grepl("^```(\\{r|r$)", l)); en <- which(l == "```")
  lapply(st, function(s) list(header = l[s], code = l[(s + 1L):(en[en > s][1L] - 1L)]))
}
exports <- function() getNamespaceExports("lmmlab")

test_that("every export has a help page with a title and the main ones have examples", {
  skip_if_not(has_src)
  rd <- list.files(file.path(root, "man"), pattern = "[.]Rd$", full.names = TRUE)
  skip_if(!length(rd))
  aliases <- unlist(lapply(rd, function(f) { x <- tools::parse_Rd(f); a <- vapply(x, function(e) if (identical(attr(e, "Rd_tag"), "\\alias")) as.character(e[[1L]]) else NA_character_, ""); a[!is.na(a)] }))
  s3 <- grep("^(print|format|plot)[.]", exports(), value = TRUE)
  fns <- setdiff(exports(), s3)
  expect_equal(setdiff(fns, aliases), character())
  for (f in rd) {
    x <- tools::parse_Rd(f); tags <- vapply(x, function(e) attr(e, "Rd_tag"), "")
    expect_true("\\title" %in% tags, info = basename(f)); expect_true("\\description" %in% tags, info = basename(f))
  }
  main <- c("lmm_data", "lmm_roles", "lmm_spec", "lmm_code", "lmm_candidates", "lmm_fit", "lmm_fit_all", "lmm_diagnose", "lmm_wizard", "lmm_session",
            "lmm_propose_roles", "lmm_response_type", "lmm_cov_list", "lmm_ranef_list", "lmm_family_list")
  has_ex <- vapply(main, function(m) { f <- file.path(root, "man", paste0(m, ".Rd")); file.exists(f) && any(grepl("^\\\\examples", readLines(f))) }, NA)
  expect_true(all(has_ex), info = paste(names(has_ex)[!has_ex], collapse = ", "))
})

test_that("the documents use only functions that exist and their code parses", {
  skip_if_not(has_src)
  ex <- c(exports(), "theme_lmmlab")
  for (d in docs()) {
    txt <- paste(readLines(d, warn = FALSE), collapse = "\n")
    used <- unique(regmatches(txt, gregexpr("\\b(lmm_[a-z_0-9]+|theme_lmmlab)\\(", txt))[[1L]])
    used <- sub("\\($", "", used)
    expect_equal(setdiff(used, ex), character(), info = basename(d))
    for (ch in chunks_of(d)) expect_no_error(parse(text = ch$code, keep.source = FALSE))
  }
  # arguments named in the documents' calls are arguments of the functions: checked for the calls with literals
  for (d in docs()) {
    for (ch in chunks_of(d)) {
      for (e in parse(text = ch$code, keep.source = FALSE)) {
        walk <- function(x) {
          if (is.call(x)) {
            fn <- x[[1L]]
            if (is.name(fn) && as.character(fn) %in% ex && !as.character(fn) %in% c("lmm_session_do", "lmm_candidates", "lmm_roles", "lmm_spec")) {
              nm <- setdiff(names(x), ""); if (length(nm)) {
                fm <- names(formals(get(as.character(fn), envir = asNamespace("lmmlab"))))
                if (!"..." %in% fm) expect_true(all(nm %in% fm), info = paste(basename(d), as.character(fn), paste(setdiff(nm, fm), collapse = ",")))
              }
            }
            for (a in as.list(x)) if (!missing(a)) walk(a)
          }
        }
        walk(e)
      }
    }
  }
})

test_that("vignettes are complete vignettes", {
  skip_if_not(has_src)
  v <- list.files(file.path(root, "vignettes"), pattern = "[.]Rmd$", full.names = TRUE)
  expect_gte(length(v), 4L)
  for (f in v) {
    l <- readLines(f, warn = FALSE); fm <- l[seq_len(which(l == "---")[2L])]
    title <- sub('^title: "(.*)"$', "\\1", grep("^title:", fm, value = TRUE))
    expect_true(any(grepl(paste0("VignetteIndexEntry\\{", gsub("([().])", "\\\\\\1", title), "\\}"), fm)), info = basename(f))
    expect_true(any(grepl("VignetteEngine\\{knitr::rmarkdown\\}", fm))); expect_true(any(grepl("VignetteEncoding\\{UTF-8\\}", fm)))
    # Static companion articles can have only hidden setup, with no engine examples.
    chunks <- grep("^```\\{r([ ,}]|$)", l, value = TRUE)
    examples <- chunks[!grepl("include\\s*=\\s*FALSE|eval\\s*=\\s*FALSE", chunks)]
    if (length(examples)) {
      expect_true(any(grepl("eval = engines_ok", l)), info = basename(f))
    }
  }
  desc <- read.dcf(file.path(root, "DESCRIPTION"))
  expect_equal(unname(desc[1L, "VignetteBuilder"]), "knitr")
  # vignette("name") references point at existing vignettes
  refs <- unique(unlist(lapply(docs(), function(d) regmatches(paste(readLines(d, warn = FALSE), collapse = "\n"), gregexpr('vignette\\("[^"]+"\\)', paste(readLines(d, warn = FALSE), collapse = "\n")))[[1L]])))
  refs <- gsub('vignette\\("|"\\)', "", refs)
  expect_true(all(refs %in% sub("[.]Rmd$", "", basename(v))), info = paste(setdiff(refs, sub("[.]Rmd$", "", basename(v))), collapse = ","))
})

test_that("every package used by the documents, examples and tests is declared", {
  skip_if_not(has_src)
  desc <- read.dcf(file.path(root, "DESCRIPTION"))
  dep <- function(f) { x <- unname(desc[1L, f]); trimws(sub("\\s*\\(.*$", "", strsplit(gsub("\n", " ", x), ",")[[1L]])) }
  declared <- c(dep("Imports"), dep("Suggests"), dep("Depends"))
  base_pkgs <- c("base", "stats", "utils", "tools", "grDevices", "graphics", "datasets", "methods", "grid", "lmmlab")
  files <- c(docs(), list.files(file.path(root, "R"), full.names = TRUE), list.files(file.path(root, "man"), pattern = "[.]Rd$", full.names = TRUE),
             list.files(file.path(root, "tests", "testthat"), pattern = "[.]R$", full.names = TRUE))
  used <- unique(unlist(lapply(files, function(f) { t <- paste(readLines(f, warn = FALSE), collapse = "\n"); sub("::$", "", regmatches(t, gregexpr("\\b[A-Za-z][A-Za-z0-9.]*::", t))[[1L]]) })))
  used <- setdiff(used, base_pkgs)
  expect_equal(setdiff(used, declared), character())
  # nothing declared that is never used (Depends and the engines through requireNamespace are used)
  used_ns <- unique(unlist(lapply(files, function(f) { t <- paste(readLines(f, warn = FALSE), collapse = "\n"); regmatches(t, gregexpr('(requireNamespace|skip_if_not_installed|library)\\("[A-Za-z0-9.]+"', t))[[1L]] })))
  used_ns <- unique(gsub('.*\\("|"$', "", used_ns))
  unused <- setdiff(declared, c(used, used_ns, base_pkgs, "R", "testthat", "knitr", "rmarkdown"))
  expect_equal(unused, character())
})

test_that("the prose carries no history: no stages, dates, plan codes or defect stories", {
  skip_if_not(has_src)
  bad <- c("\\bstage [0-9]+\\b", "\\bstage\\b", "[0-9]{4}-[0-9]{2}-[0-9]{2}", "\\bwave\\b", "\\bregression\\b", "was a bug", "used to ", "no longer", "\\bfixed in\\b", "\\bworkaround\\b", "\\bTODO\\b")
  rd <- list.files(file.path(root, "man"), pattern = "[.]Rd$", full.names = TRUE)
  for (f in c(docs(), rd)) {
    t <- paste(readLines(f, warn = FALSE), collapse = "\n")
    for (p in bad) expect_false(grepl(p, t, ignore.case = TRUE), info = paste(basename(f), p))
  }
})

test_that("the lists in the README equal the registry", {
  skip_if_not(has_src)
  r <- paste(readLines(file.path(root, "README.md"), warn = FALSE), collapse = "\n")
  for (id in lmm_cov_list()$id) expect_true(grepl(paste0("`", id, "`"), r, fixed = TRUE), info = id)
  for (fam in c("Gaussian", "binomial", "Poisson", "negative binomial", "Gamma", "beta")) expect_true(grepl(fam, r, fixed = TRUE), info = fam)
  expect_setequal(lmm_family_list()$family, c("gaussian", "binomial", "poisson", "nbinom2", "Gamma", "beta"))
  expect_equal(nrow(lmm_ranef_list()), 3L)
  # a vignette that shows a structure by name names a registered one
  v <- list.files(file.path(root, "vignettes"), pattern = "[.]Rmd$", full.names = TRUE)
  ids <- c(lmm_cov_list()$id, lmm_ranef_list()$id)
  for (f in v) {
    used <- unique(unlist(regmatches(readLines(f, warn = FALSE), gregexpr('(resid|ranef) = "[A-Za-z0-9_]+"', readLines(f, warn = FALSE)))))
    expect_true(all(sub('.*"([^"]+)"', "\\1", used) %in% ids), info = basename(f))
  }
})
