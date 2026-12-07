# Continuous time, unequal spacing and spatial covariance

Structures such as `AR1` or `TOEP` describe the correlation between
visit 1 and visit 2, visit 2 and visit 3, and so on: they treat the
visits as steps of equal size. When the measurements are taken at
unequal intervals that is a modelling assumption, not a fact. Spatial
(continuous-time) structures make the correlation a function of the
actual distance in time: `SP_EXP` is exponential, `SP_GAU` Gaussian,
`SP_SPH` spherical and `SP_LIN` linear. They need a numeric time and are
fitted by the residual (R-side) covariance of a marginal model.

## Data with unequal spacing

[`datasets::Loblolly`](https://rdrr.io/r/datasets/Loblolly.html) has the
height of 14 loblolly pine trees at ages 3, 5, 10, 15, 20 and 25 years.

\
`trees`` ``<-`` `[`as.data.frame`](https://rdrr.io/r/base/as.data.frame.html)`(``datasets``::`[`Loblolly`](https://rdrr.io/r/datasets/Loblolly.html)`)`\
`trees``$``Seed`` ``<-`` `[`as.character`](https://rdrr.io/r/base/character.html)`(``trees``$``Seed``)`\
`study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(`[`lmm_data`](../reference/lmm_data.md)`(``trees``, name ``=`` ``"Loblolly"``)``, response ``=`` ``"height"``, subject ``=`` ``"Seed"``, time_cont ``=`` ``"age"``)`\
`study`\
`#> <lmm_study> Loblolly: 84 rows x 3 columns`\
`#> roles (user):`\
`#>   response       height`\
`#>   subject        Seed`\
`#>   time_cont      age`\
`#>   time_cat       -`\
`#>   group          -`\
`#>   baseline       -`\
`#>   covariates     -`\
`#>   cluster_outer  -`\
`#>   weights        -`\
`#>   ignore         -`\
`#> `\
`#> subjects: 14 | observed responses: 84 | obs/subject: min 6, median 6, max 6`\
`#> per level: 3=14  5=14  10=14  15=14  20=14  25=14`\
`#> subject classes: complete=14  monotone_dropout=0  late_entry=0  intermittent=0  no_observations=0`\
`#> equal spacing: FALSE`\
`#> response: positive_continuous -> gaussian / Gamma`\
`#> `\
`#> note  C006 UNEQUAL_SPACING [age]: Observation times are not equally spaced.`\
`#> note  R012 TIME_CONT_FEW_DISTINCT [age]: Continuous time has few distinct values; a visit factor (time_cat) may be more natural. (6 distinct values).`

The profile records that the times are not equally spaced
(`equal spacing: FALSE`), and the issue list carries the finding. Where
there are few distinct times lmmlab suggests a visit factor as well; the
numeric time is kept because the spatial structures need it.

## Which structures remain

This study has a numeric time and no visit factor, so the structures
that work on a visit index cannot be used. What remains is the
independent structure `VC` and the four spatial structures:

\
`cands`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``study``, space ``=`` ``"marginal"``)`\
[`table`](https://rdrr.io/r/base/table.html)`(``cands``$``table``$``status``)`\
`#> `\
`#> excluded     kept `\
`#>       11        5`\
`cands``$``table``[``cands``$``table``$``status`` ``==`` ``"kept"``, `[`c`](https://rdrr.io/r/base/c.html)`(``"resid"``, ``"engines"``)``]`\
`#>     resid           engines`\
`#> 1      VC      nlme,glmmTMB`\
`#> 13 SP_EXP mmrm,nlme,glmmTMB`\
`#> 14 SP_GAU mmrm,nlme,glmmTMB`\
`#> 15 SP_SPH              nlme`\
`#> 16 SP_LIN              nlme`\
[`head`](https://rdrr.io/r/utils/head.html)`(``cands``$``table``$``reason``[``cands``$``table``$``status`` ``==`` ``"excluded"``]``, ``2``)`\
`#> [1] "DIAG_HET works on the visit index and needs a time_cat role."`\
`#> [2] "CS works on the visit index and needs a time_cat role."`

If a visit factor is also assigned (see the last section), the
visit-index structures become available, and the ones that assume equal
spacing are excluded because these times are unequally spaced, unless
you ask for them with `include =`. The specification of this study has
the numeric time in the mean model:

\
`spec`` ``<-`` `[`lmm_spec`](../reference/lmm_spec.md)`(``study``, resid ``=`` ``"SP_EXP"``)`\
`spec``$``time``$``term`\
`#> [1] "cont"`\
`spec``$``fixed``$``formula`\
`#> [1] "height ~ age"`\
`spec``$``engines``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"engine"``, ``"status"``)``]`\
`#>    engine      status`\
`#> 1    mmrm      native`\
`#> 2    nlme      native`\
`#> 3    lme4 unsupported`\
`#> 4 glmmTMB      native`

The mean is linear in age here; a growth curve is not, so a quadratic
term is added with `fixed =`. The mean model is yours to set, and the
right side of the formula may use any variable of the data.

## Fitting the spatial structures

\
`fixed`` ``<-`` ``height`` ``~`` ``age`` ``+`` `[`I`](https://rdrr.io/r/base/AsIs.html)`(``age``^``2``)`\
`cands`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``study``, space ``=`` ``"marginal"``, fixed ``=`` ``fixed``)`\
[`table`](https://rdrr.io/r/base/table.html)`(``cands``$``table``$``status``)`\
`#> `\
`#> excluded     kept `\
`#>       11        5`\
`plan`` ``<-`` `[`lmm_plan`](../reference/lmm_plan.md)`(``cands``, engines ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"nlme"``, ``"glmmTMB"``)``)`\
`set`` ``<-`` `[`lmm_fit_all`](../reference/lmm_fit_all.md)`(``plan``, ``study``)`\
[`lmm_fit_table`](../reference/lmm_fit_table.md)`(``set``)``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"job"``, ``"engine"``, ``"resid"``, ``"status"``, ``"logLik"``, ``"BIC"``, ``"npar_cov"``)``]`\
`#>    job  engine  resid status    logLik      BIC npar_cov`\
`#> 1 j001    nlme     VC     ok -170.6052 345.6048        1`\
`#> 2 j002 glmmTMB     VC     ok -170.6052 345.6048        1`\
`#> 3 j003    nlme SP_EXP     ok -137.2868 283.3625        2`\
`#> 4 j004 glmmTMB SP_EXP     ok -137.2868 283.3625        2`\
`#> 5 j005    nlme SP_GAU     ok -153.5630 315.9149        2`\
`#> 6 j006 glmmTMB SP_GAU     ok -153.5630 315.9149        2`\
`#> 7 j007    nlme SP_SPH     ok -137.8128 284.4144        2`\
`#> 8 j009    nlme SP_LIN     ok -137.2830 283.3549        2`

`SP_EXP` is the continuous-time analogue of `AR1`. On equally spaced
times some pairs of structures are the same model (`AR1` and `SP_EXP`,
or `SP_SPH` and `SP_LIN` on four visits one unit apart); with this
spacing they are not, and [`lmm_compare()`](../reference/lmm_compare.md)
marks only the pairs that coincide on the data at hand. Not every engine
fits every structure: in the table only `nlme` fits the spherical and
the linear one.

\
`cmp`` ``<-`` `[`lmm_compare`](../reference/lmm_compare.md)`(``set``, criterion ``=`` ``"BIC"``)`\
`cmp`\
`#> <lmm_compare> criterion BIC, corridor 2; 2 group(s)`\
`#> `\
`#> [g1] gaussian, identity link, REML, engine nlme: 5 fits, 5 ranked`\
`#>   fitted observations: 84`\
`#>   *  1 j009  SP_LIN                 nlme     2    283.355      0.00   0.387 corridor`\
`#>      2 j003  SP_EXP                 nlme     2    283.363      0.01   0.385 corridor`\
`#>      3 j007  SP_SPH                 nlme     2    284.414      1.06   0.228 corridor`\
`#>      4 j005  SP_GAU                 nlme     2    315.915     32.56   0.000 `\
`#>      5 j001  VC                     nlme     1    345.605     62.25   0.000 `\
`#> `\
`#> [g2] gaussian, identity link, REML, engine glmmTMB: 3 fits, 3 ranked`\
`#>   fitted observations: 84`\
`#>   *  1 j004  SP_EXP                 glmmTMB   2    283.363      0.00   1.000 corridor`\
`#>      2 j006  SP_GAU                 glmmTMB   2    315.915     32.55   0.000 `\
`#>      3 j002  VC                     glmmTMB   1    345.605     62.24   0.000 `\
`#> `\
`#> Fits of different engines are in separate groups; pool_engines = TRUE pools Gaussian ones.`

The engines agree for the same structure. The criteria are within the
corridor for the exponential, the linear and the spherical structure, so
the data do not separate them; the recommendation is the lowest BIC, and
the others are listed as comparable. A fit that needed a second
optimizer is visible in the record, which keeps every attempt:

\
[`lmm_fit_table`](../reference/lmm_fit_table.md)`(``set``)``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"job"``, ``"engine"``, ``"resid"``, ``"rung"``, ``"n_attempts"``)``]`\
`#>    job  engine  resid rung n_attempts`\
`#> 1 j001    nlme     VC    1          1`\
`#> 2 j002 glmmTMB     VC    1          1`\
`#> 3 j003    nlme SP_EXP    1          1`\
`#> 4 j004 glmmTMB SP_EXP    1          1`\
`#> 5 j005    nlme SP_GAU    1          1`\
`#> 6 j006 glmmTMB SP_GAU    2          2`\
`#> 7 j007    nlme SP_SPH    1          1`\
`#> 8 j009    nlme SP_LIN    1          1`

## What a spatial structure implies

The variogram plot shows the semivariance of the marginal residuals
against the time lag, as the data and as the model imply it, over the
same pairs of observations. An exponential structure rises towards the
sill; a structure that is too restrictive leaves a systematic gap.

\
`sel`` ``<-`` `[`lmm_select`](../reference/lmm_select.md)`(``cmp``)`\
`fit`` ``<-`` ``sel``$``fit``[[``1L``]``]`\
`dg`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``fit``, ``study``)`\
`dg`\
`#> <lmm_diagnosis> nlme | spec ca196167 | status ok`\
`#>   84 obs, 14 subjects; gaussian family, identity link; logLik -137.2830 (REML); 2 covariance parameters`\
`#> `\
`#> Convergence`\
`#>   no warnings; optimizer reports convergence`\
`#> `\
`#> Variance components`\
`#>   sd(residual)                                       1.8289 `\
`#> `\
`#> Observations by visit / time point`\
`#>    3           14 obs    14 subjects (100%)`\
`#>    5           14 obs    14 subjects (100%)`\
`#>   10           14 obs    14 subjects (100%)`\
`#>   15           14 obs    14 subjects (100%)`\
`#>   20           14 obs    14 subjects (100%)`\
`#>   25           14 obs    14 subjects (100%)`\
`#>   rows in the data 84, used 84, dropped 0 (missing values in the model variables)`\
`#> `\
`#> Model against empirical covariance`\
`#>   not available (continuous time without visit factor, or no per-subject matrix); see the variogram`\
`#> `\
`#> Autocorrelation of decorrelated residuals: lag 1 = -0.080 (bound +/- 0.234); largest |acf| over lags = 0.259`\
`#> Decorrelated residuals: mean -0.077, variance 0.970 (1 for a well-fitting covariance model)`\
`#> `\
`#> Influence of subjects (leave one subject out)`\
`#>   14 refits; Cook's distance of the fixed effects: median 0.0383, max 0.1923 (flag > 4/n = 0.2857)`\
`#>   no subject flagged`\
`#>   1 refit(s) did not converge even after the optimizer ladder: values left empty (303)`\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"variogram"``)`

![](spatial-structures_files/figure-html/diagnose-1.png)

The empirical covariance by visit is not available here (the model has
no visit factor); the variogram and the autocorrelation of the
decorrelated residuals take its place.

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"acf"``)`

![](spatial-structures_files/figure-html/acf-1.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"resid_fitted"``)`

![](spatial-structures_files/figure-html/acf-2.png)

### Translate a distance assumption into observable predictions

For a stationary exponential correlation $`\exp(-d/\phi)`$, $`d`$ is
elapsed time and $`\phi>0`$ is a range scale in the same units. With 12-
and 24-week adjacent gaps, the second correlation is the square of the
first; indexed AR1 makes them equal. On a regular grid with step
$`\Delta`$, the positive indexed AR1 parameter
$`\rho=\exp(-\Delta/\phi)`$ produces the same correlations as
exponential decay. This equivalence does not extend to negative AR1
correlations or irregular elapsed times. Changing from weeks to days
changes the numerical range, not the correlation, if the range is
rescaled too.

The semivariance of the difference between two mean-zero residuals is
$`(V_{jj}+V_{kk}-2V_{jk})/2`$. For constant variance $`\sigma^2`$ it
reduces to $`\sigma^2(1-\rho(d))`$. Thus an apparent trend in the
empirical variogram can come from changing variance as well as changing
correlation. Check how many pairs inform each lag and remember that
pairs sharing a subject are not independent. Treat a sustained gap as a
prompt to inspect timing, mean and scale, rather than fitting to one
isolated point at a poorly supported lag.

## Keeping a visit-index structure on purpose

A structure that assumes equal spacing is not wrong to try; it is wrong
to try without knowing. The data here have steps of 2 and 5 years, and a
visit index treats all steps alike. Assigning the age to both the visit
factor and the numeric time makes both forms available: `AR1` uses the
index, `SP_EXP` the real time. By default `AR1` is excluded because of
the spacing, and `include =` takes the decision out of the default.

\
`st_visit`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(`[`lmm_data`](../reference/lmm_data.md)`(``trees``, name ``=`` ``"Loblolly"``)``, response ``=`` ``"height"``, subject ``=`` ``"Seed"``,`\
`                      time_cat ``=`` ``"age"``, time_cont ``=`` ``"age"``)`\
`c_all`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``st_visit``, space ``=`` ``"marginal"``, resid ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"AR1"``, ``"SP_EXP"``)``, fixed ``=`` ``fixed``)`\
`c_all``$``table``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"resid"``, ``"status"``, ``"reason"``)``]`\
`#>    resid   status`\
`#> 1    AR1 excluded`\
`#> 2 SP_EXP     kept`\
`#>                                                                                                 reason`\
`#> 1 assumes equally spaced visits but the observed times are unequally spaced (use include = to keep it)`\
`#> 2                                                                                                 <NA>`\
`c_inc`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``st_visit``, space ``=`` ``"marginal"``, resid ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"AR1"``, ``"SP_EXP"``)``, fixed ``=`` ``fixed``, include ``=`` ``"AR1"``)`\
`c_inc``$``table``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"resid"``, ``"status"``)``]`\
`#>    resid status`\
`#> 1    AR1   kept`\
`#> 2 SP_EXP   kept`

\
`set2`` ``<-`` `[`lmm_fit_all`](../reference/lmm_fit_all.md)`(`[`lmm_plan`](../reference/lmm_plan.md)`(``c_inc``, engines ``=`` ``"nlme"``)``, ``st_visit``)`\
[`lmm_compare`](../reference/lmm_compare.md)`(``set2``)`\
`#> <lmm_compare> criterion BIC, corridor 2; 1 group(s)`\
`#> `\
`#> [g1] gaussian, identity link, REML, engine nlme: 2 fits, 2 ranked`\
`#>   fitted observations: 84`\
`#>   *  1 j001  AR1                    nlme     2    274.770      0.00   0.987 corridor`\
`#>      2 j002  SP_EXP                 nlme     2    283.363      8.59   0.013`

Both structures are fitted to the same data with the same mean, so the
criteria are comparable. The visit index can fit better when the growth
between the scheduled ages is more regular in steps than in years; that
is a statement about the data, not a reason to prefer a structure whose
assumption you know to be false. The comparison is a fact to report with
the choice.
