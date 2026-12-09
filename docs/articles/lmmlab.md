# Getting started with lmmlab

lmmlab guides a longitudinal mixed-model analysis from the data to the
diagnostics and keeps every step explicit, so that the same analysis can
be repeated exactly. The path is

    data -> variable roles -> specification -> candidate models -> fits -> comparison -> selection -> diagnostics

Four engines fit the models: `mmrm`, `nlme`, `lme4` and `glmmTMB`.
lmmlab knows which covariance structures each engine can fit, writes the
engine code, and compares the fits within groups where the comparison is
valid. Nothing in the selection is random: candidates, ties and
optimizer attempts follow a fixed order, and everything that simulates
(residual checks for non-Gaussian models) takes its seed from the hash
of the specification.

This vignette goes through one complete analysis with the scripting
functions and then shows the same analysis through the console wizard.

## Data and roles

The example is a clinical trial with a binary treatment (`ARMCD`), four
scheduled visits (`AVISIT`), a baseline value and a continuous response
`FEV1` with missing visits.

\
`data`` ``<-`` ``mmrm``::`[`fev_data`](https://openpharma.github.io/mmrm/latest-tag/reference/fev_data.html)\
`study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(`[`lmm_propose_roles`](../reference/lmm_propose_roles.md)`(`[`lmm_data`](../reference/lmm_data.md)`(``data``, name ``=`` ``"fev_data"``)``)``, response ``=`` ``"FEV1"``)`\
`study`\
`#> <lmm_study> fev_data: 800 rows x 10 columns`\
`#> roles (user):`\
`#>   response       FEV1`\
`#>   subject        USUBJID`\
`#>   time_cont      VISITN`\
`#>   time_cat       AVISIT`\
`#>   group          ARMCD`\
`#>   baseline       FEV1_BL`\
`#>   covariates     -`\
`#>   cluster_outer  -`\
`#>   weights        -`\
`#>   ignore         -`\
`#> `\
`#> subjects: 200 | observed responses: 537 | obs/subject: min 0, median 3, max 4`\
`#> per level: VIS1=134  VIS2=140  VIS3=129  VIS4=134`\
`#> subject classes: complete=39  monotone_dropout=40  late_entry=53  intermittent=65  no_observations=3`\
`#> equal spacing: TRUE`\
`#> response: positive_continuous -> gaussian / Gamma`\
`#> `\
`#> WARN  C005 SINGLETON_SUBJECTS: Subjects with at most one observed response. (24 subjects).`\
`#> note  C004 MISSING_RESPONSE_VALUES [FEV1]: Response has missing values. (263 of 800, 32.9%).`\
`#> note  C007 INTERMITTENT_MISSING: Subjects with gaps between observed visits (non-monotone missingness). (65 subjects).`\
`#> note  C009 UNBALANCED: Subjects do not share the same set of observed visits.`

[`lmm_propose_roles()`](../reference/lmm_propose_roles.md) suggests
roles from column names and types;
[`lmm_roles()`](../reference/lmm_roles.md) assigns or changes them. Time
can be given as a visit factor (`time_cat`), as a numeric time
(`time_cont`) or as both. The study carries a list of data issues with a
code, a severity and a text:

\
[`lmm_issues`](../reference/lmm_issues.md)`(``study``)`\
`#> WARN  C005 SINGLETON_SUBJECTS: Subjects with at most one observed response. (24 subjects).`\
`#> note  C004 MISSING_RESPONSE_VALUES [FEV1]: Response has missing values. (263 of 800, 32.9%).`\
`#> note  C007 INTERMITTENT_MISSING: Subjects with gaps between observed visits (non-monotone missingness). (65 subjects).`\
`#> note  C009 UNBALANCED: Subjects do not share the same set of observed visits.`

An issue with severity `ERROR` blocks the specification; the others are
findings to take note of (here: subjects with a single observation,
missing responses, intermittent missingness).

## Specification

[`lmm_spec()`](../reference/lmm_spec.md) turns the roles into one model
description. Everything not given is defaulted, and the defaults are
listed.

\
`spec`` ``<-`` `[`lmm_spec`](../reference/lmm_spec.md)`(``study``)`\
`spec`\
`#> <lmm_spec> c99965fd  (study: fev_data)`\
`#>   design:     marginal`\
`#>   response:   FEV1  family: gaussian (identity link)`\
`#>   mean model: FEV1 ~ ARMCD * AVISIT + FEV1_BL  [built]`\
`#>   R (resid):  UN`\
`#>   estimation: REML   df: Satterthwaite (mmrm; other engines use their default)`\
`#>   engines:`\
`#>     mmrm     native      `\
`#>     nlme     emulated    `\
`#>     lme4     unsupported lme4 has no residual (R-side) covariance structure; G-side only`\
`#>     glmmTMB  native      `\
`#>   defaults applied: family = gaussian (response type positive_continuous); design = marginal; resid = UN; time = cat; df_method = Satterthwaite (mmrm only)`

The specification has a hash that identifies it.
[`lmm_code()`](../reference/lmm_code.md) writes the code of the model
for an engine without lmmlab, so the analysis can be reproduced without
the package:

\
[`lmm_code`](../reference/lmm_code.md)`(``spec``, ``"mmrm"``)`\
`#> # lmmlab spec c99965fd | marginal | gaussian (identity link) | engine: mmrm`\
`` #> # expects a long-format data frame called `data` ``\
`#> data[["USUBJID"]] <- factor(data[["USUBJID"]])`\
`#> data[["AVISIT"]] <- factor(data[["AVISIT"]], levels = c("VIS1", "VIS2", "VIS3", "VIS4"))`\
`#> fit <- mmrm::mmrm(`\
`#>   formula = FEV1 ~ ARMCD * AVISIT + FEV1_BL + us(AVISIT | USUBJID),`\
`#>   data = data,`\
`#>   reml = TRUE,`\
`#>   control = mmrm::mmrm_control(method = "Satterthwaite")`\
`#> )`

## Candidates, fits, comparison

A candidate is a specification with one covariance structure.
[`lmm_candidates()`](../reference/lmm_candidates.md) builds the grid
from the registry, excludes the cells that cannot be fitted and says
why, and [`lmm_plan()`](../reference/lmm_plan.md) assigns engines to
jobs.

\
`cands`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``study``, space ``=`` ``"marginal"``, resid ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"UN"``, ``"CS"``, ``"CSH"``, ``"AR1"``, ``"TOEP"``)``)`\
`cands`\
`#> <lmm_candidates> gaussian, REML: 5 kept, 0 excluded`\
`#>   c001  marginal  UN                     mmrm,nlme,glmmTMB`\
`#>   c002  marginal  CS                     mmrm,nlme,glmmTMB`\
`#>   c003  marginal  CSH                    mmrm,nlme,glmmTMB`\
`#>   c004  marginal  AR1                    mmrm,nlme,glmmTMB`\
`#>   c005  marginal  TOEP                   mmrm,glmmTMB`\
`plan`` ``<-`` `[`lmm_plan`](../reference/lmm_plan.md)`(``cands``)`\
`plan`\
`#> <lmm_plan> 5 fits (0 skipped); up to 5 optimizer attempts in total; cap 200`\
`#>   by engine: mmrm = 5`\
`#>   elapsed time per fit is recorded by lmm_fit_all()`

