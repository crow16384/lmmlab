# Непрерывное время, неравные интервалы и пространственная ковариация

Структуры `AR1` и `TOEP` описывают корреляцию между соседними визитами,
считая шаги между ними одинаковыми. При неравных интервалах это
предположение модели, а не свойство данных. Пространственные структуры
непрерывного времени задают корреляцию как функцию фактического
временного расстояния: `SP_EXP` — экспоненциальная, `SP_GAU` — гауссова,
`SP_SPH` — сферическая, `SP_LIN` — линейная. Им требуется числовое
время; они задаются остаточной ковариацией (сторона R) маргинальной
модели.

## Данные с неравными интервалами

В [`datasets::Loblolly`](https://rdrr.io/r/datasets/Loblolly.html)
приведена высота 14 сосен лоблолли в возрасте 3, 5, 10, 15, 20 и 25 лет.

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

Профиль отмечает неодинаковые интервалы между моментами измерений
(`equal spacing: FALSE`); это также указано в списке замечаний. Если
различных моментов времени немного, lmmlab предлагает дополнительно
задать фактор визита. Числовое время сохраняется, поскольку оно
требуется пространственным структурам.

## Какие структуры остаются

В исследовании задано числовое время, но нет фактора визита, поэтому
структуры, использующие индекс визита, недоступны. Остаются структура
независимости `VC` и четыре пространственные структуры:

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

Если дополнительно задать фактор визита (см. последний раздел), станут
доступны структуры, основанные на индексе визита. Структуры,
предполагающие равные интервалы, исключаются из-за неравномерного
времени измерений, если явно не включить их через `include =`. В
спецификации этого исследования числовое время входит в модель среднего:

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

Здесь среднее линейно зависит от возраста, но кривая роста линейной не
является, поэтому с помощью `fixed =` добавляется квадратичный член.
Модель среднего задаёт пользователь; в правой части формулы можно
использовать любые переменные данных.

## Подгонка пространственных структур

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

`SP_EXP` — аналог `AR1` для непрерывного времени. При равных интервалах
некоторые пары структур эквивалентны (`AR1` и `SP_EXP`, а также `SP_SPH`
и `SP_LIN` для четырёх визитов с единичным шагом). Для этих данных
эквивалентности нет; [`lmm_compare()`](../reference/lmm_compare.md)
отмечает только совпадающие на рассматриваемых данных пары. Не каждый
движок поддерживает каждую структуру: здесь сферическую и линейную
структуры подгоняет только `nlme`.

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

Для одной и той же структуры движки дают согласующиеся результаты.
Критерии экспоненциальной, линейной и сферической структур попадают в
один диапазон, поэтому данные не позволяют различить эти модели.
Рекомендуется модель с минимальным BIC, а остальные отмечаются как
сопоставимые. В журнале сохраняются все попытки подгонки, в том числе
случаи, когда потребовался второй оптимизатор:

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

## Что означает пространственная структура

На вариограмме полудисперсия маргинальных остатков сопоставляется с
временным лагом для одних и тех же пар наблюдений — по данным и по
модели. При экспоненциальной структуре кривая растёт к плато; чрезмерно
ограничительная структура оставляет систематическое расхождение.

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

![](spatial-structures-ru_files/figure-html/diagnose-1.png)

Эмпирическая ковариация по визитам здесь недоступна, поскольку в модели
нет фактора визита. Вместо неё рассматриваются вариограмма и
автокорреляция декоррелированных остатков.

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"acf"``)`

![](spatial-structures-ru_files/figure-html/acf-1.png)

\
[`lmm_plot`](../reference/lmm_plot.md)`(``dg``, ``"resid_fitted"``)`

![](spatial-structures-ru_files/figure-html/acf-2.png)

### Как получить проверяемые прогнозы из предположения о расстоянии

Для стационарной экспоненциальной корреляции $`\exp(-d/\phi)`$ величина
$`d`$ — прошедшее время, а $`\phi>0`$ — масштаб дальности в тех же
единицах. Если соседние интервалы равны 12 и 24 неделям, корреляция на
втором интервале равна квадрату корреляции на первом; индексная AR1
считает эти корреляции одинаковыми. На регулярной сетке с шагом
$`\Delta`$ положительный параметр индексной AR1,
$`\rho=\exp(-\Delta/\phi)`$, даёт те же корреляции, что и
экспоненциальное затухание. Это соответствие не работает для
отрицательных корреляций AR1 и нерегулярных интервалов. При переходе от
недель к дням численное значение дальности изменится, но корреляция
останется прежней, если пересчитать и саму дальность.

Полудисперсия разности двух остатков с нулевым средним равна
$`(V_{jj}+V_{kk}-2V_{jk})/2`$. При постоянной дисперсии $`\sigma^2`$
выражение упрощается до $`\sigma^2(1-\rho(d))`$. Поэтому наблюдаемый
тренд эмпирической вариограммы может быть следствием как изменения
дисперсии, так и изменения корреляции. Проверьте, сколько пар приходится
на каждый лаг, и помните, что пары с общим участником зависимы.
Устойчивое расхождение — повод проверить временную шкалу, модель
среднего и масштаб, а не подгонять модель под отдельную точку с малым
числом наблюдений.

## Осознанное использование структуры по индексу визита

Структуру с предположением о равных интервалах можно проверять, если
понимать это предположение. Здесь шаги между измерениями составляют 2 и
5 лет, а индекс визита считает их одинаковыми. Если задать возраст и как
фактор визита, и как числовое время, станут доступны обе формы: `AR1`
использует индекс, а `SP_EXP` — фактическое время. По умолчанию `AR1`
исключается из-за неравных интервалов; аргумент `include =` позволяет
явно включить её.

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

Обе структуры подгоняются к одним данным и одной модели среднего,
поэтому критерии можно сравнивать. Индекс визита может дать лучшее
соответствие, если рост между запланированными возрастами регулярнее по
шагам визитов, чем по годам. Это характеристика данных, а не повод
предпочесть структуру с заведомо неверным предположением. Результат
сравнения следует сообщить вместе с выбранной моделью.
