# Stage 0: capability probe  (read-only: fits models on bundled reference data)
# Output: inst/capability/capability-matrix.csv  (one row per family x structure x engine cell)
# Run:  Rscript scripts/probe/00-capability-probe.R   (from package root)
suppressPackageStartupMessages({library(nlme); library(lme4); library(mmrm); library(glmmTMB)})
res <- list()
# Convergence evidence per engine (NA = engine gives no flag; errors on failure instead).
conv_of <- function(fit) {
  tryCatch({
    if (inherits(fit, "glmmTMB")) isTRUE(fit$sdr$pdHess) && identical(as.integer(fit$fit$convergence), 0L)
    else if (inherits(fit, "merMod")) {
      oi <- fit@optinfo
      length(oi$conv$lme4$messages) == 0L && (is.null(oi$conv$opt) || identical(as.integer(oi$conv$opt), 0L)) && !lme4::isSingular(fit)
    }
    else if (inherits(fit, "mmrm")) identical(as.integer(fit$opt_details$convergence), 0L)
    else NA
  }, error = function(e) NA)
}
probe <- function(model, family, structure, engine, expr) {
  t0 <- proc.time()[["elapsed"]]; msgs <- character()
  fit <- tryCatch(withCallingHandlers(expr,
           warning = function(w) { msgs <<- c(msgs, paste("W:", conditionMessage(w))); invokeRestart("muffleWarning") },
           message = function(m) { msgs <<- c(msgs, paste("M:", conditionMessage(m))); invokeRestart("muffleMessage") }),
         error = function(e) structure(list(msg = conditionMessage(e)), class = "probe_err"))
  el <- round(proc.time()[["elapsed"]] - t0, 2)
  row <- data.frame(model = model, family = family, structure = structure, engine = engine,
                    status = NA_character_, converged = NA, logLik = NA_real_, npar = NA_integer_, secs = el,
                    note = NA_character_, stringsAsFactors = FALSE)
  if (inherits(fit, "probe_err")) {
    row$status <- "error"; row$note <- substr(gsub("\\s+", " ", fit$msg), 1, 200)
  } else {
    ll <- tryCatch(logLik(fit), error = function(e) NULL)
    if (!is.null(ll)) { row$logLik <- as.numeric(ll); row$npar <- as.integer(attr(ll, "df")) }
    row$converged <- conv_of(fit)
    row$status <- if (isFALSE(row$converged)) "nonconverged" else if (length(msgs)) "ok_with_messages" else "ok"
    if (length(msgs)) row$note <- substr(gsub("\\s+", " ", paste(unique(msgs), collapse = " | ")), 1, 200)
  }
  res[[length(res) + 1L]] <<- row; invisible(row)
}
unsup <- function(model, family, structure, engine, why)
  res[[length(res) + 1L]] <<- data.frame(model = model, family = family, structure = structure, engine = engine,
      status = "unsupported_by_design", converged = NA, logLik = NA_real_, npar = NA_integer_, secs = 0, note = why, stringsAsFactors = FALSE)