[`lmm_fit_all()`](../reference/lmm_fit_all.md) runs the plan. Every fit
goes through a fixed ladder of optimizer settings and the result is one
record per job, with a status that is never silently “fine”: `ok`,
`warning`, `singular`, `nonconverged` or `error`.

\
`set`` ``<-`` `[`lmm_fit_all`](../reference/lmm_fit_all.md)`(``plan``, ``study``)`\
`set`\
`#> <lmm_fit_set> 5 fits: ok = 5`\
`#>   job   engine   structure              status         r      logLik        BIC`\
`#>   j001  mmrm     UN                     ok             1   -1715.041   3492.773`\
`#>   j002  mmrm     CS                     ok             1   -1776.240   3565.018`\
`#>   j003  mmrm     CSH                    ok             1   -1718.704   3468.753`\
`#>   j004  mmrm     AR1                    ok             1   -1777.965   3568.467`\
`#>   j005  mmrm     TOEP                   ok             1   -1775.373   3575.822`\
`#>   information criteria are comparable only within one engine, family and estimation method`

[`lmm_compare()`](../reference/lmm_compare.md) ranks the fits that can
be compared (same family, link, estimation method, mean model and
engine), reports the differences in the criterion, the Akaike weights,
the likelihood ratio tests of nested structures (with the boundary
correction where a variance component sits on the boundary) and marks
structures that are the same model under another name.

