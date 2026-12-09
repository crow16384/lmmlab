# Random intercepts and slopes, and a count model

When time is measured on a numeric scale, the subject-to-subject
variation is usually described with random effects (the G side): a
random intercept for the level, a random slope for the rate of change,
and their covariance. This vignette compares such structures for a
continuous response, shows what a variance estimate on the boundary
means for the comparison, and then moves to a count response where the
family itself has to be checked.

## A continuous response: reaction time

[`lme4::sleepstudy`](https://rdrr.io/pkg/lme4/man/sleepstudy.html) has
18 subjects with reaction times on ten consecutive days of sleep
deprivation.

\
`study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``lme4``::`[`sleepstudy`](https://rdrr.io/pkg/lme4/man/sleepstudy.html)`, response ``=`` ``"Reaction"``, subject ``=`` ``"Subject"``, time_cont ``=`` ``"Days"``)`\
`study`\
`#> <lmm_study> lme4::sleepstudy: 180 rows x 3 columns`\
`#> roles (user):`\
`#>   response       Reaction`\
`#>   subject        Subject`\
`#>   time_cont      Days`\
`#>   time_cat       -`\
`#>   group          -`\
`#>   baseline       -`\
`#>   covariates     -`\
`#>   cluster_outer  -`\
`#>   weights        -`\
`#>   ignore         -`\
`#> `\
`#> subjects: 18 | observed responses: 180 | obs/subject: min 10, median 10, max 10`\
`#> per level: 0=18  1=18  2=18  3=18  4=18  5=18  6=18  7=18  8=18  9=18`\
`#> subject classes: complete=18  monotone_dropout=0  late_entry=0  intermittent=0  no_observations=0`\
`#> equal spacing: TRUE`\
`#> response: positive_continuous -> gaussian / Gamma`\
`#> `\
`#> No issues found.`

Only a numeric time is assigned, so the structures that work on a visit
index are not available. The grid says which cells are excluded and why:

\
`cands`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``study``)`\
[`table`](https://rdrr.io/r/base/table.html)`(``cands``$``table``$``design``, ``cands``$``table``$``status``)`\
`#>           `\
`#>            excluded kept`\
`#>   marginal       11    5`\
`#>   ranef           0    3`\
[`head`](https://rdrr.io/r/utils/head.html)`(``cands``$``table``$``reason``[``cands``$``table``$``status`` ``==`` ``"excluded"``]``, ``3``)`\
`#> [1] "DIAG_HET works on the visit index and needs a time_cat role."`\
`#> [2] "CS works on the visit index and needs a time_cat role."      `\
`#> [3] "CSH works on the visit index and needs a time_cat role."`

The random-effect structures of the registry are

\
[`lmm_ranef_list`](../reference/lmm_ranef_list.md)`(``)``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"id"``, ``"name"``, ``"npar"``)``]`\
`#>              id                                     name npar`\
`#> 1            RI                         Random intercept    1`\
`#> 2 RI_SLOPE_DIAG Random intercept and slope, uncorrelated    2`\
`#> 3   RI_SLOPE_UN   Random intercept and slope, correlated    3`

`RI` is a random intercept, `RI_SLOPE_DIAG` adds an uncorrelated random
slope, `RI_SLOPE_UN` a slope that may correlate with the intercept.
Restricting the grid to this space and fitting with `lme4` and `nlme`:

\
`cands`` ``<-`` `[`lmm_candidates`](../reference/lmm_candidates.md)`(``study``, space ``=`` ``"ranef"``)`\
`plan`` ``<-`` `[`lmm_plan`](../reference/lmm_plan.md)`(``cands``, engines ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"lme4"``, ``"nlme"``)``)`\
`set`` ``<-`` `[`lmm_fit_all`](../reference/lmm_fit_all.md)`(``plan``, ``study``)`\
[`lmm_fit_table`](../reference/lmm_fit_table.md)`(``set``)``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"job"``, ``"engine"``, ``"ranef"``, ``"status"``, ``"logLik"``, ``"BIC"``, ``"npar_cov"``)``]`\
`#>    job engine         ranef status    logLik      BIC npar_cov`\
`#> 1 j001   lme4            RI     ok -893.2325 1796.829        2`\
`#> 2 j002   nlme            RI     ok -893.2325 1796.829        2`\
`#> 3 j003   lme4 RI_SLOPE_DIAG     ok -871.8346 1759.215        3`\
`#> 4 j004   nlme RI_SLOPE_DIAG     ok -871.8346 1759.215        3`\
`#> 5 j005   lme4   RI_SLOPE_UN     ok -871.8141 1764.355        4`\
`#> 6 j006   nlme   RI_SLOPE_UN     ok -871.8141 1764.355        4`

## Comparing, and the boundary

A variance cannot be negative, so when a null hypothesis sets a variance
component to zero, the likelihood ratio statistic does not follow the
usual chi-square distribution: it follows a mixture of chi-square
distributions. For a pair that differs by `d` parameters, of which the
variance components sit on the boundary under the null hypothesis,
lmmlab uses the equal mixture of chi-square distributions with `d - 1`
and `d` degrees of freedom (the column `reference` of `cmp$lrt` says
which was used); when the extra parameter is unrestricted, for example a
correlation, the plain chi-square.

\
`cmp`` ``<-`` `[`lmm_compare`](../reference/lmm_compare.md)`(``set``, criterion ``=`` ``"BIC"``)`\
`cmp`\
`#> <lmm_compare> criterion BIC, corridor 2; 2 group(s)`\
`#> `\
`#> [g1] gaussian, identity link, REML, engine lme4: 3 fits, 3 ranked`\
`#>   fitted observations: 180`\
`#>   *  1 j003  RI_SLOPE_DIAG          lme4     3   1759.215      0.00   0.929 corridor`\
`#>      2 j005  RI_SLOPE_UN            lme4     4   1764.355      5.14   0.071 `\
`#>      3 j001  RI                     lme4     2   1796.829     37.61   0.000 `\
`#>   LRT j001 vs j003: statistic = 42.796, df = 1, p = 3.038e-11  [0.5 chisq(0) + 0.5 chisq(1), variance component on the boundary]`\
`#>   LRT j003 vs j005: statistic = 0.041, df = 1, p = 0.8395  [chisq(1)]`\
`#>   (LRT between non-adjacent nested models are in $lrt)`\
`#> `\
`#> [g2] gaussian, identity link, REML, engine nlme: 3 fits, 3 ranked`\
`#>   fitted observations: 180`\
`#>   *  1 j004  RI_SLOPE_DIAG          nlme     3   1759.215      0.00   0.929 corridor`\
`#>      2 j006  RI_SLOPE_UN            nlme     4   1764.355      5.14   0.071 `\
`#>      3 j002  RI                     nlme     2   1796.829     37.61   0.000 `\
`#>   LRT j002 vs j004: statistic = 42.796, df = 1, p = 3.038e-11  [0.5 chisq(0) + 0.5 chisq(1), variance component on the boundary]`\
`#>   LRT j004 vs j006: statistic = 0.041, df = 1, p = 0.8395  [chisq(1)]`\
`#>   (LRT between non-adjacent nested models are in $lrt)`\
`#> `\
`#> Fits of different engines are in separate groups; pool_engines = TRUE pools Gaussian ones.`\
`cmp``$``lrt`\
`#>   group small large df   statistic      p.value`\
`#> 1    g1  j001  j003  1 42.79579181 3.038137e-11`\
`#> 2    g1  j001  j005  2 42.83681343 2.792530e-10`\
`#> 3    g1  j003  j005  1  0.04102162 8.394962e-01`\
`#> 4    g2  j002  j004  1 42.79579181 3.038137e-11`\
`#> 5    g2  j002  j006  2 42.83681343 2.792530e-10`\
`#> 6    g2  j004  j006  1  0.04102162 8.394962e-01`\
`#>                                                         reference note adjacent`\
`#> 1 0.5 chisq(0) + 0.5 chisq(1), variance component on the boundary <NA>     TRUE`\
`#> 2 0.5 chisq(1) + 0.5 chisq(2), variance component on the boundary <NA>    FALSE`\
`#> 3                                                        chisq(1) <NA>     TRUE`\
`#> 4 0.5 chisq(0) + 0.5 chisq(1), variance component on the boundary <NA>     TRUE`\
`#> 5 0.5 chisq(1) + 0.5 chisq(2), variance component on the boundary <NA>    FALSE`\
`#> 6                                                        chisq(1) <NA>     TRUE`

Information criteria for models with different random effects are
comparable only when the fixed part is the same and the estimation
method is the same; the comparison forms its groups on that basis. The
recommendation is the best BIC within the group, and `weight` is the
Akaike weight.

\
`sel`` ``<-`` `[`lmm_select`](../reference/lmm_select.md)`(``cmp``)`\
`fit`` ``<-`` ``sel``$``fit``[[``1L``]``]`\
`fit`\
`#> <lmm_fit> lme4 | spec a4765823 | status: ok`\
`#>   n = 180 obs, 18 subjects; logLik = -871.8346 (REML)`\
`#>   parameters: 2 fixed, 3 covariance | AIC 1749.669  AICc 1749.807  BIC 1759.215`\
`#>   IC rule: REML: k = covariance parameters, n = nobs - rank(X)`\
`#>   df for tests: none: lme4 reports no df or p-values for LMM`\
`fit``$``varcomp``$``G`\
`#>             (Intercept)     Days`\
`#> (Intercept)    627.5691  0.00000`\
`#> Days             0.0000 35.85838`\
`fit``$``varcomp``$``sigma`\
`#> [1] 25.56528`

## Boundary estimates and singular fits

A fit is called `singular` when the estimated covariance of the random
effects has a zero eigenvalue (lmm_diagnose reports the boundary
components next to the estimates). A singular fit is not a failure of
the optimizer, it says that the model is too rich for the data. It is
not ranked as a candidate, but `force` in
[`lmm_compare()`](../reference/lmm_compare.md) can include it by
decision. Three subjects are too few for a correlated random slope,
which shows it:

\
`small`` ``<-`` ``lme4``::`[`sleepstudy`](https://rdrr.io/pkg/lme4/man/sleepstudy.html)`[``lme4``::`[`sleepstudy`](https://rdrr.io/pkg/lme4/man/sleepstudy.html)`$``Subject`` `[`%in%`](https://rdrr.io/r/base/match.html)` `[`c`](https://rdrr.io/r/base/c.html)`(``"308"``, ``"309"``, ``"310"``)``, ``]`\
`st_small`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``small``, response ``=`` ``"Reaction"``, subject ``=`` ``"Subject"``, time_cont ``=`` ``"Days"``)`\
`f_small`` ``<-`` `[`lmm_fit`](../reference/lmm_fit.md)`(`[`lmm_spec`](../reference/lmm_spec.md)`(``st_small``, ranef ``=`` ``"RI_SLOPE_UN"``)``, ``st_small``, ``"lme4"``)`\
[`c`](https://rdrr.io/r/base/c.html)`(``status ``=`` ``f_small``$``status``)`\
`#>     status `\
`#> "singular"`\
`f_small``$``reasons`\
`#>      level`\
`#> 1 singular`\
`#> 2 singular`\
`#>                                                                                            text`\
`#> 1                                               boundary (singular) fit: see help('isSingular')`\
`#> 2 boundary (singular) fit: random-effect covariance at the boundary (lme4 isSingular, tol 1e-4)`

## Diagnostics of a random-effects model

\
`dg`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``fit``, ``study``)`\
`dg`\
`#> <lmm_diagnosis> lme4 | spec a4765823 | status ok`\
`#>   180 obs, 18 subjects; gaussian family, identity link; logLik -871.8346 (REML); 3 covariance parameters`\
`#> `\
`#> Convergence`\
`#>   no warnings; optimizer reports convergence`\
`#> `\
`#> Variance components`\
`#>   sd((Intercept))                                   25.0513 `\
`#>   sd(Days)                                           5.9882 `\
`#>   cor((Intercept), Days)                             0.0000 `\
`#>   sd(residual)                                      25.5653 `\
`#> `\
`#> Observations by visit / time point`\
`#>   0            18 obs    18 subjects (100%)`\
`#>   1            18 obs    18 subjects (100%)`\
`#>   2            18 obs    18 subjects (100%)`\
`#>   3            18 obs    18 subjects (100%)`\
`#>   4            18 obs    18 subjects (100%)`\
`#>   5            18 obs    18 subjects (100%)`\
`#>   6            18 obs    18 subjects (100%)`\
`#>   7            18 obs    18 subjects (100%)`\
`#>   8            18 obs    18 subjects (100%)`\
`#>   9            18 obs    18 subjects (100%)`\
`#>   rows in the data 180, used 180, dropped 0 (missing values in the model variables)`\
`#> `\
`#> Model against empirical covariance`\
`#>   not available (continuous time without visit factor, or no per-subject matrix); see the variogram`\
`#> `\
`#> Autocorrelation of decorrelated residuals: lag 1 = 0.268 (bound +/- 0.154); largest |acf| over lags = 0.353`\
`#> Decorrelated residuals: mean 0.023, variance 0.994 (1 for a well-fitting covariance model)`\
`#> `\
`#> Influence of subjects (leave one subject out)`\
`#>   18 refits; Cook's distance of the fixed effects: median 0.0516, max 0.1541 (flag > 4/n = 0.2222)`\
`#>   no subject flagged`

Besides residuals, the random-effect predictions are checked: `blup_qq`
for normality of the predicted intercepts and slopes, `blup_pairs` for
their relation, `profiles` shows the subjects’ trajectories with the
model’s mean, and `influence` the effect of leaving each subject out.

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"profiles"``)`

![](random-slopes_files/figure-html/plots-1.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"blup_pairs"``)`

