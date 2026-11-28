# lmmlab — design and roadmap

Working name: `lmmlab`. Designed from scratch; no code or conventions inherited from other packages.
Status: stages 0-1 done and audited; stage 2 (structure registry) rebuilt after the audit (section 12). Decisions below are owner-approved unless marked OPEN.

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
- Next action: none planned. Open: section 21 points are closed by section 22; build/check on request.
- OPEN: glmmTMB gaussian R-side fits on fev_data carry optimizer flag `false convergence (8)` although logLik equals the other engines to 1e-4; adapter policy (refit with another optimizer, or keep + flag) is decided at stage 4/5.

## 10. Stage 0 findings (probe: scripts/probe/00-capability-probe.R -> inst/capability/capability-matrix.csv)

Environment: R 4.6.2; nlme 3.1.172; lme4 2.1.0; mmrm 0.3.19; glmmTMB 1.1.15.2; TMB 1.9.25; Matrix 1.7.6 (system).

- **Host pitfall**: Matrix 1.8-0 (non-CRAN) made TMB random-effects models return NaN (even a plain RTMB toy). Matrix 1.7-6 fixes it. The package should run a startup self-test (`lmm_engines()`): tiny random-effect `glmmTMB` fit, report broken engine instead of failing deep inside a fit.
- **Cross-engine equivalence confirmed** (mmrm::fev_data, REML logLik): UN -1715.0411 (mmrm = gls = glmmTMB us); CSH -1718.704 (gls = glmmTMB `cs`); ARH1 -1722.4865 (mmrm = gls = glmmTMB `hetar1`); AR1 -1777.9646 (mmrm = gls, glmmTMB `ar1` -1777.9644); DIAG_HET -1734.15 (gls = glmmTMB `diag`); VC -1786.77 (gls = glmmTMB `homdiag`); TOEPH -1718.378 (mmrm `toeph` = glmmTMB `toep`).
- **Naming traps for the registry**: glmmTMB `cs` is HETEROGENEOUS (= CSH, not CS); glmmTMB `toep` is heterogeneous (= TOEPH); glmmTMB `ar1` is homogeneous; `diag` heterogeneous, `homdiag` homogeneous. The registry maps by mathematical definition, never by name.
- **npar conventions differ**: mmrm logLik df = covariance parameters only (UN: 10); gls/glmmTMB df = fixed + covariance (UN: 19). Fit record must store `npar_cov` and `npar_fixed` separately and state which convention each criterion uses; REML AIC/BIC must be computed by ONE package rule, not taken from the engine.
- mmrm 0.3.19 supports us, toep, toeph, ar1, ar1h, ad, adh, cs, csh, sp_exp, sp_gau (`mmrm::cov_types()`); no vc/diag/arma/sp_sph/sp_lin. mmrm `toep` is HOMOGENEOUS (4 parameters at p = 4), `toeph` heterogeneous (7). nlme exports no Toeplitz or ante-dependence corStruct class (there is no `corAutoRegressive`). glmmTMB has homogeneous `homcs`, `homtoep` and spatial `exp`/`gau`/`ou`/`mat` besides `cs`/`toep`/`ar1`/`hetar1`/`diag`/`homdiag`/`us`. lme4 is G-side only; mmrm is Gaussian marginal only.
- glmmTMB convergence: false-convergence warnings on several visit-factor structures (UN, CS, AR1, TOEP, ARH1, DIAG_HET on fev_data) with logLik still equal to the other engines; `diag(Days | Subject)` and RI+AR1 on sleepstudy gave a non-positive-definite Hessian (logLik NA). Status must be derived from convergence + Hessian, not from "no error".
- Harness lesson (corrected at the stage-2 audit): the glmmTMB cbpp cells (cs/ar1/us) failed with "argument of length zero" because the probe passed an lme4 `glmerControl()` object to `glmmTMB()`; it was a probe bug, not an order-dependent engine effect. Without it: cs logLik -84.95788 (pdHess TRUE), ar1 -87.32824, us not identifiable on 15 herds (pdHess FALSE, logLik NA). Rule: never pass one engine's control object to another; every fit is a self-contained call.
- Probe status now carries a `converged` flag per engine (glmmTMB: pdHess and optimizer code; lme4: no convergence messages and not singular; mmrm: optimizer code) and the status `nonconverged`. 15 of 86 cells are flagged; 8 are glmmTMB gaussian R-side fits on fev_data (`false convergence (8)`) whose logLik nevertheless equals mmrm/gls.
- Structure labels in the capability matrix are MATHEMATICAL names (glmmTMB `cs` is stored as CSH, `toep` as TOEPH). The earlier "sleepstudy glmmTMB RI -897.04 vs lme4 -893.23" gap is ML vs REML (glmmTMB ML -897.0393 = lmer ML -897.0393; lmer REML -893.2325), not an engine difference.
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

## 12. Stage 2 status (covariance-structure registry) — DONE, rebuilt after an audit

An independent audit of stages 0-2 found defects in the first stage-2 draft and in the stage-0 probe; the draft was replaced, not patched.

Defects found (each reproduced by a live probe, then fixed):
- **UN was wrong**: the registry gave 1 + p(p-1)/2 parameters (7 at p = 4), i.e. a homogeneous-variance correlation model; unstructured is p(p+1)/2 (10), as in mmrm `us` and gls `corSymm + varIdent`. The UN builder also normalised the Cholesky factor by columns instead of rows.
- **mmrm `toep` is homogeneous** (4 parameters) and native; the draft called it heterogeneous and "not available". mmrm also has `sp_gau`.
- A note claimed nlme has `corAutoRegressive`; no such class exists (nlme has no Toeplitz or ante-dependence class).
- glmmTMB has homogeneous `homcs` / `homtoep` and spatial `exp` / `gau`; the draft mapped math CS / TOEP onto the heterogeneous `cs` / `toep` as an "emulation", which fits a different model.
- Tests were partly tautological (builder round-trip through itself). The unresolved "order-dependent glmmTMB error" of stage 0 was a probe bug (an lme4 `glmerControl` object passed to `glmmTMB`).
- Unverifiable citations were removed; only references that are certain remain.

