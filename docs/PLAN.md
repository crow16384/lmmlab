# lmmlab — design and roadmap

Working name: `lmmlab`. Designed from scratch; no code or conventions inherited from other packages.
Status: planning (stage 0 not started). Decisions below are owner-approved unless marked OPEN.

## 0. Goal

An R package for longitudinal mixed models with a five-step workflow:

1. get the data
2. define variable roles
3. select a model
4. compare covariance structures and matrices (G / R), explore best selection
5. produce diagnostic print and plots

Requirements: every step deterministic and grounded in R libraries; models and covariance
structures are justified (registry with literature) and the user can select, modify and override;
friendly interface inside R / RStudio.

## 1. Approved scope (owner decisions)

| # | Decision |
|---|----------|
| D1 | Engines in v1: `nlme`, `mmrm`, `lme4`, `glmmTMB` |
| D2 | Response models: LMM **and** GLMM |
| D3 | Use cases: clinical-trial MMRM (visit factor) **and** general biostatistics (continuous time, random slopes) |
| D4 | `ggplot2` is a hard dependency (Imports) and used actively for all plots |
| D5 | Interface order: console wizard + scripting API first; Shiny gadget/addin is v2 |
| D6 | GLMM families v1: binomial (logit), poisson, nbinom2, Gamma, beta/betabinomial where the engine supports them. Ordinal/multinomial deferred |
| D7 | Delivery: one path through stages 0-11, with an intermediate cut after stage 8 (working LMM package), then GLMM |

## 2. Principles

1. **Single source of truth**: every step yields an explicit spec object (S3 list, class + schema version). `lmm_replay(spec)` rebuilds any result.
2. **Determinism**: no randomness in selection. Fixed candidate order (registry order). Ties broken by criterion -> parameter count -> registry order. Anything stochastic (simulated residuals, bootstrap) takes an explicit seed; default seed derives from the spec hash. Package/R versions are stored in results.
3. **Transparency**: each recommendation carries its rationale (why admissible / why rejected) and literature reference; the user can override anything, the program never overrides silently.
4. **Engines as adapters**: the core knows only the structure registry and the unified fit record, never engine syntax.
5. **Minimal dependencies**: Imports = stats, utils, nlme, ggplot2, cli. Other engines in Suggests, loaded lazily; `lmm_engines()` reports availability/versions. Base R + survival style preferred over tidyverse.
6. **Reproducibility**: `lmm_code(spec)` emits a plain R script reproducing the analysis without the package.
7. **Build-on-command**: R CMD build/check, vignette renders and site builds only when explicitly commanded.

## 3. Architecture

```
data -> roles -> family/engine -> mean model -> candidate grid -> fit -> select -> diagnose
          ^   structure registry + engine capability matrix (family x structure x engine)   ^
                        console wizard / scripting API on top of all layers
```

### L1 Data — `lmm_data()`
Long format enforced (report if wide). Structured check results: duplicate subject x time, missingness pattern (monotone dropout vs intermittent), balance and obs per subject, equal vs unequal spacing, within-subject constancy of covariates, types/levels, singleton subjects. Diagnostic only; never modifies data.

### L2 Roles — `lmm_roles()`
Roles: `response`, `subject`, `time_cont`, `time_cat` (visit factor), `group`, `baseline`, `covariates_fixed`, `cluster_outer`, `weights`, `ignore`. Auto-proposal by rules (type, name, uniqueness within subject), user confirms/edits. Validator returns errors and warnings. Roles gate admissible structures (AR1/TOEP need a visit factor; `sp_exp`/CAR1 need continuous time). `time_cont` and `time_cat` may refer to one variable in two forms — an explicit user decision. Response type detection: continuous / binary / count / positive-continuous / proportion -> family proposal.

### L3 Model spec — `lmm_spec()`
Families of model:

| Family | G | R | Engines |
|---|---|---|---|
| A. Marginal (MMRM) | none | structured over visits | mmrm, nlme::gls, glmmTMB |
| B. Random effects | intercept / slope / correlation | sigma^2 I | lme4, nlme::lme, glmmTMB |
| C. Mixed G + R | yes | structured (AR1, spatial, varIdent) | nlme::lme, glmmTMB |

Fixed part built from roles (time, group, time x group, covariates, baseline), editable. Estimation REML/ML (REML Gaussian only), df method (Satterthwaite / Kenward-Roger / residual where supported), heterogeneity by group. `print` shows the equivalent call on every target engine.

### L4 Structure registry (central)
Stored as data + constructors, not code branches. Per structure: `id`, name, side (`G` | `R` | `latent`), matrix formula (LaTeX) and `build_matrix(theta, times)`, parameter count as function of visits `p`, requirements (visit factor vs continuous time, equal spacing, min `p`), nesting edges (CS < CSH < UN; AR1 < TOEP ...) for valid LRTs, per-engine mapping with status (`native` | `emulated` | `unsupported`) and syntax, literature (Verbeke & Molenberghs 2000; Pinheiro & Bates 2000; Fitzmaurice et al. 2011).

Initial catalogue. R-side: VC/diag, CS, CSH, AR1, ARH1, ARMA(1,1), TOEP, TOEPH, ANTE(1) and heterogeneous, UN, spatial exp/gau/sph/lin, varIdent (group/visit), varPower/varExp. G-side: random intercept; intercept+slope (correlated / uncorrelated); +quadratic; factor-analytic (rank-reduced) as extension. Combinations: RI + AR1; RI + exp (Diggle).

The capability matrix is **not** written from memory: stage 0 probes every family x structure x engine cell on reference data and stores the result as a fixture; a test fails on version drift.

### L5 Candidates — `lmm_candidates()`, `lmm_plan()`
Two-stage strategy: (1) mean fixed at the maximal model (saturated time x group + covariates); compare covariance structures (REML for Gaussian). (2) Selected structure fixed; reduce the mean part under ML (LRT) or Wald/df-corrected tests; final refit REML. Grid = family x G x R, filtered by roles and data (e.g. TOEPH impossible at p = 3; AR1 excluded for unequal spacing). User can exclude (with reason) or add custom structures via `lmm_cov_custom()` implementing the registry interface. `lmm_plan()` previews model count, time estimate, exclusions and reasons before running; hard upper cap, user-adjustable.

### L6 Fitting — unified `lmm_fit`
Fields: engine, call, status (`ok`/`warning`/`singular`/`nonconverged`/`error`), captured warnings, logLik, npar (REML-aware), nobs, AIC/AICc/BIC, covariance parameters, per-subject G/R/V = ZGZ' + R extracted uniformly, residuals (marginal, conditional, Pearson, Cholesky-transformed), spec hash, timing. Per-engine adapters; no silent engine substitution — unsupported cells are reported and the user chooses. Deterministic optimizer ladder with fixed starts (e.g. nlminb -> BFGS), the used variant recorded. Fits are independent (parallel-safe); sorting after collection so results never depend on completion order.

### L7 Selection — `lmm_compare()`, `lmm_select()`
Table: model, npar, logLik, AIC, AICc, BIC, delta and Akaike weights, status, comparability. LRT only between nested models (registry edges) with identical fixed part and estimation method; variance-component tests on the boundary use 0.5 chi2_k + 0.5 chi2_{k+1}, flagged where applied. Default criterion BIC (switchable AICc/AIC); a "corridor" of near-equivalent models is shown. Non-converged / singular models excluded with the reason shown; user can force any back. `lmm_select(cmp, id=)` manual choice kept next to the automatic recommendation. **Comparison groups**: separate by engine, family, link and likelihood approximation; no cross-engine IC by default.