![](random-slopes_files/figure-html/plots-2.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"influence"``)`

![](random-slopes_files/figure-html/plots-3.png)

### Interpret trajectories, predictions and influence separately

In the profiles plot, individual lines reveal heterogeneity while the
observed and model means address the population trend. Close mean curves
are compatible with a wrong covariance. Conversely, changing case mix at
later times can move observed averages without any change in the true
mean model; check the subjects and covariate mix behind each observed
mean.

For time values $`t`$ and $`u`$, the random intercept/slope contribution
to the covariance is $`G_{00}+(t+u)G_{01}+tuG_{11}`$. On the diagonal
use $`u=t`$ and add the conditional residual variance. This explains why
a random slope can give a changing marginal variance without a
visit-specific residual SD. The meaning of $`G_{01}`$ depends on the
time origin: centering at $`c`$ changes the intercept deviation to
$`b_0+cb_1`$ and its covariance with the slope to $`G_{01}+cG_{11}`$.
Choose an origin that has a useful interpretation.

The random-effect scatter shows predictions, not draws directly observed
from $`G`$. Sparse or noisy subject histories shrink more strongly
toward zero; the slope of the point cloud is not a substitute for the
fitted covariance, and a Q–Q plot of the predictions is not a formal
test of the latent Gaussian distribution. Investigate extreme points
with the original trajectories and inspect the estimated variance
components for boundary behavior.

An influence plot compares the full fit with leave-one-subject-out
refits. Cook’s distance summarizes shifts in the fixed-effect vector
relative to its estimated uncertainty. The $`4/n`$ line is a screening
convention, not a hypothesis test or a deletion rule. Check failed
refits separately and, for flagged subjects, check data integrity and
the specific contrast of interest. Low Cook’s distances do not establish
that the random-effect covariance is insensitive to the same deletions.

## A count response

[`MASS::epil`](https://rdrr.io/pkg/MASS/man/epil.html) has the number of
epileptic seizures of 59 patients in four consecutive two-week periods
under a drug or placebo, with the baseline count and age. The response
is a count, so the family is Poisson or negative binomial, not Gaussian;
[`lmm_response_type()`](../reference/lmm_response_type.md) recognises
that.

\
`epil`` ``<-`` ``MASS``::`[`epil`](https://rdrr.io/pkg/MASS/man/epil.html)\
`epil``$``visit`` ``<-`` `[`as.numeric`](https://rdrr.io/r/base/numeric.html)`(``epil``$``period``)`\
`st`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``epil``, response ``=`` ``"y"``, subject ``=`` ``"subject"``, time_cont ``=`` ``"visit"``,`\
`                group ``=`` ``"trt"``, covariates ``=`` `[`c`](https://rdrr.io/r/base/c.html)`(``"lbase"``, ``"lage"``)``)`\
`st``$``response_type``[`[`c`](https://rdrr.io/r/base/c.html)`(``"type"``, ``"family_candidates"``)``]`\
`#> $type`\
`#> [1] "integer_nonneg"`\
`#> `\
`#> $family_candidates`\
`#> [1] "poisson"  "nbinom2"  "gaussian"`

With a non-Gaussian family only the random-effect (G-side) structures
exist: within-subject correlation is modelled on that side. The fixed
part is given explicitly, and both families are fitted with `glmmTMB`.

\
`fixed`` ``<-`` ``~`` ``trt`` ``+`` ``lbase`` ``+`` ``lage`` ``+`` ``visit`\
`f_p`` ``<-`` `[`lmm_fit`](../reference/lmm_fit.md)`(`[`lmm_spec`](../reference/lmm_spec.md)`(``st``, family ``=`` ``"poisson"``, fixed ``=`` ``fixed``)``, ``st``, ``"glmmTMB"``)`\
`f_n`` ``<-`` `[`lmm_fit`](../reference/lmm_fit.md)`(`[`lmm_spec`](../reference/lmm_spec.md)`(``st``, family ``=`` ``"nbinom2"``, fixed ``=`` ``fixed``)``, ``st``, ``"glmmTMB"``)`\
[`c`](https://rdrr.io/r/base/c.html)`(``poisson ``=`` ``f_p``$``status``, nbinom2 ``=`` ``f_n``$``status``)`\
`#> poisson nbinom2 `\
`#>    "ok"    "ok"`\
[`rbind`](https://rdrr.io/r/base/cbind.html)`(``poisson ``=`` `[`unlist`](https://rdrr.io/r/base/unlist.html)`(``f_p``$``ic``)``, nbinom2 ``=`` `[`unlist`](https://rdrr.io/r/base/unlist.html)`(``f_n``$``ic``)``)`\
`#>              AIC     AICc      BIC k   n`\
`#> poisson 1346.017 1346.384 1366.800 6 236`\
`#> nbinom2 1266.016 1266.508 1290.263 7 236`

The two likelihoods are on the same counts and from the same engine, so
reading the two rows side by side is sensible, and the negative binomial
model is far better here. lmmlab itself ranks models within one family
only: across families the likelihoods are not always comparable, so
[`lmm_compare()`](../reference/lmm_compare.md) keeps families in
separate groups.

Diagnostics for non-Gaussian models are simulation based. The response
is simulated from the fitted model (with new random effects,
`re = "new"`, so that the whole model is checked), and the randomised
quantile residual of each observation is its position among its
simulated values: uniform on (0, 1) under a correct model. The seed
comes from the specification hash, so the result is reproducible and the
random-number state of your session is left untouched.

\
`dg_p`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``f_p``, ``st``, influence ``=`` ``"no"``, nsim ``=`` ``250``)`\
`dg_n`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``f_n``, ``st``, influence ``=`` ``"no"``, nsim ``=`` ``250``)`\
`dg_p``$``tests``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"test"``, ``"statistic"``, ``"p.value"``)``]`\
`#>                     test  statistic      p.value`\
`#> 1             uniformity 0.06259767 5.737052e-01`\
`#> 2               outliers 0.02118644 3.585657e-02`\
`#> 3             dispersion 1.46442580 1.035857e-01`\
`#> 4                  zeros 1.57060912 8.764940e-02`\
`#> 5 conditional_dispersion 1.58269202 4.141969e-08`\
`dg_n``$``tests``[``, `[`c`](https://rdrr.io/r/base/c.html)`(``"test"``, ``"statistic"``, ``"p.value"``)``]`\
`#>                     test  statistic   p.value`\
`#> 1             uniformity 0.06270733 0.4900398`\
`#> 2               outliers 0.01271186 0.1314741`\
`#> 3             dispersion 1.04194620 0.6693227`\
`#> 4                  zeros 1.32794457 0.2071713`\
`#> 5 conditional_dispersion 0.77319617 0.9954397`

The tests are uniformity of the quantile residuals, outliers
(observations beyond every simulated value), dispersion (observed
against simulated sum of squared standardised deviations), the number of
zeros and the conditional dispersion. They answer different questions
and are reported separately.

The two dispersion checks differ. The simulation check draws new random
effects, which already spread the simulated data, so a simulated sum of
squares varies a lot and the check is weak: for the Poisson model its
ratio is 1.46 with p 0.1, much less than the difference of the
likelihoods above. The conditional dispersion is the Pearson chi-square
over the residual degrees of freedom, with the random effects at their
predictions; it is sharp (1.58 for the Poisson model, p 4.1e-08, against
0.77 for the negative binomial model). It is one-sided and conservative:
the predicted random effects absorb part of the variation, so for a
correct model the ratio is below 1 (0.84 on average in simulated Poisson
counts of 40 subjects with six visits and a random intercept), and a
ratio below 1 does not show underdispersion. It is defined for count
families only. Use it for overdispersion, and read the other checks with
it, the likelihood and the plots.

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg_p``, ``"q_qq"``)`

![](random-slopes_files/figure-html/count-plots-1.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg_n``, ``"q_qq"``)`

![](random-slopes_files/figure-html/count-plots-2.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg_n``, ``"calibration"``)`

![](random-slopes_files/figure-html/count-plots-3.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg_n``, ``"dispersion"``)`

![](random-slopes_files/figure-html/count-plots-4.png)

Calibration compares the observed mean with the simulated mean in ten
bins of the predicted mean. For a binary response `binned` draws binned
residuals with their bounds; `zeros` and `dispersion` show the observed
value against the simulated distribution. `re = "fitted"` simulates with
the estimated random effects kept (for `lme4` fits only, since `glmmTMB`
cannot simulate conditionally on them).
