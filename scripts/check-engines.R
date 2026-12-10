#!/usr/bin/env Rscript

required <- c("nlme", "mmrm", "lme4", "glmmTMB", "TMB", "Matrix", "emmeans", "MASS")
versions <- vapply(required, function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) stop("Missing validation dependency: ", pkg)
  as.character(utils::packageVersion(pkg))
}, character(1))
print(c(R = as.character(getRversion()), platform = R.version$platform,
        lmmlab = read.dcf("DESCRIPTION")[1L, "Version"], versions))
Sys.setenv(LMMLAB_ENGINE_TESTS = "1")
testthat::test_local(filter = "^((registry|spec)-engines|registry-capability|visit-contrast|epil-counts)$",
                     reporter = "summary")