\
`cmp`` ``<-`` `[`lmm_compare`](../reference/lmm_compare.md)`(``set``, criterion ``=`` ``"BIC"``)`\
`cmp`\
`#> <lmm_compare> criterion BIC, corridor 2; 1 group(s)`\
`#> `\
`#> [g1] gaussian, identity link, REML, engine mmrm: 5 fits, 5 ranked`\
`#>   fitted observations: 537`\
`#>   *  1 j003  CSH                    mmrm     5   3468.753      0.00   1.000 corridor`\
`#>      2 j001  UN                     mmrm    10   3492.773     24.02   0.000 `\
`#>      3 j002  CS                     mmrm     2   3565.018     96.26   0.000 `\
`#>      4 j004  AR1                    mmrm     2   3568.467     99.71   0.000 `\
`#>      5 j005  TOEP                   mmrm     4   3575.822    107.07   0.000 `\
`#>   LRT j002 vs j003: statistic = 115.072, df = 3, p = 8.884e-25  [chisq(3)]`\
`#>   LRT j002 vs j005: statistic = 1.734, df = 2, p = 0.4202  [chisq(2)]`\
`#>   LRT j003 vs j001: statistic = 7.326, df = 5, p = 0.1975  [chisq(5)]`\
`#>   LRT j004 vs j005: statistic = 5.183, df = 2, p = 0.07491  [chisq(2)]`\
`#>   LRT j005 vs j001: statistic = 120.664, df = 6, p = 1.182e-23  [chisq(6)]`\
`#>   (LRT between non-adjacent nested models are in $lrt)`

\
[`plot`](https://rdrr.io/r/graphics/plot.default.html)`(``cmp``)`

![](lmmlab_files/figure-html/compare-plot-1.png)

[`lmm_select()`](../reference/lmm_select.md) returns the recommendation,
or your own choice by job id. The two are shown side by side.

\
`sel`` ``<-`` `[`lmm_select`](../reference/lmm_select.md)`(``cmp``)`\
`sel`\
`#> <lmm_selection>`\
`#>   [g1] chosen j003 (automatic recommendation); recommended j003; BIC = 3468.753, delta 0.000`\
`fit`` ``<-`` ``sel``$``fit``[[``1``]``]`\
[`lmm_coef`](../reference/lmm_coef.md)`(``fit``)`\
`#>                  term   estimate         se       df  statistic      p.value`\
`#> 1         (Intercept) 25.4909033 1.53468922 272.2238 16.6098145 2.894355e-43`\
`#> 2            ARMCDTRT  4.5381489 1.09268908 141.3089  4.1531932 5.645970e-05`\
`#> 3          AVISITVIS2  4.9324621 0.88674915 216.2274  5.5624097 7.814447e-08`\
`#> 4          AVISITVIS3 10.3713117 0.84426857 202.8254 12.2843749 2.714383e-26`\
`#> 5          AVISITVIS4 15.4904606 1.31835658 203.4481 11.7498261 1.144019e-24`\
`#> 6             FEV1_BL  0.1759791 0.03277418 212.0410  5.3694453 2.067210e-07`\
`#> 7 ARMCDTRT:AVISITVIS2 -0.1346540 1.25326694 213.0500 -0.1074424 9.145391e-01`\
`#> 8 ARMCDTRT:AVISITVIS3 -0.9835479 1.22153274 208.3582 -0.8051752 4.216365e-01`\
`#> 9 ARMCDTRT:AVISITVIS4  0.5096083 1.85894676 201.8276  0.2741382 7.842588e-01`

## Decide which covariance the model represents

For a Gaussian random-effects model $`Y_i=X_i\beta+Z_i b_i+\epsilon_i`$,
with independent $`b_i`$ and $`\epsilon_i`$, the population mean is
$`X_i\beta`$ and the marginal covariance is $`V_i=Z_iGZ_i^\top+R_i`$.
The two components answer different questions: $`G`$ concerns variation
across subjects in latent coefficients; $`R_i`$ concerns variation
around an individual’s conditional trajectory. With independent
conditional errors, a random intercept still produces correlated
repeated outcomes, because it shifts all measurements of a subject
together. With a random slope, even the marginal variance can change
over time despite constant conditional error variance.

A conventional MMRM instead models the visit covariance directly,
without subject-specific Gaussian coefficients: $`V_i=R_i`$. A term such
as `us(VISIT | USUBJID)` describes that covariance, not a random
intercept. Choose between these formulations by the scientific question
and the assumptions about dependence, not by the fact that both formulas
mention subject. For a population treatment contrast at a scheduled
visit, a direct visit covariance is natural; for subject-specific rates
of change, latent intercepts and slopes provide a different
interpretation.

## Diagnostics

[`lmm_diagnose()`](../reference/lmm_diagnose.md) collects the numeric
diagnostics that the printed report and every plot are built from. For a
Gaussian model: convergence, variance components with boundary flags,
the observations by visit, the model-implied against the empirical
covariance, residual autocorrelation and the influence of each subject
(leave one subject out).

\
`dg`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``fit``, ``study``, influence ``=`` ``"no"``)`\
`dg`\
`#> <lmm_diagnosis> mmrm | spec 5e0e40d3 | status ok`\
`#>   537 obs, 197 subjects; gaussian family, identity link; logLik -1718.7040 (REML); 5 covariance parameters`\
`#> `\
`#> Convergence`\
`#>   no warnings; optimizer reports convergence`\
`#> `\
`#> Variance components`\
`#>   sd(VIS1)                                           6.4285 `\
`#>   sd(VIS2)                                           5.1234 `\
`#>   sd(VIS3)                                           4.4218 `\
`#>   sd(VIS4)                                          10.0945 `\
`#>   min eigenvalue of the visit correlation matrix     0.7396 `\
`#> `\
`#> Observations by visit / time point`\
`#>   VIS1        134 obs   134 subjects (68%)`\
`#>   VIS2        140 obs   140 subjects (71%)`\
`#>   VIS3        129 obs   129 subjects (65%)`\
`#>   VIS4        134 obs   134 subjects (68%)`\
`#>   rows in the data 800, used 537, dropped 263 (missing values in the model variables)`\
`#> `\
`#> Model against empirical covariance`\
`#>   largest difference 6.481 (6.4% of the largest model covariance)`\
`#>   subjects behind a pair of visits: 83 to 96`\
`#>   positive definiteness (smallest eigenvalue of the correlation matrix): model 0.7396, empirical 0.5314`\
`#> `\
`#> Autocorrelation of decorrelated residuals: lag 1 = 0.019 (bound +/- 0.106); largest |acf| over lags = 0.147`\
`#> Decorrelated residuals: mean -0.003, variance 0.985 (1 for a well-fitting covariance model)`\
`#> `\
`#> Influence of subjects (leave one subject out)`\
`#>   not run: not requested`

