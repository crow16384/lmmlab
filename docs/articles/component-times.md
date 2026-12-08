# Visit means, random slope time, and residual time

A study can record a nominal visit, a nominal week, and the actual day
of the assessment. A model can give each planned visit its own mean,
allow individuals to differ in their trend per nominal week, and let
residual correlation depend on the number of days between assessments.
This example also lets each planned visit have its own residual standard
deviation.

| Model component | Column | Interpretation |
|----|----|----|
| Fixed mean | `VISIT` | Separate expected mean for each scheduled visit |
| Subject effects | `WEEK` | Random intercept and slope per nominal week |
| Residual correlation | `ADY` | Exponential decay with the gap in actual days |
| Residual standard deviation | `VISIT` | One residual scale per scheduled visit |

## Simulate a study

\
[`set.seed`](https://rdrr.io/r/base/Random.html)`(``184``)`\
`trial`` ``<-`` `[`expand.grid`](https://rdrr.io/r/base/expand.grid.html)`(``VISIT ``=`` `[`factor`](https://rdrr.io/r/base/factor.html)`(``1``:``5``)``, ID ``=`` `[`factor`](https://rdrr.io/r/base/factor.html)`(``1``:``100``)``)`\
`visit_index`` ``<-`` `[`as.integer`](https://rdrr.io/r/base/integer.html)`(``trial``$``VISIT``)`\
`trial``$``WEEK`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0``, ``1``, ``2``, ``4``, ``8``)``[``visit_index``]`\
`trial``$``ADY`` ``<-`` ``7`` ``*`` ``trial``$``WEEK`` ``+`` `[`runif`](https://rdrr.io/r/stats/Uniform.html)`(`[`nrow`](https://rdrr.io/r/base/nrow.html)`(``trial``)``, ``-``1.6``, ``1.6``)`\
`sd_visit`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``.7``, ``1.1``, ``.9``, ``1.4``, ``1.2``)`\
`trial``$``Y`` ``<-`` `[`unlist`](https://rdrr.io/r/base/unlist.html)`(`[`lapply`](https://rdrr.io/r/base/lapply.html)`(`[`split`](https://rdrr.io/r/base/split.html)`(``trial``, ``trial``$``ID``)``, ``function``(``d``)`` ``{`\
`  ``D`` ``<-`` `[`diag`](https://rdrr.io/r/base/diag.html)`(``sd_visit``[`[`as.integer`](https://rdrr.io/r/base/integer.html)`(``d``$``VISIT``)``]``)`\
`  ``C`` ``<-`` ``.82``^`[`abs`](https://rdrr.io/r/base/MathFun.html)`(`[`outer`](https://rdrr.io/r/base/outer.html)`(``d``$``ADY``, ``d``$``ADY``, ``"-"``)``)`\
`  ``mean`` ``<-`` ``.4`` ``*`` ``d``$``WEEK`` ``+`` `[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(``1``)`` ``+`` `[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(``1``, sd ``=`` ``.2``)`` ``*`` ``d``$``WEEK`\
`  ``mean`` ``+`` `[`drop`](https://rdrr.io/r/base/drop.html)`(`[`t`](https://rdrr.io/r/base/t.html)`(`[`chol`](https://rdrr.io/r/base/chol.html)`(``D`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` ``C`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` ``D``)``)`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` `[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(`[`nrow`](https://rdrr.io/r/base/nrow.html)`(``d``)``)``)`\
`}``)``, use.names ``=`` ``FALSE``)`

## Visit means and a random slope by nominal week

Add a treatment arm and a baseline measurement, both constant within
subject. Here the mean is allowed to vary freely by visit and treatment
arm. The individual deviation from that mean has a random intercept and
a linear slope in nominal weeks.

\
`trial``$``ACTARM`` ``<-`` `[`factor`](https://rdrr.io/r/base/factor.html)`(`[`ifelse`](https://rdrr.io/r/base/ifelse.html)`(`[`as.integer`](https://rdrr.io/r/base/integer.html)`(``trial``$``ID``)`` `[`%%`](https://rdrr.io/r/base/Arithmetic.html)` ``2L``, ``"Control"``, ``"Treatment"``)``)`\
`trial``$``BASE`` ``<-`` `[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(`[`nlevels`](https://rdrr.io/r/base/nlevels.html)`(``trial``$``ID``)``)``[`[`as.integer`](https://rdrr.io/r/base/integer.html)`(``trial``$``ID``)``]`\
`trial``$``PLANNED_DAY`` ``<-`` ``7`` ``*`` ``trial``$``WEEK`\
`trial``$``Y`` ``<-`` ``trial``$``Y`` ``+`` ``.4`` ``*`` ``trial``$``BASE`` ``+`` ``.08`` ``*`` ``(``trial``$``ADY`` ``-`` ``trial``$``PLANNED_DAY``)`\
\
`study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``trial``, response ``=`` ``"Y"``, subject ``=`` ``"ID"``, time_cat ``=`` ``"VISIT"``,`\
`                   group ``=`` ``"ACTARM"``, baseline ``=`` ``"BASE"``)`\
`slope_spec`` ``<-`` `[`lmm_spec`](../reference/lmm_spec.md)`(``study``, time ``=`` ``"cat"``, fixed ``=`` ``~`` ``BASE`` ``+`` ``ACTARM`` ``*`` ``VISIT``,`\
`                       ranef ``=`` ``"RI_SLOPE_UN"``, random_time ``=`` ``"WEEK"``)`\
`slope_fit`` ``<-`` `[`lmm_fit_ladder`](../reference/lmm_fit_ladder.md)`(``slope_spec``, ``study``, ``"nlme"``)`\
[`head`](https://rdrr.io/r/utils/head.html)`(``slope_fit``$``coef``)`\
`#>              term   estimate        se  df  statistic      p.value`\
`#> 1     (Intercept)  0.1491403 0.2035401 392  0.7327319 4.641599e-01`\
`#> 2            BASE  0.4514437 0.1295092  97  3.4858052 7.385477e-04`\
`#> 3 ACTARMTreatment -0.0700231 0.2830319  97 -0.2474036 8.051188e-01`\
`#> 4          VISIT2  0.5144237 0.1994850 392  2.5787595 1.027936e-02`\
`#> 5          VISIT3  0.8324233 0.2068031 392  4.0251966 6.834401e-05`\
`#> 6          VISIT4  1.5775876 0.2337963 392  6.7477026 5.414889e-11`\
[`head`](https://rdrr.io/r/utils/head.html)`(`[`lmm_ranef`](../reference/lmm_vcov.md)`(``slope_fit``)``)`\
`#>     subject  (Intercept)         WEEK`\
`#> 1         1 -1.219017184  0.243193408`\
`#> 10       10  0.005349819 -0.007772897`\
`#> 100     100  0.061364494  0.045848597`\
`#> 11       11  0.348980755  0.126016968`\
`#> 12       12  0.365472564  0.217398237`\
`#> 13       13 -0.260522472  0.006569516`

With a correlated random intercept and slope, subject $`i`$ has a
deviation $`b_{0i} + b_{1i}\,WEEK_{ij}`$. The linearity applies to the
subject deviation. The population trajectory remains free to differ by
visit. Set week zero to a clinically meaningful origin so that
$`b_{0i}`$ has a useful interpretation. The estimated subject slopes are
conditional predictions and can be shrunk towards zero, especially for
subjects with few visits.

## Planned visits and actual timing in the fixed effects

Define the deviation as actual day minus planned day, using the same
origin and units. A negative value means an early assessment. The
example uses a planned week to derive the scheduled day. For real data,
use the day defined by the protocol and the subject’s schedule.

\
`timing`` ``<-`` `[`lmm_time_deviation`](../reference/lmm_time_deviation.md)`(``trial``, actual ``=`` ``"ADY"``, planned ``=`` ``"PLANNED_DAY"``, visit ``=`` ``"VISIT"``)`\
`timing``$``by_visit`\
`#>   visit   n n_missing n_distinct       min      max varies`\
`#> 1     1 100         0        100 -1.577362 1.500994   TRUE`\
`#> 2     2 100         0        100 -1.590388 1.521740   TRUE`\
`#> 3     3 100         0        100 -1.580545 1.589869   TRUE`\
`#> 4     4 100         0        100 -1.573846 1.561928   TRUE`\
`#> 5     5 100         0        100 -1.597141 1.546687   TRUE`\
`d`` ``<-`` ``timing``$``data`\
`# A rank check for this particular fixed-effects design, on the fitted cohort.`\
`vars`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Y"``, ``"ID"``, ``"BASE"``, ``"VISIT"``, ``"ACTARM"``, ``"TIMEDEV"``)`\
`d`` ``<-`` ``d``[`[`complete.cases`](https://rdrr.io/r/stats/complete.cases.html)`(``d``[``, ``vars``]``)``, ``]`\
`X`` ``<-`` `[`model.matrix`](https://rdrr.io/r/stats/model.matrix.html)`(``~`` ``BASE`` ``*`` ``VISIT`` ``+`` ``ACTARM`` ``*`` ``VISIT`` ``+`` ``TIMEDEV``, ``d``)`\
[`c`](https://rdrr.io/r/base/c.html)`(``rank ``=`` `[`qr`](https://rdrr.io/r/base/qr.html)`(``X``)``$``rank``, columns ``=`` `[`ncol`](https://rdrr.io/r/base/nrow.html)`(``X``)``)`\
`#>    rank columns `\
`#>      16      16`

A visit with no variation in `TIMEDEV` cannot identify its own timing
slope. A shared slope can still be estimated if other visits provide
variation and the full design has rank. If `TIMEDEV` is constant within
**every** visit, it is a linear combination of the visit indicators, so
a separate timing slope is not estimable. Within-visit variation is also
insufficient if `TIMEDEV` is collinear with other terms in the fitted
design.

\
`timing_study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``d``, response ``=`` ``"Y"``, subject ``=`` ``"ID"``, time_cat ``=`` ``"VISIT"``)`\
`timing_spec`` ``<-`` `[`lmm_spec`](../reference/lmm_spec.md)`(``timing_study``, time ``=`` ``"cat"``, ranef ``=`` ``"RI"``,`\
`                        fixed ``=`` ``~`` ``BASE`` ``*`` ``VISIT`` ``+`` ``ACTARM`` ``*`` ``VISIT`` ``+`` ``TIMEDEV``)`\
`timing_fit`` ``<-`` `[`lmm_fit_ladder`](../reference/lmm_fit_ladder.md)`(``timing_spec``, ``timing_study``, ``"nlme"``)`\
[`subset`](https://rdrr.io/r/base/subset.html)`(``timing_fit``$``coef``, ``term`` ``==`` ``"TIMEDEV"``)`\
`#>      term  estimate         se  df statistic    p.value`\
`#> 8 TIMEDEV 0.1190015 0.06090553 387  1.953869 0.05143664`

The timing coefficient is the adjusted difference in expected outcome
per day later than planned, with a common slope across visits and arms.
At `TIMEDEV = 0` the fitted mean is evaluated at the scheduled day. Add
`VISIT:TIMEDEV` for visit-specific slopes or `ACTARM:TIMEDEV` for
arm-specific slopes if the data support those interactions. Avoid
interpreting the timing coefficient causally if assessment timing
depends on patient status.

## Compare discrete and continuous residual time

`AR1` assigns the same correlation to every adjacent pair of scheduled
visits. `SP_EXP` assigns correlation $`\exp(-|t_{ij}-t_{ik}|/a)`$, where
$`a`$ is the range in the units of the time column. For example, weeks 4
to 8 and 12 to 24 are both one visit step when adjacent in the schedule.
On the day scale their planned separations are 28 and 84 days,
respectively. With actual days the separations can also vary by subject.

Keep the fixed formula, variance grouping, engine and observations
identical so that the comparison isolates the residual correlation. In
the example we restrict the cohort first, including `ADY` in the
completeness check even though the discrete candidate does not need it.

\
`required`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Y"``, ``"ID"``, ``"VISIT"``, ``"ACTARM"``, ``"BASE"``, ``"ADY"``)`\
`common`` ``<-`` ``trial``[`[`complete.cases`](https://rdrr.io/r/stats/complete.cases.html)`(``trial``[``, ``required``]``)``, ``]`\
`common_study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``common``, response ``=`` ``"Y"``, subject ``=`` ``"ID"``, time_cat ``=`` ``"VISIT"``)`\
`candidates`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(`\
`  ``common_study``, space ``=`` ``"marginal"``, time ``=`` ``"cat"``,`\
`  fixed ``=`` ``~`` ``BASE`` ``*`` ``VISIT`` ``+`` ``ACTARM`` ``*`` ``VISIT``,`\
`  resid ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"AR1"``, ``"SP_EXP"``)``, variance_by ``=`` ``"VISIT"``,`\
`  correlation_time ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``SP_EXP ``=`` ``"ADY"``)`\
`)`\
`fits`` ``<-`` `[`lmm_fit_all`](../reference/lmm_fit_all.md)`(`[`lmm_plan`](../reference/lmm_plan.md)`(``candidates``, engines ``=`` ``"nlme"``)``, ``common_study``)`\
`rows`` ``<-`` `[`lapply`](https://rdrr.io/r/base/lapply.html)`(``fits``$``fits``, ``function``(``f``)`` `[`sort`](https://rdrr.io/r/base/sort.html)`(``f``$``frame``$``.row``)``)`\
[`stopifnot`](https://rdrr.io/r/base/stopifnot.html)`(`[`length`](https://rdrr.io/r/base/length.html)`(``rows``)`` ``==`` ``2L``, `[`length`](https://rdrr.io/r/base/length.html)`(``rows``[[``1L``]``]``)`` ``==`` `[`nrow`](https://rdrr.io/r/base/nrow.html)`(``common``)``,`\
`          `[`identical`](https://rdrr.io/r/base/identical.html)`(``rows``[[``1L``]``]``, ``rows``[[``2L``]``]``)``)`\
`comparison`` ``<-`` `[`lmm_compare`](../reference/lmm_compare.md)`(``fits``)`\
`comparison``$``table``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"group"``, ``"structure"``, ``"status"``, ``"logLik"``, ``"AIC"``, ``"BIC"``)``]`\
`#>   group structure status    logLik      AIC      BIC`\
`#> 1    g1       AR1     ok -855.3858 1722.772 1747.876`\
`#> 2    g1    SP_EXP     ok -864.3783 1740.757 1765.861`

The named map applies `ADY` to `SP_EXP` only. If the study also has a
continuous time role and a discrete structure is excluded by the spacing
check, `include = "AR1"` explicitly requests the model on the visit
index. Compare the information criteria within one comparison group. The
two correlation models generally are not nested on irregular schedules,
so a likelihood ratio test is not appropriate. On a regular grid,
exponential correlation can reproduce an AR(1) with positive
correlation. This comparison is between two marginal models. The
simulated data also contain random subject effects, so the information
criteria rank the two approximations to the marginal covariance. They do
not identify the residual correlation used to generate the data after
conditioning on those effects.

In `nlme`, the exponential model is the continuous-time AR(1) form with
$`\rho = \exp(-1/a)`$, where $`\rho`$ is the correlation at a one-unit
gap. The following example recovers it from the fitted spatial range. It
also shows how the same covariance model can be written using `corCAR1`.

\
`continuous`` ``<-`` ``fits``$``fits``[[`[`which`](https://rdrr.io/r/base/which.html)`(`[`lmm_fit_table`](../reference/lmm_fit_table.md)`(``fits``)``$``resid`` ``==`` ``"SP_EXP"``)``]``]`\
`range`` ``<-`` `[`as.numeric`](https://rdrr.io/r/base/numeric.html)`(`[`coef`](https://rdrr.io/r/stats/coef.html)`(``continuous``$``native``$``modelStruct``$``corStruct``,`\
`                         unconstrained ``=`` ``FALSE``)``)``[``1``]`\
`rho_day`` ``<-`` `[`exp`](https://rdrr.io/r/base/Log.html)`(``-``1`` ``/`` ``range``)`\
`# Start the continuous AR(1) fit at the equivalent positive correlation.`\
`car1`` ``<-`` ``nlme``::`[`gls`](https://rdrr.io/pkg/nlme/man/gls.html)`(`\
`  ``Y`` ``~`` ``BASE`` ``*`` ``VISIT`` ``+`` ``ACTARM`` ``*`` ``VISIT``, data ``=`` ``common``,`\
`  correlation ``=`` ``nlme``::`[`corCAR1`](https://rdrr.io/pkg/nlme/man/corCAR1.html)`(``value ``=`` ``rho_day``, form ``=`` ``~`` ``ADY`` ``|`` ``ID``)``,`\
`  weights ``=`` ``nlme``::`[`varIdent`](https://rdrr.io/pkg/nlme/man/varIdent.html)`(``form ``=`` ``~`` ``1`` ``|`` ``VISIT``)``, method ``=`` ``"REML"`\
`)`\
[`c`](https://rdrr.io/r/base/c.html)`(``rho_day ``=`` ``rho_day``, spatial_logLik ``=`` ``continuous``$``logLik``,`\
`  car1_logLik ``=`` `[`as.numeric`](https://rdrr.io/r/base/numeric.html)`(`[`logLik`](https://rdrr.io/r/stats/logLik.html)`(``car1``)``)``)`\
`#>        rho_day spatial_logLik    car1_logLik `\
`#>      0.9600612   -864.3782901   -864.3782901`

## Combine random slope time, actual residual time and visit-specific variance

\
`study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``trial``, response ``=`` ``"Y"``, subject ``=`` ``"ID"``, time_cat ``=`` ``"VISIT"``)`\
`spec`` ``<-`` `[`lmm_spec`](../reference/lmm_spec.md)`(`\
`  ``study``, time ``=`` ``"cat"``, ranef ``=`` ``"RI_SLOPE_UN"``, random_time ``=`` ``"WEEK"``,`\
`  resid ``=`` ``"SP_EXP"``, correlation_time ``=`` ``"ADY"``, variance_by ``=`` ``"VISIT"`\
`)`\
[`lmm_spec_engines`](../reference/lmm_spec_engines.md)`(``spec``, installed ``=`` ``FALSE``)`\
`#>    engine      status`\
`#> 1    mmrm unsupported`\
`#> 2    nlme      native`\
`#> 3    lme4 unsupported`\
`#> 4 glmmTMB unsupported`\
`#>                                                                                                                                                                                                        note`\
`#> 1                                 mmrm has no random-effect terms; Separate residual variance groups (variance_by) require nlme.; G+R (random effects plus residual structure) is implemented for nlme only`\
`#> 2                                                                                                                                                                                                          `\
`#> 3 lme4 has no residual (R-side) covariance structure; G-side only; Separate residual variance groups (variance_by) require nlme.; G+R (random effects plus residual structure) is implemented for nlme only`\
`#> 4             Separate residual variance groups (variance_by) require nlme.; G+R (random effects plus residual structure) is implemented for nlme only; <times> must be a glmmTMB::numFactor(<time>) column`\
`fit`` ``<-`` `[`lmm_fit`](../reference/lmm_fit.md)`(``spec``, ``study``, ``"nlme"``)`\
[`lmm_code`](../reference/lmm_code.md)`(``spec``, ``"nlme"``)`\
`#> # lmmlab spec 857cd7ca | mixed | gaussian (identity link) | engine: nlme`\
`` #> # expects a long-format data frame called `data` ``\
`#> data[["ID"]] <- factor(data[["ID"]])`\
`#> data[["VISIT"]] <- factor(data[["VISIT"]], levels = c("1", "2", "3", "4", "5"))`\
`#> data[["VISIT"]] <- factor(data[["VISIT"]])`\
`#> data <- data[order(data[["ID"]], data[["ADY"]]), , drop = FALSE]`\
`#> # df method: not controlled by lmmlab for nlme (spec df_method applies to mmrm)`\
`#> fit <- nlme::lme(`\
`#>   fixed = Y ~ VISIT,`\
`#>   data = data,`\
`#>   random = ~ WEEK | ID,`\
`#>   correlation = nlme::corExp(form = ~ ADY | ID),`\
`#>   weights = nlme::varIdent(form = ~ 1 | VISIT),`\
`#>   method = "REML",`\
`#>   na.action = stats::na.omit`\
`#> )`

For this combination, the package uses Gaussian `nlme`. The fitted model
has marginal covariance $`V_i = Z_i G Z_i^\top + R_i`$. The random slope
column in $`Z_i`$ is `WEEK`. The residual covariance
$`R_i = D_i C_i D_i`$ uses visit-specific standard deviations in $`D_i`$
and actual day distances in $`C_i`$.

\
`m`` ``<-`` `[`lmm_cov_matrices`](../reference/lmm_cov_matrices.md)`(``fit``, ``"1"``)``[[``1L``]``]`\
`m``$``Z`\
`#>      (Intercept) WEEK`\
`#> [1,]           1    0`\
`#> [2,]           1    1`\
`#> [3,]           1    2`\
`#> [4,]           1    4`\
`#> [5,]           1    8`\
[`round`](https://rdrr.io/r/base/Round.html)`(``m``$``R``, ``3``)`\
`#>       1     2     3     4     5`\
`#> 1 0.735 0.285 0.045 0.004 0.000`\
`#> 2 0.285 1.126 0.178 0.016 0.000`\
`#> 3 0.045 0.178 0.799 0.074 0.000`\
`#> 4 0.004 0.016 0.074 1.393 0.008`\
`#> 5 0.000 0.000 0.000 0.008 2.161`\
[`max`](https://rdrr.io/r/base/Extremes.html)`(`[`abs`](https://rdrr.io/r/base/MathFun.html)`(``m``$``V`` ``-`` ``(``m``$``Z`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` ``m``$``G`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` `[`t`](https://rdrr.io/r/base/t.html)`(``m``$``Z``)`` ``+`` ``m``$``R``)``)``)`\
`#> [1] 0`

## Check separation of the covariance components

\
`diagnosis`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``fit``, influence ``=`` ``"no"``)`\
`diagnosis``$``gr``$``sensitivity`\
`#>   parameters_g parameters_r rank_g rank_r joint_rank shared_directions`\
`#> 1            3            6      3      6          9                 0`\
`#>   relative_smallest_sv    status detail`\
`#> 1            0.0377807 full_rank   <NA>`\
[`head`](https://rdrr.io/r/utils/head.html)`(``diagnosis``$``gr``$``subjects``)`\
`#>   subject n_obs min_eig_r min_eig_v relative_error valid`\
`#> 1       1     5 0.6583723 0.3225929              0  TRUE`\
`#> 2      10     5 0.6555570 0.3174686              0  TRUE`\
`#> 3     100     5 0.6481030 0.2992881              0  TRUE`\
`#> 4      11     5 0.6701530 0.3027631              0  TRUE`\
`#> 5      12     5 0.6669697 0.3275715              0  TRUE`\
`#> 6      13     5 0.6080344 0.2915460              0  TRUE`

The joint rank summarizes how many independent ways the fitted
parameters change $`V_i`$ across the observed subject schedules. A rank
deficiency means some directions are indistinguishable to first order at
this fit. `shared_directions` estimates overlap between the directions
from $`G`$ and $`R`$. The relative smallest singular value can flag near
dependence. Full rank is a local check and does not establish that each
parameter is precisely estimated. A positive definite $`V_i`$ alone is
insufficient to separate $`G`$ from $`R`$.

In the app, open **Time and variance by model component** in the
Structures tab. In the console wizard, use
`lmm_wizard(advanced_times = TRUE)` to show these questions. The
candidate list identifies eligible engines and explains why incompatible
structures were excluded.