# NOTE: structure labels are MATHEMATICAL names. glmmTMB `cs` is heterogeneous (= CSH) and
# `toep` is heterogeneous (= TOEPH); the engine function name is stored in the registry, not here.
# ---- A. Marginal (MMRM), visit factor: mmrm::fev_data -------------------------------------------
d <- fev_data; d <- d[!is.na(d$FEV1), ]; d$AVISIT <- factor(d$AVISIT); d$VISITN <- as.numeric(d$AVISIT)
d$USUBJID <- factor(d$USUBJID); d <- d[order(d$USUBJID, d$VISITN), ]
fx <- FEV1 ~ ARMCD * AVISIT + FEV1_BL
M <- "A_marginal_fev"
mm <- function(s, cov) probe(M, "gaussian", s, "mmrm", mmrm(as.formula(paste("FEV1 ~ ARMCD * AVISIT + FEV1_BL +", cov)), data = d))
mm("UN", "us(AVISIT | USUBJID)"); mm("TOEP", "toep(AVISIT | USUBJID)"); mm("TOEPH", "toeph(AVISIT | USUBJID)")
mm("AR1", "ar1(AVISIT | USUBJID)"); mm("ARH1", "ar1h(AVISIT | USUBJID)"); mm("CS", "cs(AVISIT | USUBJID)")
mm("CSH", "csh(AVISIT | USUBJID)"); mm("ANTE1", "ad(AVISIT | USUBJID)"); mm("ANTE1H", "adh(AVISIT | USUBJID)")
probe(M, "gaussian", "SP_EXP", "mmrm", mmrm(FEV1 ~ ARMCD * AVISIT + FEV1_BL + sp_exp(VISITN | USUBJID), data = d))
probe(M, "gaussian", "SP_GAU", "mmrm", mmrm(FEV1 ~ ARMCD * AVISIT + FEV1_BL + sp_gau(VISITN | USUBJID), data = d))
absent <- c(VC = "vc", DIAG_HET = "diag", ARMA11 = "arma", SP_SPH = "sp_sph", SP_LIN = "sp_lin")
stopifnot(!any(absent %in% mmrm::cov_types()))   # executable evidence, not memory
for (i in names(absent)) unsup(M, "gaussian", i, "mmrm", paste0("`", absent[[i]], "` is not in mmrm::cov_types()"))
gl <- function(s, cor, wt = NULL) probe(M, "gaussian", s, "nlme_gls",
  gls(fx, data = d, correlation = cor, weights = wt, method = "REML"))
gl("UN", corSymm(form = ~ VISITN | USUBJID), varIdent(form = ~ 1 | AVISIT))
gl("CS", corCompSymm(form = ~ VISITN | USUBJID)); gl("CSH", corCompSymm(form = ~ VISITN | USUBJID), varIdent(form = ~ 1 | AVISIT))
gl("AR1", corAR1(form = ~ VISITN | USUBJID)); gl("ARH1", corAR1(form = ~ VISITN | USUBJID), varIdent(form = ~ 1 | AVISIT))
gl("ARMA11", corARMA(form = ~ VISITN | USUBJID, p = 1, q = 1))
gl("CAR1", corCAR1(form = ~ VISITN | USUBJID)); gl("SP_EXP", corExp(form = ~ VISITN | USUBJID))
gl("SP_GAU", corGaus(form = ~ VISITN | USUBJID)); gl("SP_SPH", corSpher(form = ~ VISITN | USUBJID))
gl("SP_LIN", corLin(form = ~ VISITN | USUBJID))
gl("DIAG_HET", NULL, varIdent(form = ~ 1 | AVISIT)); gl("VC", NULL)
stopifnot(!any(grepl("toep|ante|autoreg", getNamespaceExports("nlme"), ignore.case = TRUE)))   # executable evidence
for (i in c("TOEP", "TOEPH", "ANTE1", "ANTE1H")) unsup(M, "gaussian", i, "nlme_gls", "no Toeplitz / ante-dependence corStruct class exported by nlme")
tmb <- function(s, term, disp = ~ 0) probe(M, "gaussian", s, "glmmTMB",
  glmmTMB(as.formula(paste("FEV1 ~ ARMCD * AVISIT + FEV1_BL +", term)), data = d, dispformula = disp, REML = TRUE))
tmb("UN", "us(0 + AVISIT | USUBJID)"); tmb("CSH", "cs(0 + AVISIT | USUBJID)"); tmb("AR1", "ar1(0 + AVISIT | USUBJID)")
tmb("TOEPH", "toep(0 + AVISIT | USUBJID)"); tmb("ARH1", "hetar1(0 + AVISIT | USUBJID)"); tmb("DIAG_HET", "diag(0 + AVISIT | USUBJID)")
tmb("VC", "homdiag(0 + AVISIT | USUBJID)")
tmb("CS", "homcs(0 + AVISIT | USUBJID)"); tmb("TOEP", "homtoep(0 + AVISIT | USUBJID)")
d$times <- glmmTMB::numFactor(d$VISITN)
tmb("SP_EXP", "exp(0 + times | USUBJID)"); tmb("SP_GAU", "gau(0 + times | USUBJID)")
nocov <- c("ad", "adh", "ante", "arma", "sph", "lin")   # executable evidence, not memory
stopifnot(!any(nocov %in% names(glmmTMB:::.valid_covstruct)))
for (i in c("ANTE1", "ANTE1H", "ARMA11", "SP_SPH", "SP_LIN")) unsup(M, "gaussian", i, "glmmTMB", "no such structure in glmmTMB:::.valid_covstruct")
unsup(M, "gaussian", "ALL_R_STRUCTURES", "lme4", "no residual-side correlation structure; G-side only (emulation via observation-level RE not attempted)")