[`lmm_plots()`](../reference/lmm_plot.md) lists the plots that apply to
this diagnosis and [`lmm_plot()`](../reference/lmm_plot.md) draws one;
all plots are `ggplot2` objects.

\
[`names`](https://rdrr.io/r/base/names.html)`(`[`lmm_plots`](../reference/lmm_plot.md)`(``dg``)``)`\
`#>  [1] "resid_fitted" "qq"           "hist"         "resid_visit"  "variogram"   `\
`#>  [6] "acf"          "obs_pred"     "cov_heatmap"  "cor_heatmap"  "cov_diff"    `\
`#> [11] "matrices"     "profiles"`\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"cov_diff"``)`

![](lmmlab_files/figure-html/plots-1.png)

## The console wizard

[`lmm_wizard()`](../reference/lmm_wizard.md) asks the same questions in
the same order and calls the same functions. In an interactive session
it asks on the console:

\
`session`` ``<-`` `[`lmm_wizard`](../reference/lmm_wizard.md)`(``data``)`

Every question has an id (`roles.response`, `compare.criterion`, …) and
goes through one function, the prompt.
[`lmm_prompt_preset()`](../reference/lmm_prompt_script.md) answers by id
and takes the default of every other question, which makes a wizard run
repeatable without a console.
[`lmm_prompt_script()`](../reference/lmm_prompt_script.md) takes answers
in the order they are asked and stops if the wizard asks something else;
[`lmm_back()`](../reference/lmm_back.md),
[`lmm_quit()`](../reference/lmm_back.md) and
[`lmm_default()`](../reference/lmm_back.md) are navigation answers for
it.

\
`out`` ``<-`` `[`file.path`](https://rdrr.io/r/base/file.path.html)`(`[`tempdir`](https://rdrr.io/r/base/tempfile.html)`(``)``, ``"lmmlab-vignette"``)`\
`answers`` ``<-`` `[`lmm_prompt_preset`](../reference/lmm_prompt_script.md)`(`[`list`](https://rdrr.io/r/base/list.html)`(`\
`  roles.response ``=`` ``"FEV1"``, roles.time_kind ``=`` ``"visit"``,`\
`  structures.space ``=`` ``"marginal"``, structures.restrict ``=`` ``TRUE``, structures.resid ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"UN"``, ``"CS"``, ``"AR1"``)``,`\
`  diagnose.influence ``=`` ``"no"``, export.dir ``=`` ``out``, export.what ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"script"``, ``"session"``, ``"tables"``)``)``)`\
`session`` ``<-`` `[`lmm_wizard`](../reference/lmm_wizard.md)`(``data``, name ``=`` ``"fev_data"``, prompt ``=`` ``answers``, out ``=`` ``function``(``x``)`` `[`invisible`](https://rdrr.io/r/base/invisible.html)`(``NULL``)``)`\
[`class`](https://rdrr.io/r/base/class.html)`(``session``)`\
`#> [1] "lmm_session"`