Design (R/cov.R, R/registry.R, inst/registry/*.csv):
- A structure is a correlation **kind** (ident, cs, ar1, toep, arma, ante, un, sp_exp/gau/sph/lin) x a heterogeneity flag; parameter count and builder derive from the same kind. theta = c(sd part, correlation part): one sigma when homogeneous, p sds when heterogeneous. UN: T unit lower-triangular filled in `lower.tri()` order, Corr = cov2cor(T T').
- 16 structures: VC, DIAG_HET, CS, CSH, AR1, ARH1, TOEP, TOEPH, ARMA11, ANTE1, ANTE1H, UN, SP_EXP, SP_GAU, SP_SPH, SP_LIN. `min_p`, `requires` (none / visit_index / time_coordinate) and `equal_spacing` are data. Index-based structures use the visit index only; spatial ones use time coordinates.
- Nesting = direct edges in the CSV, transitive closure computed in code, each edge verified numerically (a sub-structure matrix is reproduced by the super-structure).
- `inst/registry/engines.csv`: one row per structure x engine (4 engines; lme4 by wildcard), status native / emulated / unsupported / unprobed, executable syntax with placeholders (`<visit>`, `<subject>`, `<index>`, `<time>`, `<times>`), extra arguments. Latent-G use of visit structures (GLMM) is NOT registered: the cbpp probe cells were unusable (see section 10), so it is decided at stage 3/5 with richer GLMM data.
- API: `lmm_cov_list()`, `lmm_cov(id)`, `lmm_cov_npar()`, `lmm_cov_matrix()`, `lmm_cov_start()` (deterministic admissible start values), `lmm_cov_nested_in()`.

Verification:
- `test-cov-registry.R` (546 expectations): table integrity, closure, numeric nesting, npar = theta length at p = 2..6, hand-computed closed forms, UN round-trip of planted positive-definite matrices, identity with `nlme::corMatrix` (AR1, CS, ARMA11, exp/gau/spher/lin on unequal spacing) to 1e-12, classed errors. Mutation-checked: re-introducing the old UN bugs and an ARMA sign error makes the suite fail.
- `test-registry-capability.R` (287): registry <-> capability matrix reconciled in both directions.
- `test-registry-engines.R` (92, opt-in: `LMMLAB_ENGINE_TESTS=1`, a few minutes): the syntax stored in the registry is executed on `mmrm::fev_data` in mmrm, nlme::gls and glmmTMB: all 34 cells fit; covariance-parameter counts equal the registry in all 34; REML logLik agrees across engines for 11 structures (1e-6 relative); mmrm fitted matrices lie in the registry family; glmmTMB `cs`/`toep` heterogeneous and `homcs`/`homtoep` homogeneous confirmed.
- Probe rerun: 86 cells (was 68), `converged` flag added; 15 flagged `nonconverged` (8 are glmmTMB gaussian R-side fits whose logLik still equals mmrm/gls).


## 13. Stage 3 status (model specification, families, code generation) — DONE

Files: `R/spec.R`, `R/code.R`, `inst/registry/{families,ranef,ranef_engines}.csv`.

API: `lmm_spec(study, family, design, resid, ranef, time, interaction, baseline_by_time, fixed, estimation, df_method, link, nagq)`, `lmm_spec_engines()`, `lmm_code(spec, engine)`, `lmm_family_list()`, `lmm_ranef_list()`.

Design:
- A spec is a plain, hashable list (schema version, study data hash, roles, family/link, design, resid, ranef, time term, mean formula, estimation, df method, nAGQ). The hash covers the content, not how it was reached, so explicit options and applied defaults give the same hash. Applied defaults are recorded and printed.
- Designs: `marginal` (R-side over visits, Gaussian), `ranef` (G-side, Gaussian or GLMM), `mixed` (G + R, Gaussian, nlme only). Non-Gaussian families are `ranef` only; R-side structures are refused with the reason.
- Mean model is built from roles (group x time, baseline, covariates; options for additive terms and baseline x time) or given as `fixed`; non-syntactic names are back-ticked; time_cat and time_cont on one column get a separate `.lmm_visit` factor.
- Families: gaussian, binomial (logit/probit/cloglog), poisson, nbinom2, Gamma (log/inverse/identity), beta. Response type gates the family (counts need an explicit choice). betabinomial is deferred (needs a trials role).
- G structures: RI, RI_SLOPE_DIAG, RI_SLOPE_UN with per-engine syntax; nesting edges RI < RI_SLOPE_DIAG < RI_SLOPE_UN (variance components on the boundary; LRT correction at stage 6).
- Engine support per spec is computed from the registries (family x R structure x G structure x design); unsupported engines carry the reason (e.g. nlme for GLMM: quasi-likelihood; mixed: nlme only).
- `lmm_code()` emits self-contained, fully qualified code per engine (helper columns, ordering for nlme, binary recoding).

Verification:
- `test-spec.R` (189 expectations): defaults, hash, formula builder, 20+ early-failure cases with classed errors, exact code text, syntax validity of generated code over a spec grid, table consistency.
- `test-spec-engines.R` (111, opt-in `LMMLAB_ENGINE_TESTS=1`, ~4 min): the generated code is executed. Marginal UN/CSH/AR1/ARH1/CS/VC/TOEP/TOEPH/SP_EXP (also ML, covariates, KR df): mmrm, gls and glmmTMB agree on logLik (1e-6 relative) and coefficients (1e-3), and covariance parameter counts equal the registry. Random effects: lme4, lme and glmmTMB agree (RI, RI_SLOPE_UN). Mixed G+R equals the hand-written `lme` call to 1e-10. GLMM: binomial and poisson agree between lme4 and glmmTMB; nAGQ is honoured.
- Mutation check: restoring the old CS -> glmmTMB `cs` mapping makes the engine tests fail (see below).

Findings that shape later stages:
- `RI_SLOPE_DIAG`, REML, sleepstudy: the intercept SD goes to the boundary (0.02); glmmTMB returns a non-positive-definite Hessian and logLik NA while lme4 and lme agree (-871.8346); under ML all three agree (-876.0016). The adapter must report this as a flagged fit, not as a number.
- Gamma(log) RI_SLOPE_UN on sleepstudy: coefficients agree (5.532/5.533, 0.0338) but logLik is -863.97 (lme4) vs -866.02 (glmmTMB), with different dispersion estimates (0.0827 vs 0.0809). Information criteria are compared within one engine only, as already planned; nbinom2 shows the same kind of gap (glmer.nb alternates theta, glmmTMB estimates it jointly; within 0.5).
- `lme4::grouseticks$INDEX` is a factor; the roles validator correctly refuses it as continuous time (R007).

## 14. Stage 4 status (unified `lmm_fit`, adapters mmrm + nlme) — DONE

Files: `R/fit.R`, `R/adapt-mmrm.R`, `R/adapt-nlme.R`, `R/extract.R`; `inst/registry/ranef.csv` gained `npar`.

API: `lmm_fit(spec, study, engine)`, `lmm_coef()`, `lmm_cov_matrices()`, `lmm_residuals()`; `print.lmm_fit`.

Contract (the same record for every engine; stage 5 plugs lme4 and glmmTMB into it):
- `lmm_fit` runs `lmm_code()` output in a clean environment, captures every warning and message, and never raises on engine failure: an engine error is a record with status `error` and the message. The study data hash must match the spec (`lmmlab_hash_mismatch`). The engine default (first implemented and supported: mmrm, nlme) is recorded and printed; an unsupported or unimplemented engine is a classed error, never a silent substitution.
- Status, worst wins: `ok < warning < singular < nonconverged < error`. `nonconverged`: optimizer code, non-positive-definite Hessian or `apVar`, convergence warnings, non-finite logLik. `singular`: relative random-effect covariance (G / sigma^2) or fitted correlation matrix with a min eigenvalue < 1e-8 (SD scale 1e-4, the lme4 `isSingular` convention). `warning`: any other warning, or a covariance-parameter count that differs from the registry.
- Information criteria (package convention, stored with their components `k`, `n`, `logLik` so stage 7 can recompute): REML `k` = covariance parameters, `n` = nobs - rank(X); ML `k` = fixed + covariance parameters, `n` = nobs; AICc = AIC + 2k(k+1)/(n-k-1). SAS parity of this convention is NOT asserted; if needed, a `.sas` probe is written for the owner to run (ruling 2026-10-25).
- Rows are matched by data row names and verified by an independent identity (engine marginal fitted values = X beta from the model matrix); a mismatch is an `error` record.
- Extraction is uniform: per-subject `V = Z G Z' + R` with its parts (`lmm_cov_matrices`; marginal models have `G = NULL`, `V = R`), coefficient table (`estimate, se, df, statistic, p.value` with the df method named), residuals marginal / conditional / Pearson / Cholesky-decorrelated (`lmm_residuals`). mmrm spatial structures expose no per-subject matrix (`lmmlab_not_available`; use nlme).

Verification (`test-fit.R`, 143 expectations; fits mmrm and nlme on fev_data and sleepstudy):
- mmrm and gls give the same logLik (1e-7), IC and fixed effects, and per-subject covariance matrices that agree for all 197 subjects (UN, AR1, CSH; relative 1e-4); ML agrees too.
- IC formulas are checked against hand computation for REML and ML.
- `V = Z G Z' + R` holds to 1e-8 for every subject (RI, RI_SLOPE_UN, RI_SLOPE_DIAG, RI + SP_EXP); VC and DIAG_HET matrices against `sigma^2` and the varIdent ratios.
- Marginal residuals equal y - X beta from an independent model matrix; Cholesky residuals reconstruct r = L r*, are NA-free, have unit mean square and agree between engines.
- Natural failures: `lme` with RI + slope + SP_EXP on sleepstudy -> `error` (nlminb iteration limit); a degenerate UN (two identical visits) -> `error` in both engines; a random intercept with no between-subject variance -> non-`ok` status via `apVar`. Status rules are exercised on a real extraction with controlled defects.
- Two runs give identical records (`identical()` on numbers, coefficient table, frame, reasons, code).

Open points:
- A natural `singular`-only example needs lme4 (stage 5); the rule itself is tested via controlled defects.
- Optimizer ladders and fixed starts are stage 6; here one attempt is made and `optimizer` is recorded.
- `weights` and `cluster_outer` roles are still unused by `lmm_spec`.

## 15. Stage 5 status (adapters lme4 + glmmTMB, LMM and GLMM) — DONE

Files: `R/adapt-lme4.R`, `R/adapt-tmb.R`; `inst/registry/families.csv` gained `disp` (family estimates a dispersion/shape parameter: gaussian, nbinom2, Gamma, beta = TRUE; binomial, poisson = FALSE). All four engines now feed the same `lmm_fit` record; the default engine is the first supported one in the order mmrm, nlme, lme4, glmmTMB (recorded and printed).

Adapter rules:
- Registry parameter count: marginal = R structure; ranef = G + dispersion(family); mixed = G + R. Engine counts agree for every probed case (binomial/poisson 1 = G only; nbinom2 and beta 2; Gamma with slope 4; Gaussian RI 2).
- lme4: convergence messages are classified by text (the list also holds `boundary (singular)` notes); optimizer code; `isSingular(tol = 1e-4)`; G assembled block-diagonally from all components (`(x || g)` gives two). Coefficient table: z for binomial/poisson, t with estimated dispersion for Gamma and Gaussian-LMM statistics without df or p-values; df method says so.
- glmmTMB: optimizer code, `pdHess`, relative boundary variances and correlation eigenvalues. **The linear predictor is X beta from `fixef()`, never `predict()`**: after a false-convergence stop `predict()` uses another parameter vector and is off (0.46 on fev_data) while `fixef()` agrees with mmrm to 4e-4. Row alignment is verified by the model-frame response against the data in the same rows.
- Non-Gaussian outputs: `fitted` = population-level mean g^-1(X beta) (random effects at zero); residuals: marginal = y - that, conditional/Pearson from the engine on the response scale; Cholesky residuals and per-subject V/R are not defined (G and Z are returned); the quantile-residual diagnostics of stage 9 cover them.

Verification (`test-fit-glmm.R`, 137 expectations; full suite 1392, 0 failures, ~21 s):
- Gaussian RI and RI_SLOPE_UN: lme4, glmmTMB and nlme agree on logLik, IC, coefficients, G and V for all subjects; V = Z G Z' + R to 1e-8; RI_SLOPE_DIAG (ML) agrees including the two-component G of lme4.
- Natural flagged fits: glmmTMB REML RI_SLOPE_DIAG on sleepstudy -> `nonconverged` (pdHess FALSE, logLik NA, IC NA, record complete); random intercept without between-subject variance -> `singular` in glmmTMB and lme4 (first natural singular example); glmmTMB marginal UN/CS/AR1/CSH on fev_data -> `nonconverged` (false convergence 8) with numbers equal to mmrm (logLik -1715.0411, same IC, V within 1e-3).
- Binary GLMM: lme4 = glmmTMB (logLik 1e-5), IC hand-checked (ML, k = 3), fitted = plogis(X beta), probit link honoured, nAGQ = 10 changes the likelihood only.
- Counts/positive/beta: parameter counts follow the dispersion rule; Gamma coefficients agree but logLik differs by > 1 between engines (not comparable; stored per engine); beta only in glmmTMB, picked as the default engine.
- Mutation checks, each verified applied before reading the result: no inverse link (5 failures), dispersion not counted (21), pdHess check removed (1), first G component only (2 errored tests).

Open points:
- Optimizer ladders and refits for flagged fits (e.g. glmmTMB false convergence with another optimizer) belong to stage 6; here one attempt is made and the flag is reported.
- glmmTMB spatial structures: no per-subject matrix (`lmmlab_not_available`, use nlme), as for mmrm.
- betabinomial still needs a trials role.

## 16. Stage 6 status (candidates, plan, fit-all, optimizer ladders) — DONE

Files: `R/ladder.R`, `R/candidates.R`; `inst/registry/ladder.csv`; `lmm_code()` and `lmm_fit()` gained `control` (not part of the spec hash; recorded in the fit and written into its code).

API: `lmm_candidates(study, ..., space, resid, ranef, include, exclude)` -> `lmm_plan(cands, engines, max_fits)` -> `lmm_fit_all(plan, study)` -> `lmm_fit_table()`, `lmm_get_fit()`; single model: `lmm_fit_ladder(spec, study, engine)`.

Rules:
- Candidates: every grid cell is built with `lmm_spec()`, so rejections carry the validator's own message (no visit factor, too few visits, ...). Default space: marginal + ranef for Gaussian, ranef only otherwise; `mixed` (ranef x resid) is opt-in. Equal-spacing structures are excluded when observed times are unequally spaced (`include =` puts them back); `exclude = c(id = "reason")` needs a reason. Cells without an implemented engine are excluded with the registry's reason. Ids `c001...` follow registry order; nothing is dropped silently.
- Plan: counts the fits before any fitting; default engine per candidate = the one `lmm_fit()` would pick, or `engines =` (requested engines that cannot fit a candidate appear as `skipped` with the reason); hard cap `max_fits` (error class `lmmlab_plan_cap`). Time is not guessed: elapsed seconds per fit are recorded in `$seconds`.
- Ladder (`ladder.csv`, probed): mmrm 1 rung (its own internal optimizer sequence); nlme default -> `opt = "optim"`; lme4 default -> bobyqa -> Nelder-Mead; glmmTMB `nlminb` -> `optim`/BFGS. It retries only while the status is `nonconverged` or `error`; `ok`, `warning` and `singular` stop it (singularity belongs to data and model). Returns the first accepted attempt, otherwise the best status, ties to the earliest; every attempt is listed. No random starts, no model simplification. If all attempts fail with agreeing finite logLik the note says the flag does not depend on the optimizer.
- Fit-all: sequential in job order, independent fits; the table has no timings, so two runs give an identical table.

Probe findings that shaped the ladder: lme `RI_SLOPE_UN + SP_EXP` on sleepstudy fails with `nlminb` (iteration limit; larger limits do not help; singular convergence) and converges with `optim` (logLik -862.0866). glmmTMB `UN`/`CS` on fev_data: BFGS removes `false convergence (8)` with the same logLik (-1715.0411 / -1776.2399). glmmTMB REML `RI_SLOPE_DIAG` on sleepstudy: BFGS returns logLik `Inf` with pdHess TRUE — rejected by the existing non-finite rule, never accepted. lme4 poisson on grouseticks: bobyqa and Nelder-Mead keep the flag with the same logLik (-989.0377). gls on a degenerate UN: `optim` fails too (the data is degenerate).

Verification (`test-fit-all.R`, 191 expectations):
- Known answers on the 16-structure fev_data grid: all `ok` at rung 1, logLik UN -1715.0411, CS -1776.2399, AR1 -1777.9646; SP_EXP equals AR1 on unit spacing; SP_SPH and SP_LIN agree with direct `nlme::gls` calls.
- Finding: SP_SPH and SP_LIN give the identical fit (logLik -1780.370, lag-1 correlation 0.23) on four unit-spaced visits: with range in (1, 2] both are the same one-step-correlation model. Stage 7 must treat equal-likelihood, equal-V candidates as equivalent, not as two independent models.
- Two runs give identical tables; reversing the data rows gives the same logLik and BIC (1e-6); wrong data is refused (`lmmlab_hash_mismatch`).
- Failures are rows: a degenerate UN is a row with status `error`, CS beside it `ok`.
- Mutation checks, each verified applied before reading the result: see the table in the Obsidian note.

Open points:
- A ladder rung can change a result only through the optimizer; a likelihood that differs between rungs by more than 1e-6 on an accepted attempt is not examined further (stage 7 compares candidates, not rungs).
- Candidate counts for large mixed grids (ranef x resid) are bounded only by `max_fits`.
- `lmm_fit_all` does not yet persist; session save/load is stage 10.

## 17. Stage 7 status (compare and select) — DONE

Files: `R/compare.R`; `inst/registry/ranef.csv` gained `nvar` (variance components of the G structure: RI 1, RI_SLOPE_DIAG 2, RI_SLOPE_UN 2).

API: `lmm_compare(set, criterion = "BIC", corridor = 2, force = NULL, pool_engines = FALSE, equiv_tol = 1e-3)` -> `lmm_select(cmp, id = NULL)`.

Rules:
- Groups (nothing is compared outside a group): family, link, estimation method, quadrature, time term, fixed formula and engine. `pool_engines = TRUE` merges Gaussian groups across engines (identical models give equal logLik and IC across mmrm, nlme, lme4 and glmmTMB, verified in stages 4-5); non-Gaussian groups always stay within one engine (variance conventions differ, e.g. Gamma).
- Ranked: status `ok` or `warning` with a finite criterion. `nonconverged`, `singular` and `error` fits stay in the table with their reason; `force =` ranks a fit that has finite criteria (an error fit with no likelihood cannot be forced).
- Equivalent candidates: same covariance-parameter count, equal likelihood, fixed effects and (Gaussian) per-subject V within `equiv_tol`: the later one gets `equivalent_to`, no rank, no weight (SP_EXP = AR1 and SP_LIN = SP_SPH on unit-spaced visits are found this way). The earliest job is kept.
- `delta` = criterion - group minimum; `weight` = exp(-delta/2) normalised (for BIC an approximate posterior probability); `in_corridor` = delta <= corridor (a convention for near-equivalence, not a test). Recommendation = lowest criterion; ties: fewer covariance parameters, then job order.
- LRT: between every nested pair (registry nesting; same design; mixed = both sides nested or equal) of ranked fits in a group; df = difference of covariance parameters; REML is valid because the mean model is identical in the group. Reference: chi-square(df), except when exactly one variance component is tested at zero (RI against a random slope): 0.5 chi-square(df-1) + 0.5 chi-square(df) (Self & Liang 1987; Stram & Lee 1994); two or more boundary variances would be marked conservative. All R-side nestings in the registry are interior (correlations in an open interval). `print` shows adjacent pairs only; the full table is `$lrt` (`adjacent` column). A negative statistic is clamped and noted ("a fit has probably not reached its optimum").
- `lmm_select()` keeps the automatic recommendation and a manual choice side by side per group, with the criterion gap and the reason when the chosen fit was not ranked.

Verification (`test-compare.R`): sleepstudy ML RI vs RI_SLOPE_UN statistic 42.139 (df 2) equals an independent lme4 computation, boundary p = 0.5 chisq(1) + 0.5 chisq(2) and smaller than the naive chisq(2); RI vs RI_SLOPE_DIAG p = 0.5 chisq(1); DIAG vs UN interior chisq(1); CS vs CSH matches direct `nlme::gls` fits; weights, deltas and corridor checked by hand for BIC, AICc and AIC; two runs identical; mutation checks (see the Obsidian note).

Open points:
- LRT for R-side candidates uses the registry's nesting only; spatial structures have none, so they are compared by criterion only.
- Boundary correction covers one tested variance component (the only case the registry can produce); a user-defined structure with more would need a chi-bar-square weights table.
- The recommendation is a screening result: stage 8 diagnostics and the user decide; `lmm_select()` records both.

## 18. Stage 8 status (LMM diagnostics: print and ggplot2 plots) — DONE; cut line of the working LMM package

Files: `R/diag-data.R` (numeric layer), `R/diagnose.R` (`lmm_diagnose()`, influence, print), `R/plot-diag.R` (plots, `theme_lmmlab()`); `R/fit.R` gained `.run_fit(spec, data, ...)` (the single fitting path, also used for refits) and `R/ladder.R` gained `.ladder_core()` (the ladder on any data frame).

API: `lmm_diagnose(fit, study, influence = "auto", max_subjects = 300)`, `lmm_vcov()`, `lmm_ranef()`, `lmm_plot(x, which)`, `lmm_plots(x)`, `plot(diagnosis, which)`, `plot(compare)`, `theme_lmmlab()`.

Numeric layer (everything in the print and the plots is a table of the diagnosis): residual table (marginal, conditional, Pearson, decorrelated; fitted marginal and conditional), observations by visit, variance components with boundary flags, model-implied against empirical covariance by visit (mean over the subjects with both visits against the mean product of marginal residuals), semivariogram of the marginal residuals (empirical against the model over the same pairs), autocorrelation of the decorrelated residuals by lag (pooled, approximate bound 1.96 / sqrt(pairs)), predicted random effects, leave-one-subject-out influence.

Influence: sorted subjects, same engine, same code; every refit goes through the optimizer ladder; a refit that is still `nonconverged` or `error` leaves its values empty and shows its status (a glmmTMB refit without subject 337 on sleepstudy lands on a boundary solution, logLik NA, correlation 0.99996, which would otherwise have been reported as a 0.53 change of the covariance). Cook's distance of the fixed effects uses the full fit's covariance matrix; `dfbetas_max` is the largest standardised coefficient change; `cov_change` is the relative change of the covariance parameters; flag = Cook's distance > 4 / n (a convention). Refits are capped by `max_subjects` (error class `lmmlab_plan_cap`; `auto` skips instead of failing).

Plots (one theme, caption with spec hash, engine and estimation; all return ggplot objects, nothing draws on build): `resid_fitted` (marginal, conditional), `qq` and `hist` (decorrelated residuals; identity line, not a fitted line, because the reference is the standard normal), `resid_visit`, `variogram`, `acf`, `blup_qq`, `blup_pairs`, `obs_pred`, `profiles` (individual profiles, observed and model means, panels by the group role), `cov_heatmap`, `cor_heatmap` (model and empirical), `cov_diff` (own diverging scale), `matrices` (R and V of one subject), `G_matrix`, `influence`; `plot(compare)` is the criteria dot plot (deltas printed, corridor shaded, recommended marked). A plot that does not apply is refused with the reason (`lmmlab_not_available`). Non-Gaussian fits are refused here; their diagnostics are stage 9.

Verification (`test-diagnose.R`, 268 expectations plus 7 snapshots):
- By hand: observations by visit equal an independent count; empirical covariance entries equal hand-computed mean products; the model semivariance of a random-intercept model equals sigma^2 at every lag; lag-1 autocorrelation equals an independent computation; a refit without subject 308 with `nlme::lme` called directly gives the same Cook's distance and dfbetas.
- Cross-engine: the vcov, BLUPs and Cook's distances of nlme, lme4 and glmmTMB agree (Cook's distance to 1e-5 relative) wherever the refits are trusted.
- Findings: sleepstudy has lag-1 autocorrelation 0.268 (bound 0.154) that the random intercept and slope do not remove; for complete balanced fev_data the unstructured model reproduces the empirical covariance to 5% (REML against the sample covariance) while compound symmetry misses it by 142%, which the covariance comparison detects.
- Snapshots (vdiffr SVG) of seven plots, stable over three runs. They depend on the installed ggplot2 and svglite; `LMMLAB_SKIP_SNAPSHOTS=1` skips them and vdiffr itself skips them without `NOT_CRAN=true`.
- Visual review: every plot was rendered and inspected; defects found and fixed: clipped subtitles (wrapped), a difference panel on a shared scale (own plot), a 2 x 2 matrix washed out by a shared scale (own plot), facets in alphabetical instead of logical order, an unfixed legend order that changed between runs (set explicitly: the snapshot test caught it).
- Mutation checks: see the Obsidian note.

Open points:
- Plots are drawn to the active device by `plot()`; export (PDF/PNG report) belongs to the interface stage.
- `cov_compare` is not available for models with continuous time only (no visit factor); the variogram covers them.
- The influence analysis refits `n_subjects` models; for studies above the cap use `influence = "no"` or raise the cap.

## 19. Stage 9 status (GLMM diagnostics: simulation-based residuals) — DONE

Files: `R/diag-glmm.R` (numeric layer); `R/diagnose.R` (`lmm_diagnose()` branches on the family, print), `R/plot-diag.R` (plot registry with a `kinds` field per plot).

API: `lmm_diagnose(fit, study, influence = "auto", max_subjects = NULL, nsim = 250, re = c("new", "fitted"))`; the diagnosis carries `kind` = `"lmm"` or `"glmm"`. Gaussian fits keep the stage 8 content. `max_subjects` defaults to 300 for Gaussian and 60 for non-Gaussian fits (their refits are slow).

Method (lme4 and glmmTMB fits): the response is simulated `nsim` times with the engine's own `simulate()`, seeded from the specification hash (RNG state restored afterwards; the tie-breaking draw uses the same seed + 1). Randomised quantile residual u = P(sim < y) + U (P(sim <= y) - P(sim < y)); `re = "new"` draws new random effects (the model as a data-generating process), `re = "fitted"` conditions on the estimated ones (lme4 only: glmmTMB's `simulate()` has no conditional simulation, `re.form = NULL` equals the default; the request is refused, not substituted). Tests: `uniformity` (KS), `outliers` (observations outside every simulated value, binomial test against 2 / (nsim + 1)), `dispersion` (sum of squared standardised deviations, observed over simulated mean, two-sided simulation p), `zeros` (count families only). Calibration of the mean: observed against simulated mean in ten equal-count bins (Wilson interval for binary, normal for others); binned residuals (binary, bins of about sqrt(n)) with 2-standard-error bounds; quartiles of the quantile residuals by predicted-mean bin.

Plots (non-Gaussian): `q_qq`, `q_hist`, `q_fitted`, `q_visit`, `calibration`, `binned`, `dispersion`, `zeros`; shared with Gaussian: `profiles`, `blup_qq`, `blup_pairs`, `G_matrix`, `influence`. A plot of the other kind is refused with the reason. Dense continuous time is summarised in ten intervals (observations table, visit plot).

Engine facts found by probing: glmmTMB `simulate()` for a binomial response returns a (successes, failures) matrix per simulation (taken as the proportion of successes; without that every simulated mean collapsed to 0.5); lme4 and glmmTMB `simulate(seed = )` leave the caller's RNG state changed (the seed is applied by `.with_seed()` around the call instead); the dispersion check with new random effects is weak for overdispersion that the uniformity test sees at once (negative binomial counts fitted as Poisson: dispersion ratio 2.4, p 0.024; uniformity p < 1e-20, zeros p 0.008) — the report states each check separately.

Verification (`test-diagnose-glmm.R`, 267 expectations plus 6 snapshots; full suite 2230 expectations, 0 failures, identical over two runs):
- By hand: quantile residuals lie between P(sim < y) and P(sim <= y); dispersion, outlier, uniformity and zero statistics recomputed from the simulation matrix; calibration bins, Wilson bounds, binned residuals and quartiles recomputed; determinism and an untouched caller RNG stream.
- Known generating processes: correct Poisson and binary models over five seeds each stay above 0.001 on every check; overdispersed counts fitted as Poisson are flagged (the negative binomial fit passes); zero-inflated counts show a zero ratio above 1.3; a quadratic effect fitted as linear shows in calibration and binned residuals.
- Cross-engine: lme4 and glmmTMB simulations agree (binary and Poisson); estimated random effects reproduce the subject means (lme4), new ones do not.
- Plots: element data checked against the numeric tables; no plot touches the image edge (pixel test); each plot rendered and inspected. Subtitle wrap width 72 and a right margin were added after a caption touched the image edge (stage 8 snapshots re-accepted for that reason).
- Mutations: 14 applied and caught.

Open points:
- `re = "fitted"` is lme4-only.
- No conditional-mean (cluster-level) calibration and no residual-by-covariate plots; both can be added on the same residual table.
- Zero-inflation and dispersion models (`ziformula`, `dispformula`) are not part of the specification yet, so their fits are not diagnosed.

## 20. Stage 10 status (console wizard, session journal, replay) — DONE

Files: `R/session.R` (session, actions, journal, replay, save/load, script, export), `R/prompt.R` (questions and the three prompt back ends), `R/wizard.R` (transition table, steps, `lmm_wizard()`).

Design: a session is an immutable S3 list (data, journal, events, state, versions). The journal holds the effective path, one entry per action; an entry is the name of an API call and its plain-data arguments. Actions in order: `data`, `roles`, `model`, `structures`, `plan`, `fit`, `compare`, `select`, `diagnose`, `plots`, `export`. `lmm_session_do()` repeated with the same arguments is a no-op (nothing is refitted); with new arguments it replaces its entry and discards the later entries and results; a missing prerequisite is refused (`lmmlab_session_order`). The wizard only asks questions and calls these actions; its transition table (`step`, `label`, `on_ok`, `on_back`, `action`) is data and a test checks that it is consistent. Each step returns `ok`, `retry` (an API error is shown and the step is asked again; at most 5 times in a row, then `lmmlab_wizard_stuck`) or navigates by `lmm_back()` / `lmm_quit()`.

Questions: one function `prompt(q)` for all of them; ids `step.question`. Back ends: `lmm_prompt_console()` (numbered choices, Enter = default, `b` back, `q` quit; `utils::menu` has no default or back, so the console is `readline` based), `lmm_prompt_script(answers)` (answers in the order asked, ids checked: `lmmlab_prompt_mismatch` / `_exhausted` / `_invalid`; accepts `lmm_back()`, `lmm_quit()`, `lmm_default()`), `lmm_prompt_preset(answers, defaults)` (by id, defaults for the rest, never navigates: reruns and CI). Failures of the prompt are never turned into a retry.

Replay and code: `lmm_session_replay()` rebuilds a session from a journal and data; `lmm_session_save()` stores journal, events, data hash and package versions (no fitted models; the data only on request); `lmm_session_load()` checks the hash (`lmmlab_hash_mismatch`), warns on a different R or package version (`lmmlab_version_drift`) and replays. `lmm_session_script()` writes the analysis as an R script over the scripting API, followed by the standalone code of the selected model as comments. `export` writes `analysis.R`, `session.rds`, CSV tables and the chosen plots; a directory that is not empty needs confirmation.

Found on the way (stage 8 gap, fixed): a model whose only time role is the visit factor had no numeric time in the fit frame, so the variogram failed. The frame's `time` is now the visit index in that case; the diagnosis uses visit-index lags. Test added to `test-diagnose.R`.

Verification (`test-wizard.R`, 200 expectations; full suite 2443 expectations, identical over two runs):
- Answer validation per type; each prompt back end including the console parser fed by scripted input (numbers, names, defaults, back, quit, invalid then valid, multi-select, hints).
- A full scripted wizard run on `mmrm::fev_data` with back-navigation equals the direct API pipeline (comparison tables identical); the generated `analysis.R`, evaluated in a clean environment, reproduces the comparison table and the diagnosis residuals exactly; a saved session replays to the same result; the event log holds every answer and navigation in order.
- A GLMM (binary, lme4) through the preset mode with defaults; the script reproduces comparison table and diagnosis tests; reruns give the same journal.
- Retry, stuck guard, quit, resume from a loaded session, `stop_after`, partial replay, hash mismatch, version drift, export confirmation, empty plot selection.
- Mutations: 18 applied and caught (see the vault note).

Open points:
- The wizard shows plots only on a graphics device (`show_plots`, default interactive); the export writes PNG files.
- `select` offers one group at a time (the API selects per group with one id); with several groups the other groups keep their recommendation.
- Weights and outer clusters can be assigned as roles but the specification does not use them yet (a note says so).
- No Shiny gadget (v2).

## 21. Stage 11 status (documentation and vignettes) — DONE (sources written and verified by running; nothing built)

Written: `README.md`, `NEWS.md`, the package page `?lmmlab` (map of the functions, principles, covariance structures), examples for 19 functions, four vignettes (`lmmlab`: the whole path and the wizard; `mmrm-trial`: residual structures, several engines, comparison, diagnostics; `random-slopes`: random intercepts and slopes, boundary, a count model; `spatial-structures`: unequal spacing and spatial covariance). The fit record is documented in `?lmm_fit`. DESCRIPTION: `VignetteBuilder: knitr`, Suggests brought in line with what is used (added MASS, png, vdiffr, knitr, rmarkdown; removed DHARMa, emmeans, Matrix, which no code uses). No R CMD build/check and no vignette render was run (build-on-command).

Verification without a build:
- `scripts/run-doc-code.R` evaluates the chunks and inline expressions of a document one expression at a time, printing visible values and drawing plots to a null device (what knitr would do, without rendering): README and the four vignettes run end to end in about a minute. `scripts/run-example-code.R` runs the examples of every help page including `\donttest` blocks: 19 pages, 0 failing.
- `test-docs.R` (704 expectations, no fits): every export has a help page with title and description; the main functions have examples; the documents call only existing functions and, in calls to the other functions, only existing arguments; every chunk parses; vignette front matter is complete and every `vignette("...")` reference exists; every package used in code, tests, documents and examples is declared and every declared one is used; the prose has no stage numbers, dates, plan codes or defect stories; the structure and family lists of the README equal the registry; structures named in vignettes are registered.
- Mutations: 10 applied and caught (missing function, unknown argument, date, stage word, undeclared package, wrong structure list, vignette without engine guard, wrong vignette reference, two on the code fix below).
- Every number in the vignette prose is an inline expression, evaluated by the same script.
- Full suite: 125 test files-blocks, 3156 expectations, 0 failures, identical over two runs.

Found by running the documents (all fixed, tests added):
- glmmTMB `VC` for a model with numeric time only produced `homdiag(0 +  | Seed)` (empty grouping variable) and failed to evaluate; the code now groups by the values of the time (`.lmm_visit`), same restricted likelihood as nlme (test in `test-fit.R`).
- The count example first chosen (`lme4::grouseticks`) passes every simulation check under a Poisson model, so a claim that the checks reject Poisson would have been false; the vignette uses `MASS::epil`, where the likelihood prefers the negative binomial model by about 80 AIC units while the simulation checks react only mildly (dispersion ratio 1.46, p 0.10): the text says so.
- The documented claim that `SP_SPH` and `SP_LIN` coincide holds only on equally spaced data; on unequally spaced data the comparison marks no pair as equivalent, and the text says that.
- The fit record fields were undocumented; they are now in `?lmm_fit`.

Open points:
- The dispersion check (simulation with new random effects) is a weak detector of overdispersion. A conditional Pearson dispersion ratio would be a sharper complement; not added (needs a decision).
- Plot axes in `profiles` use generic labels ("Time", "Response") rather than the names of the variables.
- Build, check and vignette rendering have not been run.

### Build and check (run on request)
`R CMD build` (installs the package, renders the four vignettes: 68 s, tarball 925 kB) and `R CMD check` with tests and plot snapshots (`NOT_CRAN=true`, 3 min): **Status: OK**, no error, warning or note. The first run had two notes, both fixed: `NEWS.md` needs a heading with the version, and `density` of `after_stat(density)` is declared with `utils::globalVariables()`. The rendered vignettes contain no error or warning output and the number of figures equals the number of plot calls in each. Build and check ran in a scratch directory; the repository holds no build artifacts.

## 22. Follow-up: conditional dispersion check and axis labels — DONE

Owner decisions: add a sharper dispersion check; name the variables on generic axis labels.

`conditional_dispersion` (fifth row of the non-Gaussian `tests`): Pearson chi-square of the engine's Pearson residuals (random effects at their predictions) over the residual degrees of freedom `n - fixed - covariance parameters`, referred to chisq(rdf) in the upper tail; count families only (Poisson, negative binomial), because only there the variance has no free scale; `NA` and a note for the others. It is one-sided and conservative: probe over 40 simulated data sets per case (40 subjects x 6 visits, random intercept) gave a ratio of 0.84 (sd 0.09) for correct Poisson and negative binomial models, so a two-sided test rejected 45% of correct models and was dropped; the upper tail rejected none at 5%; for negative binomial data fitted as Poisson the ratio was 3.6 (sd 0.53). On the real example (`MASS::epil`, Poisson) the ratio is 1.58 (p 4e-8) where the simulation check gives 1.46 (p 0.10); the negative binomial fit gives 0.77. lme4 and glmmTMB give the same ratio. The `dispersion` plot subtitle carries the conditional ratio for counts.

Axis labels: `profiles`, `resid_visit`, `q_visit` and `obs_pred` use the names of the response and time variables of the model (the visit factor when the model has one) instead of "Response", "Time", "Visit", "Fitted value".

Verification: `test-diagnose-glmm.R` 305 expectations (helper unit tests, by-hand recomputation of the Poisson statistic and the residual df, scope (binary and Gamma give `NA`), correct models over five seeds stay in the band (ratio 0.6-1.1, p > 0.05), negative binomial data as Poisson give a ratio over 2 and over 3 times the correct one, sharper than the simulation check on the same fit, engine agreement, print, plot subtitle, axis labels for Gaussian, visit-factor and non-Gaussian models); the `glmm-dispersion` snapshot was updated (subtitle) and is stable over two runs; 13 mutations applied and caught. Documents re-run (README, four vignettes, examples): no error. Build and check were not repeated.

## 23. Application (Shiny, RStudio addins)

Owner decisions: interface and explanations in English; `shiny`, `bslib` (and `rstudioapi`) as Suggests, the addin reports what is missing; data from the R session or from a file (csv, tsv, txt, rds, xpt) and a few examples; icon `design/icons/lmmlab_hex_p2.png` (copied to `inst/app/www/`), theme colours from the icon; explanations as pop-up texts at every choice plus an atlas tab with an interactive matrix. No `DT`: not installed, tables are plain HTML.

Design: the app is a thin layer over `lmm_session()`; every button calls `lmm_session_do()` with the arguments the wizard uses, omitting defaults, so the journal and the script are those of the wizard. Files: `R/app.R` (UI, server, entry points `lmm_app()`, `lmm_run()`, `lmm_addin()`, `lmm_addin_atlas()`), `R/app-help.R` (parser of the texts, notes on how to read each plot), `R/app-atlas.R` (pure functions: theta layout, matrices, plots), `inst/app/help/structures.md` (one block per structure, random-effect structure and model space), `inst/rstudio/addins.dcf`, `inst/app/www/`.

Tabs: Data, Roles, Model, Structures, Plan and fit, Compare and select, Diagnose, Atlas of structures, Script and export; a strip shows which steps are done; changing an earlier step drops what depends on it (session semantics).

Rules fixed by tests: the texts cover exactly the registry (16 residual structures, 3 random-effect structures, 3 spaces); the number of parameters in each text, evaluated for 2-8 visits, equals `lmm_cov_npar()` and `lmm_ranef_list()$npar`; the atlas uses `lmm_cov_matrix()` and reports an invalid parameter value with the registry message; the app session built through `shiny::testServer` produces the same script and the same BIC table as the same calls through the API; every diagnostic plot has a reading note.

Verification: `test-app.R` 442 expectations; 18 mutations applied and caught (two were equivalent and were removed together with the redundant code); the application was run in a browser (fev_data: data, roles, model, structures, plan, fit, compare, select, diagnose, atlas, script), no output errors, pixel check of the plot edges clean. Build and check were not run (no command).

Open: `DT` tables would add sorting; progress of a long fit is one indeterminate bar (`lmm_fit_all()` has no per-fit callback).