# ---- B. Random effects, continuous time: lme4::sleepstudy ----------------------------------------
s <- lme4::sleepstudy; M <- "B_ranef_sleepstudy"
probe(M, "gaussian", "RI", "lme4", lmer(Reaction ~ Days + (1 | Subject), s, REML = TRUE))
probe(M, "gaussian", "RI_SLOPE_UN", "lme4", lmer(Reaction ~ Days + (Days | Subject), s, REML = TRUE))
probe(M, "gaussian", "RI_SLOPE_DIAG", "lme4", lmer(Reaction ~ Days + (Days || Subject), s, REML = TRUE))
probe(M, "gaussian", "RI", "nlme_lme", lme(Reaction ~ Days, s, random = ~ 1 | Subject, method = "REML"))
probe(M, "gaussian", "RI_SLOPE_UN", "nlme_lme", lme(Reaction ~ Days, s, random = ~ Days | Subject, method = "REML"))
probe(M, "gaussian", "RI_SLOPE_DIAG", "nlme_lme", lme(Reaction ~ Days, s, random = list(Subject = pdDiag(~ Days)), method = "REML"))
probe(M, "gaussian", "RI", "glmmTMB", glmmTMB(Reaction ~ Days + (1 | Subject), s, REML = TRUE))
probe(M, "gaussian", "RI_SLOPE_UN", "glmmTMB", glmmTMB(Reaction ~ Days + (Days | Subject), s, REML = TRUE))
probe(M, "gaussian", "RI_SLOPE_DIAG", "glmmTMB", glmmTMB(Reaction ~ Days + diag(Days | Subject), s, REML = TRUE))
unsup(M, "gaussian", "RI_*", "mmrm", "mmrm has no random-effect (G-side) terms")

# ---- C. G + R, continuous time: nlme::Orthodont / sleepstudy -------------------------------------
o <- as.data.frame(Orthodont); M <- "C_GplusR_orthodont"
probe(M, "gaussian", "RI+CAR1", "nlme_lme", lme(distance ~ age * Sex, o, random = ~ 1 | Subject, correlation = corCAR1(form = ~ age | Subject), method = "REML"))
probe(M, "gaussian", "RI+EXP", "nlme_lme", lme(distance ~ age * Sex, o, random = ~ 1 | Subject, correlation = corExp(form = ~ age | Subject), method = "REML"))
probe(M, "gaussian", "RI+varIdent(Sex)", "nlme_lme", lme(distance ~ age * Sex, o, random = ~ 1 | Subject, weights = varIdent(form = ~ 1 | Sex), method = "REML"))
s$Dayf <- factor(s$Days)
probe("C_GplusR_sleepstudy", "gaussian", "RI+AR1", "glmmTMB", glmmTMB(Reaction ~ Days + (1 | Subject) + ar1(0 + Dayf | Subject), s, REML = TRUE))
probe("C_GplusR_sleepstudy", "gaussian", "RI+VARIDENT(disp)", "glmmTMB", glmmTMB(Reaction ~ Days + (1 | Subject), s, dispformula = ~ Dayf, REML = TRUE))
unsup("C_GplusR", "gaussian", "any", "lme4", "no residual correlation / variance function")
unsup("C_GplusR", "gaussian", "any", "mmrm", "no G-side terms")

