# A clinical-trial analysis with a residual covariance structure

A mixed model for repeated measures (MMRM) describes the outcome at
scheduled visits with a categorical visit effect and models the
correlation between the visits of one subject directly, with a
covariance matrix for the residuals (the R side). No random effects are
needed. This vignette selects that matrix for a trial data set, compares
the engines that can fit it, and checks the choice.

## The data and the roles

[`mmrm::fev_data`](https://openpharma.github.io/mmrm/latest-tag/reference/fev_data.html)
has 200 subjects, four visits, a treatment arm, the baseline value and
the response `FEV1`, with a third of the visits missing.

\
`study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(`[`lmm_propose_roles`](../reference/lmm_propose_roles.md)`(`[`lmm_data`](../reference/lmm_data.md)`(``mmrm``::`[`fev_data`](https://openpharma.github.io/mmrm/latest-tag/reference/fev_data.html)`, name ``=`` ``"fev_data"``)``)``, response ``=`` ``"FEV1"``)`\
`study``$``profile``$``n_subjects`\
`#> [1] 200`\
`study``$``profile``$``subject_classes`\
`#>         complete monotone_dropout       late_entry     intermittent `\
`#>               39               40               53               65 `\
`#>  no_observations `\
`#>                3`

Subjects with missing visits stay in the analysis: the likelihood uses
every observed response, which is valid when the missingness depends
only on what was observed (missing at random). Subjects without any
response drop out. The issue list says what the data look like in this
respect (`lmm_issues(study)`).

## From individual deviations to a covariance matrix

Imagine five subjects whose deviations from their respective fitted
visit means are $`(-2,-1,0,1,2)`$ at Week 12 and
$`(-1.8,-0.9,0,0.9,1.8)`$ at Week 24. Squaring and averaging the
centered deviations (using the sample divisor $`n-1`$) gives variances
2.5 and 2.025. Multiplying the paired deviations instead gives
covariance 2.25. Both quantities are in squared outcome units; the
standard deviations are on the original scale. Here the correlation is
exactly one, because the second column is a rescaled copy of the first.
This illustrates covariance, but the resulting matrix is singular and is
not a usable nondegenerate Gaussian likelihood covariance.

In a trial, pair the deviations **within subject**, and remove the
fitted mean for each observation, including treatment, visit and
applicable covariates. Correlating raw outcomes pooled across arms can
pick up mean differences that are not within-arm residual association. A
positive covariance means paired deviations tend to have the same sign;
a negative covariance means they tend to have opposite signs. Zero
covariance does not in general imply independence.

Write the covariance as $`V=DCD`$, with $`D`$ the diagonal matrix of
visit SDs and $`C`$ the correlation matrix. Thus $`V_{jj}=s_j^2`$ and
$`V_{jk}=s_js_k C_{jk}`$. Comparing off-diagonal covariances without the
SDs can give the wrong impression about which visits are most tightly
associated.

### What different structures tie together

Let $`m`$ be the number of visits, $`j,k`$ their scheduled indices and
$`h=|j-k|`$. Counts below are covariance parameters only, for one common
covariance matrix.

| Structure | Visit SDs | Off-diagonal correlation |   Parameters |
|-----------|-----------|--------------------------|-------------:|
| UN        | Separate  | Free for each pair       | $`m(m+1)/2`$ |
| TOEP      | Common    | Free by lag, $`\rho_h`$  |        $`m`$ |
| TOEPH     | Separate  | Free by lag, $`\rho_h`$  |     $`2m-1`$ |
| CS        | Common    | One common $`\rho`$      |        $`2`$ |
| CSH       | Separate  | One common $`\rho`$      |      $`m+1`$ |
| AR1       | Common    | $`\rho^h`$               |        $`2`$ |

In TOEPH, two lag-one correlations can both be 0.5 but their covariances
can be 3 and 6 if the three SDs are 2, 3 and 4. It is the
**correlation** matrix that is Toeplitz, not necessarily the covariance
matrix. Unlike AR1, Toeplitz need not decay monotonically. Even UN does
not permit arbitrary combinations of pairwise correlations: they must
yield a positive-definite matrix together. At four visits CSH has five
covariance parameters, TOEPH seven, and UN ten.

TOEP and TOEPH treat Weeks 12–24 and 24–48 as the same lag despite the
unequal elapsed times. A missing Week 24 does not turn Weeks 12–48 into
lag one: the observed covariance is the submatrix selected from the
scheduled grid. For a distance-based alternative see
[`vignette("spatial-structures")`](../articles/spatial-structures.md).

With many visits, UN pays for flexibility with more parameters and
depends on enough subjects having each visit pair. A large overall
sample does not rescue a scarcely observed pair. Review pair support,
convergence and near-singularity, as well as the treatment contrast and
its SE under plausible alternatives. Compare likelihood criteria on the
same analysis rows and mean model; REML comparisons with different fixed
effects are not appropriate. For confirmatory analyses, prespecify the
primary structure and the fallback sequence rather than selecting by the
most favorable treatment result.

## Which structures can be fitted, and by which engine

The registry knows each covariance structure by its mathematical
definition, not by an engine’s name for it, and knows which engines can
fit it and how. [`lmm_cov_list()`](../reference/lmm_cov_list.md) lists
the structures:

\
[`head`](https://rdrr.io/r/utils/head.html)`(`[`lmm_cov_list`](../reference/lmm_cov_list.md)`(``)``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"id"``, ``"name"``, ``"npar_p4"``)``]``, ``8``)`\
`#>         id                                                name npar_p4`\
`#> 1       VC   Variance components (independent, equal variance)       1`\
`#> 2 DIAG_HET                   Diagonal, heterogeneous variances       4`\
`#> 3       CS                                   Compound symmetry       2`\
`#> 4      CSH          Compound symmetry, heterogeneous variances       5`\
`#> 5      AR1                          First-order autoregressive       2`\
`#> 6     ARH1 First-order autoregressive, heterogeneous variances       5`\
`#> 7     TOEP                                            Toeplitz       4`\
`#> 8    TOEPH                   Toeplitz, heterogeneous variances       7`

`npar_p4` is the number of parameters of the structure at four visits. A
candidate grid for a marginal model crosses the specification with the
structures. Structures that the data cannot support (too few visits,
unequal spacing for a structure that assumes equal spacing) or that no
implemented engine can fit are excluded, with the reason in the table.
Here all of them are kept:

\
`cands`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``study``, space ``=`` ``"marginal"``)`\
[`table`](https://rdrr.io/r/base/table.html)`(``cands``$``table``$``status``)`\
`#> `\
`#> kept `\
`#>   16`

[`lmm_spec_engines()`](../reference/lmm_spec_engines.md) shows how an
engine handles a structure: `native` means the engine fits it directly,
`emulated` that lmmlab reproduces it with the engine’s own tools (for
`nlme`, through `gls` correlation and variance functions), `unsupported`
that the engine cannot fit it at all.

\
[`lmm_spec_engines`](../reference/lmm_spec_engines.md)`(`[`lmm_spec`](../reference/lmm_spec.md)`(``study``, resid ``=`` ``"CSH"``)``)`\
`#>    engine      status`\
`#> 1    mmrm      native`\
`#> 2    nlme    emulated`\
`#> 3    lme4 unsupported`\
`#> 4 glmmTMB      native`\
`#>                                                              note  version`\
`#> 1                                                                   0.3.19`\
`#> 2                                                                  3.1.173`\
`#> 3 lme4 has no residual (R-side) covariance structure; G-side only    2.1.0`\
`` #> 4                                   glmmTMB `cs` is heterogeneous 1.1.15.2 ``

The code for a candidate can be written for any engine that supports it,
so you can see what is fitted:

\
`spec_ar1`` ``<-`` `[`lmm_spec`](../reference/lmm_spec.md)`(``study``, resid ``=`` ``"AR1"``)`\
[`lmm_code`](../reference/lmm_code.md)`(``spec_ar1``, ``"nlme"``)`\
`#> # lmmlab spec 22f0e655 | marginal | gaussian (identity link) | engine: nlme`\
`` #> # expects a long-format data frame called `data` ``\
`#> data[["USUBJID"]] <- factor(data[["USUBJID"]])`\
`#> data[["AVISIT"]] <- factor(data[["AVISIT"]], levels = c("VIS1", "VIS2", "VIS3", "VIS4"))`\
`#> data$.lmm_index <- as.integer(data[["AVISIT"]])`\
`#> data <- data[order(data[["USUBJID"]], data$.lmm_index), , drop = FALSE]`\
`#> # df method: not controlled by lmmlab for nlme (spec df_method applies to mmrm)`\
`#> fit <- nlme::gls(`\
`#>   model = FEV1 ~ ARMCD * AVISIT + FEV1_BL,`\
`#>   data = data,`\
`#>   correlation = nlme::corAR1(form = ~ .lmm_index | USUBJID),`\
`#>   method = "REML",`\
`#>   na.action = stats::na.omit`\
`#> )`\
[`lmm_code`](../reference/lmm_code.md)`(``spec_ar1``, ``"glmmTMB"``)`\
`#> # lmmlab spec 22f0e655 | marginal | gaussian (identity link) | engine: glmmTMB`\
`` #> # expects a long-format data frame called `data` ``\
`#> data[["USUBJID"]] <- factor(data[["USUBJID"]])`\
`#> data[["AVISIT"]] <- factor(data[["AVISIT"]], levels = c("VIS1", "VIS2", "VIS3", "VIS4"))`\
`#> # df method: not controlled by lmmlab for glmmTMB (spec df_method applies to mmrm)`\
`#> fit <- glmmTMB::glmmTMB(`\
`#>   formula = FEV1 ~ ARMCD * AVISIT + FEV1_BL + ar1(0 + AVISIT | USUBJID),`\
`#>   data = data,`\
`#>   REML = TRUE,`\
`#>   dispformula = ~ 0`\
`#> )`

## Fitting with several engines

By default [`lmm_plan()`](../reference/lmm_plan.md) uses the first
engine that supports a candidate. Naming engines runs each candidate
with every engine that can fit it, which is a way to check the engines
against each other.

\
`plan`` ``<-`` `[`lmm_plan`](../reference/lmm_plan.md)`(``cands``, engines ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"mmrm"``, ``"nlme"``, ``"glmmTMB"``)``)`\
`plan`\
`#> <lmm_plan> 34 fits (14 skipped); up to 57 optimizer attempts in total; cap 200`\
`#>   by engine: glmmTMB = 11, mmrm = 11, nlme = 12`\
`#>   skipped j001 c001: engine mmrm cannot fit this candidate: not in mmrm::cov_types()`\
`#>   skipped j004 c002: engine mmrm cannot fit this candidate: not in mmrm::cov_types()`\
`#>   skipped j020 c007: engine nlme cannot fit this candidate: no Toeplitz corStruct class in nlme`\
`#>   skipped j023 c008: engine nlme cannot fit this candidate: no Toeplitz corStruct class in nlme`\
`#>   skipped j025 c009: engine mmrm cannot fit this candidate: not in mmrm::cov_types()`\
`#>   skipped j027 c009: engine glmmTMB cannot fit this candidate: not in glmmTMB covariance structures`\
`#>   skipped j029 c010: engine nlme cannot fit this candidate: no ante-dependence corStruct class in nlm`\
`#>   skipped j030 c010: engine glmmTMB cannot fit this candidate: not in glmmTMB covariance structures`\
`#>   skipped j032 c011: engine nlme cannot fit this candidate: no ante-dependence corStruct class in nlm`\
`#>   skipped j033 c011: engine glmmTMB cannot fit this candidate: not in glmmTMB covariance structures`\
`#>   skipped j043 c015: engine mmrm cannot fit this candidate: not in mmrm::cov_types()`\
`#>   skipped j045 c015: engine glmmTMB cannot fit this candidate: not in glmmTMB covariance structures`\
`#>   skipped j046 c016: engine mmrm cannot fit this candidate: not in mmrm::cov_types()`\
`#>   skipped j048 c016: engine glmmTMB cannot fit this candidate: not in glmmTMB covariance structures`\
`#>   elapsed time per fit is recorded by lmm_fit_all()`

\
`set`` ``<-`` `[`lmm_fit_all`](../reference/lmm_fit_all.md)`(``plan``, ``study``)`\
`set`\
`#> <lmm_fit_set> 34 fits: ok = 34`\
`#>   job   engine   structure              status         r      logLik        BIC`\
`#>   j002  nlme     VC                     ok             1   -1786.768   3579.806`\
`#>   j003  glmmTMB  VC                     ok             1   -1786.768   3579.806`\
`#>   j005  nlme     DIAG_HET               ok             1   -1734.150   3493.377`\
`#>   j006  glmmTMB  DIAG_HET               ok             2   -1734.150   3493.377`\
`#>   j007  mmrm     CS                     ok             1   -1776.240   3565.018`\
`#>   j008  nlme     CS                     ok             1   -1776.240   3565.018`\
`#>   j009  glmmTMB  CS                     ok             2   -1776.240   3565.018`\
`#>   j010  mmrm     CSH                    ok             1   -1718.704   3468.753`\
`#>   j011  nlme     CSH                    ok             1   -1718.704   3468.753`\
`#>   j012  glmmTMB  CSH                    ok             2   -1718.704   3468.753`\
`#>   j013  mmrm     AR1                    ok             1   -1777.965   3568.467`\
`#>   j014  nlme     AR1                    ok             1   -1777.965   3568.467`\
`#>   j015  glmmTMB  AR1                    ok             2   -1777.964   3568.467`\
`#>   j016  mmrm     ARH1                   ok             1   -1722.486   3476.318`\
`#>   j017  nlme     ARH1                   ok             1   -1722.486   3476.318`\
`#>   j018  glmmTMB  ARH1                   ok             2   -1722.486   3476.318`\
`#>   j019  mmrm     TOEP                   ok             1   -1775.373   3575.822`\
`#>   j021  glmmTMB  TOEP                   ok             2   -1775.373   3575.822`\
`#>   j022  mmrm     TOEPH                  ok             1   -1718.378   3480.640`\
`#>   j024  glmmTMB  TOEPH                  ok             2   -1718.378   3480.640`\
`#>   j026  nlme     ARMA11                 ok             1   -1775.597   3570.001`\
`#>   j028  mmrm     ANTE1                  ok             1   -1768.721   3562.518`\
`#>   j031  mmrm     ANTE1H                 ok             1   -1719.546   3482.976`\
`#>   j034  mmrm     UN                     ok             1   -1715.041   3492.773`\
`#>   j035  nlme     UN                     ok             1   -1715.041   3492.773`\
`#>   j036  glmmTMB  UN                     ok             2   -1715.041   3492.773`\
`#>   j037  mmrm     SP_EXP                 ok             1   -1777.965   3568.467`\
`#>   j038  nlme     SP_EXP                 ok             1   -1777.965   3568.467`\
`#>   j039  glmmTMB  SP_EXP                 ok             1   -1777.965   3568.467`\
`#>   j040  mmrm     SP_GAU                 ok             1   -1780.266   3573.069`\
`#>   j041  nlme     SP_GAU                 ok             1   -1780.266   3573.069`\
`#>   j042  glmmTMB  SP_GAU                 ok             1   -1780.266   3573.069`\
`#>   j044  nlme     SP_SPH                 ok             1   -1780.370   3573.279`\
`#>   j047  nlme     SP_LIN                 ok             1   -1780.370   3573.279`\
`#>   information criteria are comparable only within one engine, family and estimation method`

Every fit has a status. A fit that needs a different optimizer is
retried along a fixed ladder
([`lmm_fit_ladder()`](../reference/lmm_fit_ladder.md) shows the rungs),
and every attempt is kept in the record. Fits that did not converge or
sit on a boundary are reported, not hidden.

\
[`table`](https://rdrr.io/r/base/table.html)`(`[`lmm_fit_table`](../reference/lmm_fit_table.md)`(``set``)``$``status``)`\
`#> `\
`#> ok `\
`#> 34`

## Comparing

Information criteria are only comparable between models with the same
data, family, estimation method, mean model and engine, so
[`lmm_compare()`](../reference/lmm_compare.md) forms groups by these and
ranks within a group. The criterion defaults to BIC; `AICc` and `AIC`
are available. Under REML, lmmlab penalizes covariance parameters only
and uses residual degrees of freedom as `n`, so the printed criteria
differ from [`stats::AIC()`](https://rdrr.io/r/stats/AIC.html) of the
raw engine object — the convention is documented in the Information
criteria section of [`?lmmlab`](../reference/lmmlab-package.md).

\
`cmp`` ``<-`` `[`lmm_compare`](../reference/lmm_compare.md)`(``set``, criterion ``=`` ``"BIC"``, corridor ``=`` ``2``)`\
`cmp``$``groups`\
`#>   group   family     link estimation nagq  engine`\
`#> 1    g1 gaussian identity       REML    1    nlme`\
`#> 2    g2 gaussian identity       REML    1 glmmTMB`\
`#> 3    g3 gaussian identity       REML    1    mmrm`\
`#>                        mean_model nobs compressed_visit_grid n_fits n_ranked`\
`#> 1 FEV1 ~ ARMCD * AVISIT + FEV1_BL  537                 FALSE     12       10`\
`#> 2 FEV1 ~ ARMCD * AVISIT + FEV1_BL  537                 FALSE     11       11`\
`#> 3 FEV1 ~ ARMCD * AVISIT + FEV1_BL  537                 FALSE     11       11`\
`#>   best`\
`#> 1 j011`\
`#> 2 j012`\
`#> 3 j010`\
`best`` ``<-`` ``cmp``$``table``[``cmp``$``table``$``recommended``, `[`c`](https://rdrr.io/r/base/c.html)`(``"group"``, ``"job"``, ``"structure"``, ``"engine"``, ``"BIC"``)``]`\
`best`\
`#>    group  job structure  engine      BIC`\
`#> 8     g3 j010       CSH    mmrm 3468.753`\
`#> 9     g1 j011       CSH    nlme 3468.753`\
`#> 10    g2 j012       CSH glmmTMB 3468.753`

Within a group the table has the number of covariance parameters, the
criterion, its difference from the best model, the Akaike weight and
whether the model lies in the corridor (a difference below `corridor`).
Likelihood ratio tests are given for nested pairs only, and a variance
component on the boundary gets the mixture reference distribution, so
the p-value is not the naive one.

\
`t`` ``<-`` ``cmp``$``table``[``cmp``$``table``$``group`` ``==`` ``cmp``$``groups``$``group``[``1L``]``, `[`c`](https://rdrr.io/r/base/c.html)`(``"job"``, ``"structure"``, ``"npar_cov"``, ``"BIC"``, ``"delta"``, ``"weight"``, ``"in_corridor"``)``]`\
`t``[`[`order`](https://rdrr.io/r/base/order.html)`(``t``$``delta``)``, ``]`\
`#>     job structure npar_cov      BIC      delta       weight in_corridor`\
`#> 9  j011       CSH        5 3468.753   0.000000 9.777310e-01        TRUE`\
`#> 15 j017      ARH1        5 3476.318   7.565007 2.225866e-02       FALSE`\
`#> 25 j035        UN       10 3492.773  24.019672 5.948588e-06       FALSE`\
`#> 3  j005  DIAG_HET        4 3493.377  24.623824 4.397684e-06       FALSE`\
`#> 6  j008        CS        2 3565.018  96.264685 1.220699e-21       FALSE`\
`#> 12 j014       AR1        2 3568.467  99.713834 2.175882e-22       FALSE`\
`#> 21 j026    ARMA11        3 3570.001 101.247218 1.010800e-22       FALSE`\
`#> 31 j041    SP_GAU        2 3573.069 104.315904 2.179257e-23       FALSE`\
`#> 33 j044    SP_SPH        2 3573.279 104.525532 1.962404e-23       FALSE`\
`#> 1  j002        VC        1 3579.806 111.052403 7.507520e-25       FALSE`\
`#> 28 j038    SP_EXP        2 3568.467         NA           NA          NA`\
`#> 34 j047    SP_LIN        2 3573.279         NA           NA          NA`

The three engines above give the same restricted likelihood for the same
model (to optimizer precision), and with it the same information
criteria. For Gaussian models `pool_engines = TRUE` therefore puts them
in one group, so that the best structure is chosen over all engines at
once. It applies to Gaussian models only; for other families the engines
do not count the same quantities and their criteria are not compared.

\
`cmp_pool`` ``<-`` `[`lmm_compare`](../reference/lmm_compare.md)`(``set``, pool_engines ``=`` ``TRUE``)`\
`cmp_pool``$``table``[``cmp_pool``$``table``$``recommended``, `[`c`](https://rdrr.io/r/base/c.html)`(``"job"``, ``"structure"``, ``"engine"``, ``"BIC"``)``]`\
`#>    job structure engine      BIC`\
`#> 8 j010       CSH   mmrm 3468.753`

Two structures can be the same model: on four equally spaced visits,
`AR1` and the exponential spatial structure coincide, and so do the
linear and the spherical spatial structures. Such candidates are marked
in the column `equivalent_to` and do not compete.

\
`cmp``$``table``[``!`[`is.na`](https://rdrr.io/r/base/NA.html)`(``cmp``$``table``$``equivalent_to``)``, `[`c`](https://rdrr.io/r/base/c.html)`(``"job"``, ``"structure"``, ``"engine"``, ``"equivalent_to"``)``]`\
`#>     job structure engine equivalent_to`\
`#> 28 j038    SP_EXP   nlme          j014`\
`#> 34 j047    SP_LIN   nlme          j044`

## Choosing

The recommendation is the best model by the criterion, with ties broken
by the number of covariance parameters and then by the order of the
registry. Your own choice is made by job id; the selection shows both.

\
`sel`` ``<-`` `[`lmm_select`](../reference/lmm_select.md)`(``cmp``)`\
`sel``$``selection`\
`#>   group recommended chosen manual criterion    value delta_to_best`\
`#> 1    g1        j011   j011  FALSE       BIC 3468.753             0`\
`#> 2    g2        j012   j012  FALSE       BIC 3468.753             0`\
`#> 3    g3        j010   j010  FALSE       BIC 3468.753             0`\
`#>                       note`\
`#> 1 automatic recommendation`\
`#> 2 automatic recommendation`\
`#> 3 automatic recommendation`\
`own`` ``<-`` `[`lmm_select`](../reference/lmm_select.md)`(``cmp``, id ``=`` ``cmp``$``table``$``job``[``cmp``$``table``$``structure`` ``==`` ``"UN"``]``[``1L``]``)`\
`own``$``selection``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"recommended"``, ``"chosen"``, ``"manual"``, ``"delta_to_best"``, ``"note"``)``]`\
`#>   recommended chosen manual delta_to_best                     note`\
`#> 1        j011   j011  FALSE       0.00000 automatic recommendation`\
`#> 2        j012   j012  FALSE       0.00000 automatic recommendation`\
`#> 3        j010   j034   TRUE      24.01967            manual choice`

## Checking the choice

A covariance model should reproduce the covariance that the data show.
[`lmm_diagnose()`](../reference/lmm_diagnose.md) compares the
model-implied covariance of the visits with the empirical covariance of
the marginal residuals.

The comparison made one group per engine. The chosen model is the same
in each; the diagnostics below use the group of `mmrm`.

\
`fit`` ``<-`` ``sel``$``fit``[[`[`match`](https://rdrr.io/r/base/match.html)`(``"mmrm"``, ``cmp``$``groups``$``engine``)``]``]`\
`dg`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``fit``, ``study``)`\
`dg`\
`#> <lmm_diagnosis> mmrm | spec 7e260a6f | status ok`\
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
`#>   197 refits; Cook's distance of the fixed effects: median 0.0037, max 0.0264 (flag > 4/n = 0.0203)`\
`#>   flagged: PT92, PT192`

The influence analysis refits the model without each subject in turn,
with the optimizer ladder; a refit that does not converge leaves its
values empty and shows its status. Cook’s distance of the fixed effects
above `4 / n_subjects` is flagged. That threshold is a convention, not a
test.

\
[`head`](https://rdrr.io/r/utils/head.html)`(``dg``$``influence``[`[`order`](https://rdrr.io/r/base/order.html)`(``-``dg``$``influence``$``cook_beta``)``, ``]``, ``5``)`\
`#>     subject  cook_beta dfbetas_max cov_change status  flag`\
`#> 190    PT92 0.02639722   0.3252379 0.01136595     ok  TRUE`\
`#> 103   PT192 0.02184300   0.2995216 0.06202979     ok  TRUE`\
`#> 116    PT24 0.01958433   0.2412620 0.01631471     ok FALSE`\
`#> 186    PT89 0.01943773   0.2585488 0.01431623     ok FALSE`\
`#> 41    PT135 0.01715866   0.3154996 0.04535628     ok FALSE`

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"cov_heatmap"``)`

![](mmrm-trial_files/figure-html/cov-plots-1.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"cov_diff"``)`

![](mmrm-trial_files/figure-html/cov-plots-2.png)

The difference plot has its own scale (empirical minus model), so a good
fit looks flat. A worse choice shows up directly: compare the structure
with the largest BIC.

\
`worst`` ``<-`` `[`lmm_get_fit`](../reference/lmm_fit_table.md)`(``set``, ``cmp``$``table``$``job``[`[`which.max`](https://rdrr.io/r/base/which.min.html)`(``cmp``$``table``$``BIC``)``]``)`\
`dg_worst`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``worst``, ``study``, influence ``=`` ``"no"``)`\
[`c`](https://rdrr.io/r/base/c.html)`(``chosen ``=`` ``dg``$``cov_compare``$``rel_diff``, worst ``=`` ``dg_worst``$``cov_compare``$``rel_diff``)`\
`#>     chosen      worst `\
`#> 0.06359907 1.07696387`\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg_worst``, ``"cov_diff"``)`

![](mmrm-trial_files/figure-html/worst-1.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"resid_visit"``)`

![](mmrm-trial_files/figure-html/other-plots-1.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"qq"``)`

![](mmrm-trial_files/figure-html/other-plots-2.png)

### Reading the panels together

The empirical cell is the average product of the marginal residuals
among subjects observed at both visits. The matching model cell averages
their implied covariance over those same subjects. On the diagonal the
empirical quantity is a mean squared residual, not a recentered sample
variance with an $`n-1`$ divisor. Different cells can have different
contributing subjects; the empirical heatmap is a diagnostic, not
necessarily a positive-definite covariance estimate. Dropout can change
both pair counts and the composition of the observed pairs. The heatmaps
cannot establish a missing-data assumption.

Read the signed difference first: a positive diagonal entry indicates
that the empirical squared deviations exceed the implied variance, not
that the SD differs by that amount. For example, an empirical cell of
15.1 against 8.6 differs by 6.5. Relative to a largest model cell of
101.9 that is about 6.4%, but relative to 8.6 it is about 76%. The
global normalization does not bound each cell’s relative error; cellwise
percentages themselves are unstable near zero. Investigate the actual
cell, its scale and its pair support before interpreting a localized
discrepancy as evidence against a structural assumption. For an
empirical correlation on a given pair, calculate it on that pair’s
subjects; scaling the displayed matrix by its diagonals may instead
combine moments from different subsets.

`resid_visit` divides each marginal residual by its own model SD. Check
for location shifts, unequal remaining spread and unusual tails. This is
a pointwise rescaling: even identical-looking boxplots do not validate
the between-visit correlation. `resid_fitted` complements it by
revealing curvature or a fan pattern across the range of fitted means.
Inspect patterns by treatment where pooling could hide a mean-model
problem.

`qq` uses decorrelated residuals. For an observed subject block with
$`V_i=L_i L_i^\top`$, solve $`L_i z_i=e_i`$. With known mean and
covariance, $`z_i`$ has identity covariance and, under joint Gaussian
errors, independent standard normal components. Estimated means and
covariance make that benchmark approximate. Systematic curvature or tail
departures can reflect mean, covariance or distribution
misspecification; a straight pooled Q–Q plot is not a separate test of
within-subject independence. Read it alongside the covariance panels,
not in place of them.

## Reproducing the analysis

The specification of the chosen model has a hash, and
[`lmm_code()`](../reference/lmm_code.md) gives the code that fits it
without lmmlab:

\
`fit``$``spec``$``hash`\
`#> [1] "7e260a6fe05c2ba32ffbefebd08b5d6f"`\
[`lmm_code`](../reference/lmm_code.md)`(``fit``$``spec``, ``fit``$``engine``)`\
`#> # lmmlab spec 7e260a6f | marginal | gaussian (identity link) | engine: mmrm`\
`` #> # expects a long-format data frame called `data` ``\
`#> data[["USUBJID"]] <- factor(data[["USUBJID"]])`\
`#> data[["AVISIT"]] <- factor(data[["AVISIT"]], levels = c("VIS1", "VIS2", "VIS3", "VIS4"))`\
`#> fit <- mmrm::mmrm(`\
`#>   formula = FEV1 ~ ARMCD * AVISIT + FEV1_BL + csh(AVISIT | USUBJID),`\
`#>   data = data,`\
`#>   reml = TRUE,`\
`#>   control = mmrm::mmrm_control(method = "Satterthwaite")`\
`#> )`

## A treatment contrast at a visit

Select an `mmrm` fit for the treatment comparison. The following example
estimates TRT minus PBO at the last scheduled visit with a pointwise 95%
interval. The reference grid reports the baseline value and the factor
frequencies.

\
`contrast_fit`` ``<-`` `[`lmm_fit`](../reference/lmm_fit.md)`(`[`lmm_spec`](../reference/lmm_spec.md)`(``study``, resid ``=`` ``"CS"``)``, ``study``, ``"mmrm"``)`\
`visit_result`` ``<-`` `[`lmm_visit_contrast`](../reference/lmm_visit_contrast.md)`(``contrast_fit``, ``"VIS4"``, ``"TRT"``, ``"PBO"``)`\
`visit_result``$``contrast`\
`#>   visit treatment reference estimate       se       df    lower    upper`\
`#> 1  VIS4       TRT       PBO 4.936975 1.168538 518.9253 2.641327 7.232622`\
`#>        p.value`\
`#> 1 2.823771e-05`\
`visit_result``$``df_method`\
`#> [1] "Satterthwaite"`\
`visit_result``$``reference_grid`\
`#>   ARMCD AVISIT  FEV1_BL .wgt.`\
`#> 1   PBO   VIS4 40.23596    67`\
`#> 2   TRT   VIS4 40.23596    67`
