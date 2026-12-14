# Средние по визитам, время случайного наклона и время остатков

В исследовании могут быть заданы категориальный плановый визит,
номинальная неделя и фактический день оценки. Модель может оценивать
отдельное среднее для каждого планового визита, учитывать индивидуальные
тренды по номинальным неделям и задавать остаточную корреляцию в
зависимости от числа дней между измерениями. Кроме того, для каждого
планового визита можно оценить своё остаточное стандартное отклонение.

Чтобы построить эти модели в приложении, следуйте [пошаговому
руководству для
GUI](#%D0%BF%D0%BE%D1%81%D1%82%D1%80%D0%BE%D0%B5%D0%BD%D0%B8%D0%B5-%D0%BC%D0%BE%D0%B4%D0%B5%D0%BB%D0%B5%D0%B9-%D0%B2-%D0%B3%D1%80%D0%B0%D1%84%D0%B8%D1%87%D0%B5%D1%81%D0%BA%D0%BE%D0%BC-%D0%B8%D0%BD%D1%82%D0%B5%D1%80%D1%84%D0%B5%D0%B9%D1%81%D0%B5),
используя встроенный пример.

| Компонент модели | Столбец | Интерпретация |
|----|----|----|
| Фиксированное среднее | `VISIT` | Отдельное ожидаемое среднее для каждого планового визита |
| Эффекты субъекта | `WEEK` | Случайные интерсепт и наклон на номинальную неделю |
| Остаточная корреляция | `ADY` | Экспоненциальное затухание по фактическому интервалу в днях |
| Остаточное стандартное отклонение | `VISIT` | Свой масштаб остатка для каждого планового визита |

## Моделирование исследования

В примере группа лечения и исходное измерение постоянны внутри субъекта.
В приложении используются те же симулированные данные и дополнительно
вычисляется `TIMEDEV`.

\
[`set.seed`](https://rdrr.io/r/base/Random.html)`(``184``)`\
`trial`` ``<-`` `[`expand.grid`](https://rdrr.io/r/base/expand.grid.html)`(``VISIT ``=`` `[`factor`](https://rdrr.io/r/base/factor.html)`(``1``:``5``)``, ID ``=`` `[`factor`](https://rdrr.io/r/base/factor.html)`(``1``:``100``)``)`\
`visit_index`` ``<-`` `[`as.integer`](https://rdrr.io/r/base/integer.html)`(``trial``$``VISIT``)`\
`trial``$``WEEK`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``0``, ``1``, ``2``, ``4``, ``8``)``[``visit_index``]`\
`trial``$``ADY`` ``<-`` ``7`` ``*`` ``trial``$``WEEK`` ``+`` ``stats``::`[`runif`](https://rdrr.io/r/stats/Uniform.html)`(`[`nrow`](https://rdrr.io/r/base/nrow.html)`(``trial``)``, ``-``1.6``, ``1.6``)`\
`sd_visit`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``.7``, ``1.1``, ``.9``, ``1.4``, ``1.2``)`\
`trial``$``Y`` ``<-`` `[`unlist`](https://rdrr.io/r/base/unlist.html)`(`[`lapply`](https://rdrr.io/r/base/lapply.html)`(`[`split`](https://rdrr.io/r/base/split.html)`(``trial``, ``trial``$``ID``)``, ``function``(``d``)`` ``{`\
`  ``D`` ``<-`` `[`diag`](https://rdrr.io/r/base/diag.html)`(``sd_visit``[`[`as.integer`](https://rdrr.io/r/base/integer.html)`(``d``$``VISIT``)``]``)`\
`  ``C`` ``<-`` ``.82``^`[`abs`](https://rdrr.io/r/base/MathFun.html)`(`[`outer`](https://rdrr.io/r/base/outer.html)`(``d``$``ADY``, ``d``$``ADY``, ``"-"``)``)`\
`  ``mean`` ``<-`` ``.4`` ``*`` ``d``$``WEEK`` ``+`` ``stats``::`[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(``1``)`` ``+`` ``stats``::`[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(``1``, sd ``=`` ``.2``)`` ``*`` ``d``$``WEEK`\
`  ``mean`` ``+`` `[`drop`](https://rdrr.io/r/base/drop.html)`(`[`t`](https://rdrr.io/r/base/t.html)`(`[`chol`](https://rdrr.io/r/base/chol.html)`(``D`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` ``C`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` ``D``)``)`` `[`%*%`](https://rdrr.io/r/base/matmult.html)` ``stats``::`[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(`[`nrow`](https://rdrr.io/r/base/nrow.html)`(``d``)``)``)`\
`}``)``, use.names ``=`` ``FALSE``)`\
`trial``$``ACTARM`` ``<-`` `[`factor`](https://rdrr.io/r/base/factor.html)`(`[`ifelse`](https://rdrr.io/r/base/ifelse.html)`(`[`as.integer`](https://rdrr.io/r/base/integer.html)`(``trial``$``ID``)`` `[`%%`](https://rdrr.io/r/base/Arithmetic.html)` ``2L``, ``"Control"``, ``"Treatment"``)``)`\
`trial``$``BASE`` ``<-`` ``stats``::`[`rnorm`](https://rdrr.io/r/stats/Normal.html)`(`[`nlevels`](https://rdrr.io/r/base/nlevels.html)`(``trial``$``ID``)``)``[`[`as.integer`](https://rdrr.io/r/base/integer.html)`(``trial``$``ID``)``]`\
`trial``$``PLANNED_DAY`` ``<-`` ``7`` ``*`` ``trial``$``WEEK`\
`trial``$``Y`` ``<-`` ``trial``$``Y`` ``+`` ``.4`` ``*`` ``trial``$``BASE`` ``+`` ``.08`` ``*`` ``(``trial``$``ADY`` ``-`` ``trial``$``PLANNED_DAY``)`

## Среднее по визитам и случайный наклон по номинальным неделям

Среднее может свободно различаться по визитам и группам лечения.
Индивидуальное отклонение от этого среднего задаётся случайным
интерсептом и линейным наклоном по номинальным неделям.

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

При коррелированных случайных интерсепте и наклоне отклонение субъекта
*i* равно $`b_{0i} + b_{1i}\,WEEK_{ij}`$. Линейность относится к
отклонению отдельного субъекта; популяционная траектория по-прежнему
может различаться по визитам. Выбирайте нулевую неделю в содержательно
значимой точке, чтобы у $`b_{0i}`$ была полезная интерпретация. Оценки
наклонов субъектов — условные предсказания; особенно при малом числе
визитов они могут быть стянуты к нулю.

## Плановые визиты и фактическое время в фиксированных эффектах

Определим отклонение как фактический день минус плановый день, используя
одинаковые начало отсчёта и единицы измерения. Отрицательное значение
соответствует более ранней оценке. В примере плановый день вычисляется
по запланированной неделе. В реальных данных используйте день,
определённый протоколом и расписанием субъекта.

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
`# Проверка ранга именно этой матрицы фиксированных эффектов на используемой выборке.`\
`vars`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``"Y"``, ``"ID"``, ``"BASE"``, ``"VISIT"``, ``"ACTARM"``, ``"TIMEDEV"``)`\
`d`` ``<-`` ``d``[`[`complete.cases`](https://rdrr.io/r/stats/complete.cases.html)`(``d``[``, ``vars``]``)``, ``]`\
`X`` ``<-`` `[`model.matrix`](https://rdrr.io/r/stats/model.matrix.html)`(``~`` ``BASE`` ``*`` ``VISIT`` ``+`` ``ACTARM`` ``*`` ``VISIT`` ``+`` ``TIMEDEV``, ``d``)`\
[`c`](https://rdrr.io/r/base/c.html)`(``rank ``=`` `[`qr`](https://rdrr.io/r/base/qr.html)`(``X``)``$``rank``, columns ``=`` `[`ncol`](https://rdrr.io/r/base/nrow.html)`(``X``)``)`\
`#>    rank columns `\
`#>      16      16`

Если в визите нет вариации `TIMEDEV`, его отдельный наклон по времени
оценить нельзя. Общий наклон всё же может быть оцениваемым, если
вариация есть в других визитах и полная матрица дизайна имеет полный
ранг. Если `TIMEDEV` постоянен внутри **каждого** визита, эта переменная
является линейной комбинацией индикаторов визита и отдельный эффект
времени не оценивается. Даже внутривизитной вариации недостаточно, если
`TIMEDEV` коллинеарен другим членам модели.

\
`timing_study`` ``<-`` `[`lmm_roles`](../reference/lmm_roles.md)`(``d``, response ``=`` ``"Y"``, subject ``=`` ``"ID"``, time_cat ``=`` ``"VISIT"``)`\
`timing_spec`` ``<-`` `[`lmm_spec`](../reference/lmm_spec.md)`(``timing_study``, time ``=`` ``"cat"``, ranef ``=`` ``"RI"``,`\
`                        fixed ``=`` ``~`` ``BASE`` ``*`` ``VISIT`` ``+`` ``ACTARM`` ``*`` ``VISIT`` ``+`` ``TIMEDEV``)`\
`timing_fit`` ``<-`` `[`lmm_fit_ladder`](../reference/lmm_fit_ladder.md)`(``timing_spec``, ``timing_study``, ``"nlme"``)`\
[`subset`](https://rdrr.io/r/base/subset.html)`(``timing_fit``$``coef``, ``term`` ``==`` ``"TIMEDEV"``)`\
`#>      term  estimate         se  df statistic    p.value`\
`#> 8 TIMEDEV 0.1190015 0.06090553 387  1.953869 0.05143664`

Коэффициент времени — скорректированное изменение ожидаемого результата
на каждый день задержки относительно плана; наклон общий для визитов и
групп лечения. При `TIMEDEV = 0` среднее модели относится к
запланированному дню. Если данные позволяют оценить эти взаимодействия,
добавьте `VISIT:TIMEDEV` для отдельных наклонов по визитам или
`ACTARM:TIMEDEV` для отдельных наклонов по группам. Не трактуйте
коэффициент времени как причинный эффект, если сроки оценки зависят от
состояния пациента.

## Сравнение дискретного и непрерывного остаточного времени

`AR1` задаёт одинаковую корреляцию для каждой соседней пары плановых
визитов. `SP_EXP` задаёт корреляцию $`\exp(-|t_{ij}-t_{ik}|/a)`$, где
$`a`$ — диапазон в единицах столбца времени. Например, интервалы от 4-й
до 8-й недели и от 12-й до 24-й недели оба составляют один шаг, если
визиты соседние в расписании. По шкале дней плановые интервалы равны
соответственно 28 и 84 дням. Фактические интервалы могут дополнительно
различаться между субъектами.

Чтобы сравнение изолировало предположение об остаточной корреляции,
оставьте одинаковыми фиксированную формулу, группировку дисперсии,
движок и наблюдения. В примере сначала ограничивается когорта; проверка
полноты включает `ADY`, хотя дискретной модели этот столбец не нужен.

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

Именованное соответствие назначает `ADY` только для `SP_EXP`. Если в
исследовании также задана роль непрерывного времени и проверка шага
исключает дискретную структуру, параметр `include = "AR1"` явно
запрашивает модель по индексу визита. Сравнивайте информационные
критерии внутри одной группы сравнения. На нерегулярной сетке эти модели
обычно не вложены, поэтому тест отношения правдоподобий неприменим. На
регулярной сетке экспоненциальная корреляция при положительном параметре
может воспроизводить AR(1). Здесь сравниваются две маргинальные модели.
Симулированные данные также содержат случайные эффекты субъектов,
поэтому информационные критерии ранжируют два приближения маргинальной
ковариации, но не определяют остаточную корреляцию, использованную при
генерации данных после учёта этих эффектов.

В `nlme` экспоненциальная модель является непрерывновременным вариантом
AR(1), где $`\rho = \exp(-1/a)`$, а $`\rho`$ — корреляция на интервале в
одну единицу времени. Следующий пример вычисляет её по оценённому
диапазону пространственной структуры и показывает ту же ковариационную
модель через `corCAR1`.

\
`continuous`` ``<-`` ``fits``$``fits``[[`[`which`](https://rdrr.io/r/base/which.html)`(`[`lmm_fit_table`](../reference/lmm_fit_table.md)`(``fits``)``$``resid`` ``==`` ``"SP_EXP"``)``]``]`\
`range`` ``<-`` `[`as.numeric`](https://rdrr.io/r/base/numeric.html)`(`[`coef`](https://rdrr.io/r/stats/coef.html)`(``continuous``$``native``$``modelStruct``$``corStruct``,`\
`                         unconstrained ``=`` ``FALSE``)``)``[``1``]`\
`rho_day`` ``<-`` `[`exp`](https://rdrr.io/r/base/Log.html)`(``-``1`` ``/`` ``range``)`\
`# Инициализируем непрерывновременную AR(1) эквивалентной положительной корреляцией.`\
`car1`` ``<-`` ``nlme``::`[`gls`](https://rdrr.io/pkg/nlme/man/gls.html)`(`\
`  ``Y`` ``~`` ``BASE`` ``*`` ``VISIT`` ``+`` ``ACTARM`` ``*`` ``VISIT``, data ``=`` ``common``,`\
`  correlation ``=`` ``nlme``::`[`corCAR1`](https://rdrr.io/pkg/nlme/man/corCAR1.html)`(``value ``=`` ``rho_day``, form ``=`` ``~`` ``ADY`` ``|`` ``ID``)``,`\
`  weights ``=`` ``nlme``::`[`varIdent`](https://rdrr.io/pkg/nlme/man/varIdent.html)`(``form ``=`` ``~`` ``1`` ``|`` ``VISIT``)``, method ``=`` ``"REML"`\
`)`\
[`c`](https://rdrr.io/r/base/c.html)`(``rho_day ``=`` ``rho_day``, spatial_logLik ``=`` ``continuous``$``logLik``,`\
`  car1_logLik ``=`` `[`as.numeric`](https://rdrr.io/r/base/numeric.html)`(`[`logLik`](https://rdrr.io/r/stats/logLik.html)`(``car1``)``)``)`\
`#>        rho_day spatial_logLik    car1_logLik `\
`#>      0.9600612   -864.3782901   -864.3782901`

## Сочетание случайного наклона, фактического времени остатков и разной дисперсии по визитам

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
`#>                                                                                                                                                                                                                                                               note`\
`#> 1                                 mmrm has no random-effect terms; Separate residual variance groups (variance_by) are supported by nlme and by glmmTMB with VC.; G+R (random effects plus residual structure) for this specification is implemented for nlme only`\
`#> 2                                                                                                                                                                                                                                                                 `\
`#> 3 lme4 has no residual (R-side) covariance structure; G-side only; Separate residual variance groups (variance_by) are supported by nlme and by glmmTMB with VC.; G+R (random effects plus residual structure) for this specification is implemented for nlme only`\
`#> 4             Separate residual variance groups (variance_by) are supported by nlme and by glmmTMB with VC.; G+R (random effects plus residual structure) for this specification is implemented for nlme only; <times> must be a glmmTMB::numFactor(<time>) column`\
`fit`` ``<-`` `[`lmm_fit`](../reference/lmm_fit.md)`(``spec``, ``study``, ``"nlme"``)`\
[`lmm_code`](../reference/lmm_code.md)`(``spec``, ``"nlme"``)`\
`#> # lmmlab spec 9413dbea | mixed | gaussian (identity link) | engine: nlme`\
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

Для этой комбинации пакет использует гауссов движок `nlme`. Маргинальная
ковариация подогнанной модели равна $`V_i = Z_i G Z_i^\top + R_i`$.
Столбец случайного наклона в $`Z_i`$ — `WEEK`. Остаточная ковариация
$`R_i = D_i C_i D_i`$ использует в $`D_i`$ отдельные стандартные
отклонения для визитов, а в $`C_i`$ — фактические интервалы в днях.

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

## Проверка разделимости компонентов ковариации

\
`diagnosis`` ``<-`` `[`lmm_diagnose`](../reference/lmm_diagnose.md)`(``fit``, influence ``=`` ``"no"``)`\
`diagnosis``$``gr``$``sensitivity`\
`#>   parameters_g parameters_r rank_g rank_r joint_rank shared_directions`\
`#> 1            3            6      3      6          9                 0`\
`#>   relative_smallest_sv    status detail min_gr_angle_deg`\
`#> 1            0.0377807 full_rank   <NA>         17.71475`\
[`head`](https://rdrr.io/r/utils/head.html)`(``diagnosis``$``gr``$``subjects``)`\
`#>   subject n_obs min_eig_r min_eig_v relative_error valid`\
`#> 1       1     5 0.6583723 0.3225929              0  TRUE`\
`#> 2      10     5 0.6555570 0.3174686              0  TRUE`\
`#> 3     100     5 0.6481030 0.2992881              0  TRUE`\
`#> 4      11     5 0.6701530 0.3027631              0  TRUE`\
`#> 5      12     5 0.6669697 0.3275715              0  TRUE`\
`#> 6      13     5 0.6080344 0.2915460              0  TRUE`

Совместный ранг показывает, сколькими независимыми способами изменения
параметров модели меняют $`V_i`$ при наблюдаемых расписаниях субъектов.
Недостаточный ранг означает, что при данной подгонке некоторые
направления локально неразличимы. `shared_directions` оценивает
перекрытие направлений влияния частей $`G`$ и $`R`$. Относительное
наименьшее сингулярное значение может сигнализировать о почти линейной
зависимости. Полный ранг — лишь локальная проверка: он не гарантирует
высокой точности оценивания каждого параметра. Одной положительной
определённости $`V_i`$ недостаточно, чтобы разделить $`G`$ и $`R`$.

## Построение моделей в графическом интерфейсе

Запустите приложение командой [`lmm_run()`](../reference/lmm_app.md).
Откройте **4 Структуры → Пошаговые примеры: визит и время** и выберите
руководство по модели. В каждом руководстве перечислены настройки,
ожидаемые кандидаты и проверки. В последнем примере дискретная и
непрерывная модели подгоняются совместно для сравнения.

Open one guide below. Each starts with the built-in data and lists the
fields to set through fitting. Start again from **1 Data** when
following a different guide.

**Treatment group and fixed effects.** When you enter a **Fixed-effects
formula**, the formula determines the fixed effects. `ACTARM * VISIT`
includes `ACTARM`, `VISIT` and `ACTARM:VISIT`, so treatment differences
can vary by visit. In guides whose formula includes `ACTARM`, you can
also set **Group (treatment, exposure)** to `ACTARM` for diagnostic
profiles by treatment arm. Keep the same formula. When the formula field
is empty, the app uses the assigned roles to build the formula.

Visit means with a random slope by nominal week

The mean and treatment contrast can vary by scheduled visit. Each
subject has a random intercept and a random slope in nominal weeks, with
an estimated correlation between them.

#### 1 Data

Select **An example**. In **Example**, choose **Visit and time (lmmlab):
scheduled and actual assessments**. Click **Use these data**.

#### 2 Roles

| Field | Value |
|----|----|
| Response | `Y` |
| Subject | `ID` |
| How is time recorded? | A visit factor |
| Visit factor | `VISIT` |
| Group (treatment, exposure) and Baseline value of the response | (none) in both fields |
| Covariates | Clear the field |

Click **Apply roles**. The formula in the next tab supplies the fixed
effects.

#### 3 Model

| Field                 | Value                       |
|-----------------------|-----------------------------|
| Family                | `gaussian`                  |
| Estimation            | REML                        |
| Fixed-effects formula | `Y ~ BASE + ACTARM * VISIT` |

Click **Apply model**.

#### 4 Structures

Clear the other model spaces. Expand **Time and variance by model
component** for the last three fields.

| Field | Value |
|----|----|
| Model spaces to search | **Random effects** only |
| Random-effects structures (G side) | Click **none**, then tick `RI_SLOPE_UN` |
| Residual structures (R side) | Click **none** |
| Random slope time | `WEEK` |
| Spatial correlation time | Use continuous time role |
| Residual variance by (nlme) | Use residual structure default |

Click **Build the candidate list** and check **Candidates**. **One kept
candidate: `RI_SLOPE_UN` (random effects).**

If the reason says a random slope needs numeric time, set **Random slope
time** to `WEEK`. Keep **How is time recorded?** on **A visit factor**.

#### 5 Plan and fit

Choose **Choose the engines** and tick only `nlme`. Leave **Largest
number of fits allowed** at `200`. Click **Make the plan**, verify the
plan lists 1 fit, then click **Run 1 fits**.

#### 6 Compare and select

Set **Information criterion** to **BIC**, leave **Corridor** at `2` and
click **Compare**. Select the fit and click **Choose this model**. In
**Chosen model**, check that the fixed formula uses `VISIT` and the
random term uses `WEEK` within `ID`.

Adjust the visit means for early or late assessment

The demo includes `TIMEDEV = ADY - PLANNED_DAY` in days. Zero denotes an
on-time assessment. Its coefficient is the adjusted mean change per day
later than planned, shared across visits and arms. `RI` allows a
subject-specific intercept.

The formula below includes the treatment effects through
`ACTARM * VISIT`. Set **Group (treatment, exposure)** to `ACTARM` if you
want diagnostic profiles by treatment arm. The same formula applies with
either group setting.

#### 1 Data

Select **An example**. In **Example**, choose **Visit and time (lmmlab):
scheduled and actual assessments**. Click **Use these data**.

#### 2 Roles

| Field | Value |
|----|----|
| Response | `Y` |
| Subject | `ID` |
| How is time recorded? | A visit factor |
| Visit factor | `VISIT` |
| Group (treatment, exposure) and Baseline value of the response | (none) in both fields |
| Covariates | Clear the field |

Click **Apply roles**. The formula in the next tab supplies the fixed
effects.

#### 3 Model

| Field                 | Value                                         |
|-----------------------|-----------------------------------------------|
| Family                | `gaussian`                                    |
| Estimation            | REML                                          |
| Fixed-effects formula | `Y ~ BASE * VISIT + ACTARM * VISIT + TIMEDEV` |

Click **Apply model**.

#### 4 Structures

Clear the other model spaces. Expand **Time and variance by model
component** for the last three fields.

| Field                              | Value                          |
|------------------------------------|--------------------------------|
| Model spaces to search             | **Random effects** only        |
| Random-effects structures (G side) | Click **none**, then tick `RI` |
| Residual structures (R side)       | Click **none**                 |
| Random slope time                  | Use continuous time role       |
| Spatial correlation time           | Use continuous time role       |
| Residual variance by (nlme)        | Use residual structure default |

Click **Build the candidate list** and check **Candidates**. **One kept
candidate: `RI` (random effects).**

If the reason says `random_time` requires a random slope, reset **Random
slope time** to **Use continuous time role**. With your own data,
compute `TIMEDEV` before loading, check for variation within visits, and
check the rank of the fixed-effects design.

#### 5 Plan and fit

Choose **Choose the engines** and tick only `nlme`. Leave **Largest
number of fits allowed** at `200`. Click **Make the plan**, verify the
plan lists 1 fit, then click **Run 1 fits**.

#### 6 Compare and select

Set **Information criterion** to **BIC**, leave **Corridor** at `2` and
click **Compare**. Select the fit and click **Choose this model**. In
**Chosen model**, check the fixed term `TIMEDEV` and the random
intercept within `ID`.

AR1 on scheduled visits

This marginal model uses a discrete AR(1) correlation. Adjacent
scheduled visits have the same residual correlation even when their
actual day gaps differ. Each visit has its own residual variance.

#### 1 Data

Select **An example**. In **Example**, choose **Visit and time (lmmlab):
scheduled and actual assessments**. Click **Use these data**.

#### 2 Roles

| Field | Value |
|----|----|
| Response | `Y` |
| Subject | `ID` |
| How is time recorded? | A visit factor |
| Visit factor | `VISIT` |
| Group (treatment, exposure) and Baseline value of the response | (none) in both fields |
| Covariates | Clear the field |

Click **Apply roles**. The formula in the next tab supplies the fixed
effects.

#### 3 Model

| Field                 | Value                               |
|-----------------------|-------------------------------------|
| Family                | `gaussian`                          |
| Estimation            | REML                                |
| Fixed-effects formula | `Y ~ BASE * VISIT + ACTARM * VISIT` |

Click **Apply model**.

#### 4 Structures

Clear the other model spaces. Expand **Time and variance by model
component** for the last three fields.

| Field | Value |
|----|----|
| Model spaces to search | **Marginal (residual structures across visits)** only |
| Random-effects structures (G side) | Click **none** |
| Residual structures (R side) | Click **none**, then tick `AR1` |
| Random slope time | Use continuous time role |
| Spatial correlation time | Use continuous time role |
| Residual variance by (nlme) | `VISIT` |

Click **Build the candidate list** and check **Candidates**. **One kept
candidate: `AR1` (marginal).**

If the reason says `AR1` needs a visit index, check the **Visit factor**
in **2 Roles**. If your own data provoke the equal-spacing message, keep
`AR1` only if the scheduled visit-index assumption is appropriate.

#### 5 Plan and fit

Choose **Choose the engines** and tick only `nlme`. Leave **Largest
number of fits allowed** at `200`. Click **Make the plan**, verify the
plan lists 1 fit, then click **Run 1 fits**.

#### 6 Compare and select

Set **Information criterion** to **BIC**, leave **Corridor** at `2` and
click **Compare**. Select the fit and click **Choose this model**. In
**Chosen model**, check for `corAR1` on the visit index and `varIdent`
grouped by `VISIT`.

SP_EXP on actual assessment days

This marginal model uses an exponential residual correlation that decays
with the actual day gap between assessments of the same subject. Each
scheduled visit has its own residual variance.

#### 1 Data

Select **An example**. In **Example**, choose **Visit and time (lmmlab):
scheduled and actual assessments**. Click **Use these data**.

#### 2 Roles

| Field | Value |
|----|----|
| Response | `Y` |
| Subject | `ID` |
| How is time recorded? | A visit factor |
| Visit factor | `VISIT` |
| Group (treatment, exposure) and Baseline value of the response | (none) in both fields |
| Covariates | Clear the field |

Click **Apply roles**. The formula in the next tab supplies the fixed
effects.

#### 3 Model

| Field                 | Value                               |
|-----------------------|-------------------------------------|
| Family                | `gaussian`                          |
| Estimation            | REML                                |
| Fixed-effects formula | `Y ~ BASE * VISIT + ACTARM * VISIT` |

Click **Apply model**.

#### 4 Structures

Clear the other model spaces. Expand **Time and variance by model
component** for the last three fields.

| Field | Value |
|----|----|
| Model spaces to search | **Marginal (residual structures across visits)** only |
| Random-effects structures (G side) | Click **none** |
| Residual structures (R side) | Click **none**, then tick `SP_EXP` |
| Random slope time | Use continuous time role |
| Spatial correlation time | `ADY` |
| Residual variance by (nlme) | `VISIT` |

Click **Build the candidate list** and check **Candidates**. **One kept
candidate: `SP_EXP` (marginal).**

If the reason says `SP_EXP` needs a time coordinate, set **Spatial
correlation time** to `ADY`. With your own data, check that `ADY` is
numeric and that retained assessments within a subject have distinct
times.

#### 5 Plan and fit

Choose **Choose the engines** and tick only `nlme`. Leave **Largest
number of fits allowed** at `200`. Click **Make the plan**, verify the
plan lists 1 fit, then click **Run 1 fits**.

#### 6 Compare and select

Set **Information criterion** to **BIC**, leave **Corridor** at `2` and
click **Compare**. Select the fit and click **Choose this model**. In
**Chosen model**, check for `corExp` on `ADY` within `ID` and `varIdent`
grouped by `VISIT`.

Random slope, actual residual time and visit-specific variance

This mixed model estimates a mean per scheduled visit, a
subject-specific intercept and slope in nominal weeks, and residual
correlation by actual day gap. Residual variance can differ by scheduled
visit.

#### 1 Data

Select **An example**. In **Example**, choose **Visit and time (lmmlab):
scheduled and actual assessments**. Click **Use these data**.

#### 2 Roles

| Field | Value |
|----|----|
| Response | `Y` |
| Subject | `ID` |
| How is time recorded? | A visit factor |
| Visit factor | `VISIT` |
| Group (treatment, exposure) and Baseline value of the response | (none) in both fields |
| Covariates | Clear the field |

Click **Apply roles**. The formula in the next tab supplies the fixed
effects.

#### 3 Model

| Field                 | Value       |
|-----------------------|-------------|
| Family                | `gaussian`  |
| Estimation            | REML        |
| Fixed-effects formula | `Y ~ VISIT` |

Click **Apply model**.

#### 4 Structures

Clear the other model spaces. Expand **Time and variance by model
component** for the last three fields.

| Field | Value |
|----|----|
| Model spaces to search | **Random effects with a residual structure** only |
| Random-effects structures (G side) | Click **none**, then tick `RI_SLOPE_UN` |
| Residual structures (R side) | Click **none**, then tick `SP_EXP` |
| Random slope time | `WEEK` |
| Spatial correlation time | `ADY` |
| Residual variance by (nlme) | `VISIT` |

Click **Build the candidate list** and check **Candidates**. **One kept
candidate: `RI_SLOPE_UN` + `SP_EXP` (mixed), with `nlme`.**

If every row is excluded, check that the mixed space is the only one
selected and that both `RI_SLOPE_UN` and `SP_EXP` are ticked. Recheck
the three component fields against the entries in the table.

#### 5 Plan and fit

Choose **Choose the engines** and tick only `nlme`. Leave **Largest
number of fits allowed** at `200`. Click **Make the plan**, verify the
plan lists 1 fit, then click **Run 1 fits**.

#### 6 Compare and select

Set **Information criterion** to **BIC**, leave **Corridor** at `2` and
click **Compare**. Select the fit and click **Choose this model**. In
**Chosen model**, check for a random slope on `WEEK`, `corExp` on `ADY`,
and `varIdent` by `VISIT`. In **7 Diagnose**, set
**Leave-one-subject-out influence** to **No** and click **Diagnose**. In
**G/R covariance sensitivity**, shared directions indicate overlapping
changes in fitted covariance from the G and R components.

Compare AR1 and SP_EXP in one plan

Fit both marginal models on the same rows, using the same fixed formula
and visit-specific residual variances. With your own data, prepare a
single complete analysis cohort that includes completeness on `ADY` as
well as the variables in the fixed formula, subject ID and variance
grouping.

#### 1 Data

Select **An example**. In **Example**, choose **Visit and time (lmmlab):
scheduled and actual assessments**. Click **Use these data**.

#### 2 Roles

| Field | Value |
|----|----|
| Response | `Y` |
| Subject | `ID` |
| How is time recorded? | A visit factor |
| Visit factor | `VISIT` |
| Group (treatment, exposure) and Baseline value of the response | (none) in both fields |
| Covariates | Clear the field |

Click **Apply roles**. The formula in the next tab supplies the fixed
effects.

#### 3 Model

| Field                 | Value                               |
|-----------------------|-------------------------------------|
| Family                | `gaussian`                          |
| Estimation            | REML                                |
| Fixed-effects formula | `Y ~ BASE * VISIT + ACTARM * VISIT` |

Click **Apply model**.

#### 4 Structures

Clear the other model spaces. Expand **Time and variance by model
component** for the last three fields.

| Field | Value |
|----|----|
| Model spaces to search | **Marginal (residual structures across visits)** only |
| Random-effects structures (G side) | Click **none** |
| Residual structures (R side) | Click **none**, then tick `AR1` and `SP_EXP` |
| Random slope time | Use continuous time role |
| Spatial correlation time | `ADY` |
| Residual variance by (nlme) | `VISIT` |

Click **Build the candidate list** and check **Candidates**. **Two kept
candidates: `AR1` and `SP_EXP`. Only `SP_EXP` uses `ADY`. Both use
`VISIT` for residual variance.**

If only one row is kept, read the other row’s **reason**. Verify that
**Visit factor** is `VISIT`, that both residual checkboxes are selected
and that **Spatial correlation time** is `ADY`.

#### 5 Plan and fit

Choose **Choose the engines** and tick only `nlme`. Leave **Largest
number of fits allowed** at `200`. Click **Make the plan**, verify the
plan lists 2 fits, then click **Run 2 fits**.

#### 6 Compare and select

Set **Information criterion** to **BIC**, leave **Corridor** at `2` and
click **Compare**.

      In <strong>Table</strong>, compare the two BIC values within the same <strong>group</strong>. Separate groups call for a check that both fits used the same rows. Select the model to inspect and click <strong>Choose this model</strong>.</p>

Консольный мастер показывает те же поля компонентов при вызове
`lmm_wizard(advanced_times = TRUE)`.