The session holds the journal, one entry per step; an entry is the name
of a function and its arguments. Repeating a step with the same answers
changes nothing and refits nothing; changing an answer discards the
results of the later steps.

\
[`lmm_session_journal`](../reference/lmm_session.md)`(``session``)``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"n"``, ``"action"``)``]`\
`#>     n     action`\
`#> 1   1       data`\
`#> 2   2      roles`\
`#> 3   3      model`\
`#> 4   4 structures`\
`#> 5   5       plan`\
`#> 6   6        fit`\
`#> 7   7    compare`\
`#> 8   8     select`\
`#> 9   9   diagnose`\
`#> 10 10      plots`\
`#> 11 11     export`\
[`head`](https://rdrr.io/r/utils/head.html)`(`[`lmm_session_script`](../reference/lmm_session.md)`(``session``)``, ``22``)`\
`#>  [1] "# lmmlab analysis script. Data: fev_data (hash 399b62e8)."                                   `\
`#>  [2] "# Built with R 4.6.2, lmmlab 0.0.7, nlme 3.1.172, mmrm 0.3.19, lme4 2.1.0, glmmTMB 1.1.15.2."`\
`` #>  [3] "# `data` must be that data frame."                                                            ``\
`#>  [4] "library(lmmlab)"                                                                             `\
`#>  [5] ""                                                                                            `\
`#>  [6] "study <- lmm_data(data, name = \"fev_data\")"                                                `\
`#>  [7] "study <- lmm_roles("                                                                         `\
`#>  [8] "  study,"                                                                                    `\
`#>  [9] "  response = \"FEV1\","                                                                      `\
`#> [10] "  subject = \"USUBJID\","                                                                    `\
`#> [11] "  time_cat = \"AVISIT\","                                                                    `\
`#> [12] "  group = \"ARMCD\","                                                                        `\
`#> [13] "  baseline = \"FEV1_BL\""                                                                    `\
`#> [14] ")"                                                                                           `\
`#> [15] "spec <- lmm_spec(study, family = \"gaussian\")"                                              `\
`#> [16] "cands <- lmm_candidates("                                                                    `\
`#> [17] "  study,"                                                                                    `\
`#> [18] "  family = \"gaussian\","                                                                    `\
`#> [19] "  space = \"marginal\","                                                                     `\
`#> [20] "  resid = c(\"UN\", \"CS\", \"AR1\")"                                                        `\
`#> [21] ")"                                                                                           `\
`#> [22] "plan <- lmm_plan(cands, study = study)"`\
[`list.files`](https://rdrr.io/r/base/list.files.html)`(``out``, recursive ``=`` ``TRUE``)`\
`#> [1] "analysis.R"                              `\
`#> [2] "session.rds"                             `\
`#> [3] "tables/candidates.csv"                   `\
`#> [4] "tables/comparison.csv"                   `\
`#> [5] "tables/diagnosis-variance-components.csv"`\
`#> [6] "tables/fit-table.csv"                    `\
`#> [7] "tables/selection.csv"`

[`lmm_session_save()`](../reference/lmm_session.md) stores the journal,
the hash of the data and the versions of R and the engines (not the
fitted models). [`lmm_session_load()`](../reference/lmm_session.md)
checks the hash of the data you give it, warns if the versions differ
and replays the journal:

\
`file`` ``<-`` `[`file.path`](https://rdrr.io/r/base/file.path.html)`(``out``, ``"session.rds"``)`\
`again`` ``<-`` `[`lmm_session_load`](../reference/lmm_session.md)`(``file``, data ``=`` ``data``)`\
[`identical`](https://rdrr.io/r/base/identical.html)`(``again``$``state``$``cmp``$``table``, ``session``$``state``$``cmp``$``table``)`\
`#> [1] TRUE`

The file `analysis.R` written by the export is the whole analysis as
code; running it with `data` defined reproduces the comparison table.

## Where to go next

- [`vignette("mmrm-trial")`](../articles/mmrm-trial.md): a trial
  analysis with a residual (R-side) covariance structure, in depth.
- [`vignette("random-slopes")`](../articles/random-slopes.md): random
  intercepts and slopes, boundary estimates, and a count model.
- [`vignette("spatial-structures")`](../articles/spatial-structures.md):
  continuous time with unequal spacing and spatial covariance.