# ---- D. GLMM: lme4::cbpp (binomial, 4 periods), grouseticks (count), sleepstudy (Gamma) ---------
b <- lme4::cbpp; b$period <- factor(b$period); M <- "D_glmm_cbpp"
probe(M, "binomial", "RI", "lme4", glmer(cbind(incidence, size - incidence) ~ period + (1 | herd), b, family = binomial))
probe(M, "binomial", "RI_nAGQ10", "lme4", glmer(cbind(incidence, size - incidence) ~ period + (1 | herd), b, family = binomial, nAGQ = 10))
probe(M, "binomial", "DIAG_HET", "lme4", glmer(cbind(incidence, size - incidence) ~ period + (0 + period || herd), b, family = binomial, control = glmerControl(check.nobs.vs.nRE = "ignore")))
probe(M, "binomial", "UN", "lme4", glmer(cbind(incidence, size - incidence) ~ period + (0 + period | herd), b, family = binomial, control = glmerControl(check.nobs.vs.nRE = "ignore")))
probe(M, "binomial", "RI", "glmmTMB", glmmTMB(cbind(incidence, size - incidence) ~ period + (1 | herd), b, family = binomial))
probe(M, "binomial", "CSH", "glmmTMB", glmmTMB(cbind(incidence, size - incidence) ~ period + cs(0 + period | herd), b, family = binomial))
probe(M, "binomial", "AR1", "glmmTMB", glmmTMB(cbind(incidence, size - incidence) ~ period + ar1(0 + period | herd), b, family = binomial))
probe(M, "binomial", "UN", "glmmTMB", glmmTMB(cbind(incidence, size - incidence) ~ period + us(0 + period | herd), b, family = binomial))
probe(M, "betabinomial", "RI", "glmmTMB", glmmTMB(cbind(incidence, size - incidence) ~ period + (1 | herd), b, family = betabinomial))
b$prop <- (b$incidence + 0.5) / (b$size + 1)
probe(M, "beta", "RI", "glmmTMB", glmmTMB(prop ~ period + (1 | herd), b, family = beta_family()))
unsup(M, "binomial", "any", "nlme", "glmmPQL is quasi-likelihood: logLik/AIC invalid; excluded by design")
unsup(M, "binomial", "any", "mmrm", "Gaussian only")
g <- lme4::grouseticks; g$YEAR <- factor(g$YEAR); M <- "D_glmm_grouseticks"
probe(M, "poisson", "RI", "lme4", glmer(TICKS ~ YEAR + HEIGHT + (1 | BROOD), g, family = poisson))
probe(M, "poisson", "RI", "glmmTMB", glmmTMB(TICKS ~ YEAR + HEIGHT + (1 | BROOD), g, family = poisson))
probe(M, "nbinom2", "RI", "glmmTMB", glmmTMB(TICKS ~ YEAR + HEIGHT + (1 | BROOD), g, family = nbinom2))
probe(M, "nbinom2", "RI", "lme4", glmer.nb(TICKS ~ YEAR + HEIGHT + (1 | BROOD), g))
M <- "D_glmm_sleepstudy"
probe(M, "Gamma_log", "RI_SLOPE_UN", "lme4", glmer(Reaction ~ Days + (Days | Subject), s, family = Gamma(link = "log")))
probe(M, "Gamma_log", "RI_SLOPE_UN", "glmmTMB", glmmTMB(Reaction ~ Days + (Days | Subject), s, family = Gamma(link = "log")))
probe(M, "Gamma_log", "RI+AR1", "glmmTMB", glmmTMB(Reaction ~ Days + (1 | Subject) + ar1(0 + Dayf | Subject), s, family = Gamma(link = "log")))

out <- do.call(rbind, res)
out$engine_versions <- paste0("R ", getRversion(), "; nlme ", packageVersion("nlme"), "; lme4 ", packageVersion("lme4"),
  "; mmrm ", packageVersion("mmrm"), "; glmmTMB ", packageVersion("glmmTMB"))
dir.create("inst/capability", showWarnings = FALSE, recursive = TRUE)
write.csv(out, "inst/capability/capability-matrix.csv", row.names = FALSE)
print(out[, c("model", "family", "structure", "engine", "status", "logLik", "npar", "secs")], row.names = FALSE)
cat("\nstatus counts:\n"); print(table(out$status))