### L8 Diagnostics — `lmm_diagnose()`, print + plot (ggplot2, one theme)
Print: convergence, singular fits, boundary variance estimates, missingness by visit, influential subjects, model vs empirical covariance. Plots: residual vs fitted (marginal/conditional); QQ and histogram of Cholesky-transformed residuals; residuals by time/visit; empirical vs model variogram (continuous time); ACF of transformed residuals; BLUP QQ and scatter matrix; observed vs predicted by visit and group, spaghetti with model curve; heatmaps of G, R, V and correlation next to empirical; leave-one-subject-out influence (Cook's D for fixed effects and covariance parameters, deterministic); dot plot of criteria deltas across candidates.

GLMM diagnostics: simulation-based quantile residuals (own implementation via `simulate()`, seed derived from spec hash; `DHARMa` optional cross-check in Suggests), dispersion and zero-inflation tests, binned residuals (binary), calibration plot (observed vs predicted by decile), residuals by visit/time, BLUP QQ, leave-one-subject-out influence, singularity flags. Conditional vs marginal means via `emmeans` or own integration (optional).

### L9 Interface — console wizard + scripting API
- API is first-class: `data |> lmm_roles(...) |> lmm_spec(...) |> lmm_candidates() |> lmm_fit_all() |> lmm_compare() |> lmm_diagnose()`.
- Wizard is a thin layer over the API: state machine `data -> roles -> family/engine -> mean model -> structure catalogue -> plan -> fit -> compare -> select -> diagnose -> export`, back-navigation at every step, transition table as data (no hard-coded branching).
- Every wizard choice appends to a replayable log; `lmm_code()` returns a clean script; `lmm_session_save()` / `lmm_session_load()`.
- Output via `cli`, choices via `utils::menu`; all questions go through one injectable `prompt` function so the wizard is testable with scripted input; non-interactive mode on pre-set answers (CI, reruns).
- API returns structured objects (tables, ggplot objects, descriptions) that the wizard only renders — the same layer will feed a Shiny gadget/addin in v2.

## 4. GLMM specifics (shapes the architecture)

- No separate R matrix: within-subject correlation lives on the G side (latent link scale); dispersion comes from the family (nbinom, betabinomial, Gamma), `dispformula`, or an observation-level random effect. The registry marks each structure `G` / `R` / `latent`; R-side structures are unavailable for non-Gaussian families and the package says why.
- Estimation is ML (Laplace; `nAGQ` for lme4 with a single scalar random effect). Information criteria only within one family, link, engine and approximation.
- `nlme` is **not** used for GLMM (`MASS::glmmPQL` is quasi-likelihood, AIC invalid). `mmrm` is Gaussian only. Reported, never substituted silently.
- Conditional (subject-specific) vs marginal interpretation is stated explicitly in outputs.
- Capability matrix is 3-D: family x structure x engine.

Engine coverage (to be CONFIRMED by stage 0 probe, not trusted from this table):

| | nlme | mmrm | lme4 | glmmTMB |
|---|---|---|---|---|
| LMM marginal (R) | gls | yes | no | yes |
| LMM random effects (G) | lme | no | lmer | yes |
| LMM G + R | lme + correlation + varFunc | no | no | partial |
| GLMM | no | no | glmer (G only) | yes (structured G) |

## 5. Dependencies

Imports: stats, utils, nlme, ggplot2, cli. Suggests (lazy): lme4, mmrm, glmmTMB, emmeans, DHARMa, Matrix, testthat.

## 6. Verification

- Cross-engine equivalence: same model through different engines gives logLik within tolerance (e.g. UN / AR1 on `mmrm::fev_data`); discrepancies documented.
- Reference datasets: `nlme::Orthodont`, `nlme::BodyWeight`, `nlme::Ovary`, `nlme::Oxboys`, `lme4::sleepstudy`, `mmrm::fev_data`; GLMM sets to be chosen in stage 0 (e.g. `lme4::cbpp`, `lme4::grouseticks`, glmmTMB datasets).
- Published examples (Verbeke & Molenberghs). Where SAS ground truth is needed: write a probe `.sas` script (`scripts/sas/`) for the owner to run and paste back — never assert SAS semantics from memory.
- Property tests: `build_matrix` symmetric positive definite; registry parameter count == engine npar.
- Determinism tests: two runs byte-identical; invariant to row order of the data.
- Golden tests for comparison tables and `print` output; snapshot tests for plots.
- Capability probe doubles as a version-drift test.

## 7. Roadmap

| Stage | Content | Acceptance |
|---|---|---|
| 0 | Capability probe family x structure x engine; pin versions; fixtures | Capability matrix as data + drift test |
| 1 | Data, roles, validators (incl. response-type detection) | Tests on synthetic defects |
| 2 | Structure registry: matrices, parameter counts, nesting, G/R/latent side | Matrix properties; parameter counts match engines |
| 3 | Model spec and families; formula builder from roles | One spec prints code for every engine |
| 4 | Adapters nlme + mmrm -> `lmm_fit` | Equivalence on references |
| 5 | Adapters lme4 + glmmTMB (LMM + GLMM) | Matrix closed; remainder explicitly `unsupported` |
| 6 | Candidates, plan, fit-all, deterministic optimizer ladders | Two runs give identical table |
| 7 | Compare and select: AIC/AICc/BIC, boundary-corrected LRT, comparison groups | Known-answer tests |
| 8 | LMM diagnostics: print + plots — **cut: working LMM package** | Snapshot + visual review |
| 9 | GLMM diagnostics: quantile residuals, dispersion, calibration | Same |
| 10 | Console wizard, replay log, session save/load | End-to-end scripted-input scenario |
| 11 | Documentation and vignettes (MMRM, random slopes, spatial structures) | Built only on explicit command |

## 8. Risks

- **Parametrisation differences** between nlme / mmrm / glmmTMB (corAR1 + varIdent vs ar1h): adapters translate to a canonical form stored in the registry.
- **REML comparisons** with different fixed parts are invalid: package blocks and explains.
- **Boundary estimates** break standard tests: flag + mixture chi-square.
- **Engine version drift**: fixtures + versions stored in every fit.
- **Different df / p-values** across engines: df method explicit and always printed.
- **glmmTMB/glmer convergence** (singular, non-identifiable rich G structures): status + reason on every record, fixed optimizers and starts, no automatic "improvements".
- **Separation** in binary data: pre-fit check and warning.
- **Grid explosion** (GLMM x 4 engines): plan with time estimate and a hard cap.
- **Scope size of v1**: handled by stage order (cut after stage 8), not by dropping goals.

## 9. Open items

- OPEN: exact GLMM families confirmed by stage-0 probe (beta/betabinomial depend on engine support).
- OPEN: own simulated-residual implementation vs `DHARMa` as hard dependency (current choice: own, DHARMa optional).
- OPEN: marginal means via `emmeans` (Suggests) vs own integration.
- Next action: stage 0 (read-only capability probes on reference data; no changes to any system).

## 10. Stage 0 findings (probe: scripts/probe/00-capability-probe.R -> inst/capability/capability-matrix.csv)

Environment: R 4.6.2; nlme 3.1.172; lme4 2.1.0; mmrm 0.3.19; glmmTMB 1.1.15.2; TMB 1.9.25; Matrix 1.7.6 (system).

- **Host pitfall**: Matrix 1.8-0 (non-CRAN) made TMB random-effects models return NaN (even a plain RTMB toy). Matrix 1.7-6 fixes it. The package should run a startup self-test (`lmm_engines()`): tiny random-effect `glmmTMB` fit, report broken engine instead of failing deep inside a fit.
- **Cross-engine equivalence confirmed** (mmrm::fev_data, REML logLik): UN -1715.0411 (mmrm = gls = glmmTMB us); CSH -1718.704 (gls = glmmTMB `cs`); ARH1 -1722.4865 (mmrm = gls = glmmTMB `hetar1`); AR1 -1777.9646 (mmrm = gls, glmmTMB `ar1` -1777.9644); DIAG_HET -1734.15 (gls = glmmTMB `diag`); VC -1786.77 (gls = glmmTMB `homdiag`); TOEPH -1718.378 (mmrm `toeph` = glmmTMB `toep`).
- **Naming traps for the registry**: glmmTMB `cs` is HETEROGENEOUS (= CSH, not CS); glmmTMB `toep` is heterogeneous (= TOEPH); glmmTMB `ar1` is homogeneous; `diag` heterogeneous, `homdiag` homogeneous. The registry maps by mathematical definition, never by name.
- **npar conventions differ**: mmrm logLik df = covariance parameters only (UN: 10); gls/glmmTMB df = fixed + covariance (UN: 19). Fit record must store `npar_cov` and `npar_fixed` separately and state which convention each criterion uses; REML AIC/BIC must be computed by ONE package rule, not taken from the engine.
- mmrm 0.3.19 has no `ads`; supports us, toep, toeph, ar1, ar1h, ad, adh, cs, csh, sp_exp. nlme has no Toeplitz. lme4 is G-side only; mmrm is Gaussian marginal only.
- glmmTMB convergence: false-convergence warnings on several visit-factor structures (UN, CS, AR1, TOEP, ARH1, DIAG_HET on fev_data) with logLik still equal to the other engines; `diag(Days | Subject)` and RI+AR1 on sleepstudy gave a non-positive-definite Hessian (logLik NA). Status must be derived from convergence + Hessian, not from "no error".
- Harness lesson: glmmTMB structured-covariance fits on cbpp (cs/ar1/us) errored with "argument of length zero" inside the probe wrapper for an order-dependent reason, yet fit fine when called directly (cs logLik -84.95788, df 9). Fit engine must evaluate each fit in a clean, self-contained call (do.call with data object, no reliance on caller frame) — to be investigated at stage 4/5.
- Data too thin for G-structure checks: lme4 cbpp `(0+period||herd)` and `(0+period|herd)` gave identical logLik (-81.755, 56 obs, convergence warnings) — choose a richer binary longitudinal set for stage 5 tests.

## 11. Stage 1 status (data, roles, validators) — DONE

Implemented (base R only; Imports used: stats, utils, tools):
- `lmm_data()` -> `lmm_data` (data untouched, column info, md5 content hash, data-level issues D001-D007).
- `lmm_roles(x, ...)` / `lmm_propose_roles(x)` -> `lmm_study` = data + roles + profile + response type + issues. `lmm_roles` on an existing study updates only the named roles (`NULL` clears). `time_cont`/`time_cat` may share one column; any other double assignment is R005.
- Proposal is rule-based and conservative: exact lower-case name patterns by priority, type checks, `group` must be constant within subject; unmatched roles stay unset, remaining columns are listed as `covariate_candidates` (never auto-assigned).
- Issue catalogue (`.issue_catalog()`): D001-D007, R001-R012, C001-C010; severities error/warning/note; blocking set = D001, R001-R008, R011 (profile and C-checks are skipped when blocked). Tests enforce two-way reconciliation: every catalogue code is emitted by a planted-defect scenario and every emitted code is in the catalogue.
- Profile: obs per subject, per-level counts, subject classes (complete / monotone_dropout / late_entry / intermittent / no_observations), visit-pattern table (X/. strings, sorted n desc then pattern), equal-spacing flag on the global observed time grid, response NA count. Invariant to row order (tested).
- `lmm_response_type()`: binary / integer_nonneg (poisson, nbinom2, gaussian; user choice required) / proportion (beta) / positive_continuous (gaussian, Gamma) / continuous; non-finite values are check C003, not a type.
- Design decisions: R-level checks never mutate data; visit order = factor levels, or radix-sorted unique values for character; continuous-time levels are used for patterns only when <= 30 distinct values.
- Tests: 89 expectations in 20 tests green (`testthat::test_local`), no R CMD check run (build-on-command).
