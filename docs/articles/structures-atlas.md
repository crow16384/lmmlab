# Atlas of G- and R-side covariance structures

## Purpose and notation

For repeated observations on subject *i*, write **yᵢ = Xᵢβ + Zᵢbᵢ +
εᵢ**, where *bᵢ* ~ N(0,G), εᵢ ~ N(0,Rᵢ), and Var(yᵢ)=ZᵢGZᵢᵀ+Rᵢ. **G** is
the random-effects (between-subject) covariance; **R** is the residual
(within-subject) covariance. A marginal model specifies R directly and
has no G terms; an lme4-style mixed model specifies G and ordinarily
takes R=σ²I. See the [structure atlas in the
app](https://crow16384.github.io/lmmlab/articles/spatial-structures.html)
for worked examples.

## G-side structures: random effects

| Structure | Model definition | [`nlme::lme`](https://rdrr.io/pkg/nlme/man/lme.html) | [`lme4::lmer`](https://rdrr.io/pkg/lme4/man/lmer.html) / `glmer` | `glmmTMB` | `mmrm` |
|----|----|----|----|----|----|
| RI | bᵢ₀ ~ N(0,τ₀²) | `random = ~ 1 | id` | `(1 | id)` | `(1 | id)` | Not available (no random effects) |
| RI_SLOPE_UN | (b₀,b₁)ᵀ ~ N(0,G), unrestricted 2×2 G | `random = ~ time | id` | `(time | id)` | `(time | id)` | Not available |
| RI_SLOPE_DIAG | G=diag(τ₀²,τ₁²) | `random = list(id = pdDiag(~ time))` | `(1 + time || id)` (numeric time) | `diag(1 + time | id)` | Not available |

These are representative R formulas; lmmlab generates engine-specific
terms and data preparation. Random-effect syntax denotes G; it does not
by itself add serially correlated residuals. In `lme4`, `||` separates
numeric random-effect columns and imposes zero covariance. `nlme`
supports richer positive-definite parameterizations via `pdDiag`,
`pdSymm`, and related classes.

## R-side structures: residual covariance

Here **p** is the number of visits, *i,j* index visits within subject,
*d* is actual time distance. The formula column describes the target
covariance/correlation; engine syntax is given below.

| lmmlab ID | Covariance pattern | `mmrm` term | `nlme::gls/lme` | `glmmTMB` | `lme4` |
|----|----|----|----|----|----|
| VC | σ²I | — | `gls()` (default) | `homdiag(0 + visit | id)` | Not available |
| DIAG_HET | diag(σ₁²,…,σₚ²) | — | `weights=varIdent(~1|visit)` | `diag(0 + visit | id)` | Not available |
| CS | common variance, common off-diagonal correlation | `cs(visit|id)` | `corCompSymm(~index|id)` | `homcs(0 + visit | id)` | Not available |
| CSH | visit-specific variances, common correlation | `csh(visit|id)` | `corCompSymm(~index|id)` + `varIdent(~1|visit)` | `cs(0 + visit | id)` | Not available |
| AR1 | σ²ρ^ | i−j |  | `ar1(visit|id)` | `corAR1(~index|id)` |
| ARH1 | σᵢσⱼρ^ | i−j |  | `ar1h(visit|id)` | `corAR1` + `varIdent` |
| TOEP | σ²ρ\_ | i−j |  | `toep(visit|id)` | Not available |
| TOEPH | σᵢσⱼρ\_ | i−j |  | `toeph(visit|id)` | Not available |
| ANTE1 / ANTE1H | Free adjacent correlations; H variant also has visit-specific variances | `ad(visit|id)` / `adh(visit|id)` | Not available | Not available | Not available |
| UN | Unstructured positive-definite p×p covariance | `us(visit|id)` | `corSymm(~index|id)` + `varIdent(~1|visit)` | `us(0 + visit | id)` | Not available |
| ARMA11 | ARMA(1,1) correlation | Not available | `corARMA(~index|id,p=1,q=1)` | Not available | Not available |
| SP_EXP | σ² exp(−d/r) | `sp_exp(time|id)` | `corExp(~time|id)` | `exp(0 + numFactor(time) | id)` | Not available |
| SP_GAU | σ² exp(−(d/r)²) | `sp_gau(time|id)` | `corGaus(~time|id)` | `gau(0 + numFactor(time) | id)` | Not available |
| SP_SPH / SP_LIN | Spherical / linear correlation, finite range | Not available | `corSpher` / `corLin` | Not available | Not available |

**Important:** syntax availability is not the same as adapter support.
lmmlab implements the registry combinations; unsupported cells are not
generated. `mmrm` is marginal and has no G-side effects. `lme4` has
G-side terms but no native R-side covariance. In `glmmTMB`, structured
covariance terms are encoded as special random-effect terms;
`dispformula=~0` is used in the registered marginal-structure emulations
to avoid adding a competing dispersion component. `numFactor(time)`
means a
[`glmmTMB::numFactor()`](https://rdrr.io/pkg/glmmTMB/man/numFactor.html)
coordinate, not an ordinary numeric column. `nlme` uses visit indices
for discrete correlation and `varIdent` for heteroscedasticity; Toeplitz
and ante-dependence classes are absent.

## Mixed G + R

[`nlme::lme`](https://rdrr.io/pkg/nlme/man/lme.html) can combine
components, for example
`lme(y ~ time, random = ~1|id, correlation = corAR1(~index|id))`. This
gives Var(yᵢ)=ZᵢGZᵢᵀ+Rᵢ. In lmmlab, G+R combinations are implemented for
`nlme`; do not assume that choosing an R structure in another engine
creates the same mixed model. A random intercept plus independent
residuals induces compound-symmetric marginal covariance, but a random
intercept plus AR1 residuals is not equivalent to either component
alone.

## References

- Pinheiro JC, Bates DM (2000). *Mixed-Effects Models in S and S-PLUS*.
  Springer.
- Verbeke G, Molenberghs G (2000). *Linear Mixed Models for Longitudinal
  Data*. Springer.
- Gabriel KR (1962). Ante-dependence models and the analysis of serial
  experiments. *Biometrika*, 49, 243–262.
- Package engine registries: `inst/registry/engines.csv`,
  `inst/registry/ranef_engines.csv`.
