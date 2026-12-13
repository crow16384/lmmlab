# Атлас ковариационных структур G и R

## Обозначения

Для повторных измерений у субъекта *i*: **yᵢ = Xᵢβ + Zᵢbᵢ + εᵢ**, где
*bᵢ* ~ N(0,G), εᵢ ~ N(0,Rᵢ), а Var(yᵢ)=ZᵢGZᵢᵀ+Rᵢ. **G** — ковариация
случайных эффектов (различия между субъектами), **R** — ковариация
ошибок (связь измерений внутри субъекта). Маргинальная модель задаёт R
напрямую, без G; смешанная модель `lme4` задаёт G и обычно предполагает
R=σ²I. См. также [практический атлас структур](spatial-structures.md).

## Структуры G: случайные эффекты

| Структура | Определение | [`nlme::lme`](https://rdrr.io/pkg/nlme/man/lme.html) | [`lme4::lmer`](https://rdrr.io/pkg/lme4/man/lmer.html) / `glmer` | `glmmTMB` | `mmrm` |
|----|----|----|----|----|----|
| RI | bᵢ₀ ~ N(0,τ₀²) | `random = ~ 1 | id` | `(1 | id)` | `(1 | id)` | Нет случайных эффектов |
| RI_SLOPE_UN | (b₀,b₁)ᵀ ~ N(0,G), свободная матрица 2×2 | `random = ~ time | id` | `(time | id)` | `(time | id)` | Нет случайных эффектов |
| RI_SLOPE_DIAG | G=diag(τ₀²,τ₁²) | `random = list(id = pdDiag(~ time))` | `(1 + time || id)` (числовое время) | `diag(1 + time | id)` | Нет случайных эффектов |

Это типичные формулы R; lmmlab сам формирует термы движков и
подготавливает данные. Формулы случайных эффектов задают G и сами по
себе не добавляют автокорреляцию остатков. В `lme4` оператор `||`
разделяет числовые компоненты случайного эффекта и задаёт нулевую
ковариацию. В `nlme` доступны разные параметризации положительно
определённых матриц, например `pdDiag` и `pdSymm`.

## Структуры R: ковариация остатков

**p** — число визитов, *i,j* — визиты одного субъекта, *d* — расстояние
по реальному времени. В таблице приведены характер матрицы и способы
задания в движках.

| ID lmmlab | Ковариация | Термин `mmrm` | `nlme::gls/lme` | `glmmTMB` | `lme4` |
|----|----|----|----|----|----|
| VC | σ²I | — | `gls()` (по умолчанию) | `homdiag(0 + visit | id)` | Нет |
| DIAG_HET | diag(σ₁²,…,σₚ²) | — | `weights=varIdent(~1|visit)` | `diag(0 + visit | id)` | Нет |
| CS | Общая дисперсия и общая корреляция | `cs(visit|id)` | `corCompSymm(~index|id)` | `homcs(0 + visit | id)` | Нет |
| CSH | Своя дисперсия визита, общая корреляция | `csh(visit|id)` | `corCompSymm(~index|id)` + `varIdent(~1|visit)` | `cs(0 + visit | id)` | Нет |
| AR1 | σ²ρ^ | i−j |  | `ar1(visit|id)` | `corAR1(~index|id)` |
| ARH1 | σᵢσⱼρ^ | i−j |  | `ar1h(visit|id)` | `corAR1` + `varIdent` |
| TOEP | σ²ρ\_ | i−j |  | `toep(visit|id)` | Нет |
| TOEPH | σᵢσⱼρ\_ | i−j |  | `toeph(visit|id)` | Нет |
| ANTE1 / ANTE1H | Свободные соседние корреляции; H также задаёт дисперсии визитов | `ad(visit|id)` / `adh(visit|id)` | Нет | Нет | Нет |
| UN | Произвольная положительно определённая матрица p×p | `us(visit|id)` | `corSymm(~index|id)` + `varIdent(~1|visit)` | `us(0 + visit | id)` | Нет |
| ARMA11 | Корреляция ARMA(1,1) | Нет | `corARMA(~index|id,p=1,q=1)` | Нет | Нет |
| SP_EXP | σ² exp(−d/r) | `sp_exp(time|id)` | `corExp(~time|id)` | `exp(0 + numFactor(time) | id)` | Нет |
| SP_GAU | σ² exp(−(d/r)²) | `sp_gau(time|id)` | `corGaus(~time|id)` | `gau(0 + numFactor(time) | id)` | Нет |
| SP_SPH / SP_LIN | Сферическая / линейная корреляция с конечным радиусом | Нет | `corSpher` / `corLin` | Нет | Нет |

**Важно:** наличие синтаксиса в движке не означает, что соответствующая
комбинация реализована адаптером lmmlab. `mmrm` — маргинальный движок
без G-термов. `lme4` задаёт G, но не поддерживает нативную R-ковариацию.
В зарегистрированных маргинальных моделях `glmmTMB` структурированные
ковариации задаются специальными термами случайных эффектов;
`dispformula=~0` исключает конкурирующий компонент дисперсии.
`numFactor(time)` означает координату, созданную
[`glmmTMB::numFactor()`](https://rdrr.io/pkg/glmmTMB/man/numFactor.html),
а не обычный numeric-столбец. `nlme` использует индекс визита для
дискретной корреляции и `varIdent` для неодинаковых дисперсий; классов
Toeplitz и ante-dependence в нём нет.

## Сочетание G и R

[`nlme::lme`](https://rdrr.io/pkg/nlme/man/lme.html) позволяет сочетать
компоненты, например
`lme(y ~ time, random = ~1|id, correlation = corAR1(~index|id))`. Тогда
Var(yᵢ)=ZᵢGZᵢᵀ+Rᵢ. В lmmlab реализация G+R-комбинаций предусмотрена для
`nlme`; не следует считать, что выбор R-структуры в другом движке задаёт
ту же смешанную модель. Случайный интерсепт при независимых остатках
порождает маргинальную CS-ковариацию, но случайный интерсепт вместе с
AR1-остатками не эквивалентен ни одной из этих частей по отдельности.

## Литература

- Pinheiro JC, Bates DM (2000). *Mixed-Effects Models in S and S-PLUS*.
  Springer.
- Verbeke G, Molenberghs G (2000). *Linear Mixed Models for Longitudinal
  Data*. Springer.
- Gabriel KR (1962). Ante-dependence models and the analysis of serial
  experiments. *Biometrika*, 49, 243–262.
- Реестры движков пакета: `inst/registry/engines.csv`,
  `inst/registry/ranef_engines.csv`.
