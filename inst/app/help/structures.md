# Covariance structures. One entry per id of the registry; the formula and the number of parameters shown next to
# the text are the ones in the registry and are checked by the tests.

## cov:VC
title: Independent, equal variance (VC)
short: Every visit has the same variance, and the visits of one subject are uncorrelated.
formula: \operatorname{cov}(i,j)=\begin{cases}\sigma^2 & i=j\\ 0 & i\neq j\end{cases}
params: One parameter: the standard deviation σ.
npar: 1
use: It is the usual residual structure of a random-effects model, where the random effects already create the correlation within a subject. In a repeated-measures model with a visit factor it is a baseline that any other structure should beat.
watch: As the only structure of a repeated-measures model it ignores the correlation between visits, so the standard errors of within-subject contrasts come out too small.

The residuals of a subject behave like independent draws with one common variance. Any similarity between the visits of the same subject has to be carried by the mean model or by random effects.

## cov:DIAG_HET
title: Independent, variance per visit (DIAG_HET)
short: Each visit has its own variance, and the visits of one subject are uncorrelated.
formula: \operatorname{cov}(i,j)=\begin{cases}\sigma_i^2 & i=j\\ 0 & i\neq j\end{cases}
params: One standard deviation per visit: p parameters.
npar: p
use: When the spread clearly changes from visit to visit and you want to see whether that alone explains the data. It is rarely sufficient in longitudinal studies.
watch: Zero correlation between the visits of one subject is seldom realistic. Compare it with CSH and with the unstructured matrix.

Like VC, but the variance may differ between visits, for example when the outcome becomes more variable over time. The visits themselves remain unrelated.

## cov:CS
title: Compound symmetry (CS)
short: One variance and one correlation, the same for every pair of visits.
formula: \operatorname{cov}(i,j)=\begin{cases}\sigma^2 & i=j\\ \sigma^2\rho & i\neq j\end{cases}
params: Two parameters: σ and ρ.
npar: 2
use: Short series, or outcomes with a stable subject effect that does not fade over time. It is a simple benchmark for more flexible structures.
watch: A correlation that should fade with the distance in time is not represented, and the variance is assumed to be constant across visits.

Any two visits of a subject are correlated equally strongly, whether they are a week or a year apart. For a non-negative correlation this is the same marginal model as a random intercept with independent residuals.

## cov:CSH
title: Heterogeneous compound symmetry (CSH)
short: One correlation for all pairs of visits, but a separate standard deviation for each visit.
formula: \operatorname{cov}(i,j)=\begin{cases}\sigma_i^2 & i=j\\ \sigma_i\,\sigma_j\,\rho & i\neq j\end{cases}
params: One standard deviation per visit plus ρ: p + 1 parameters.
npar: p + 1
use: Trial data in which the variability grows or shrinks over time while the correlation between visits is similar for all pairs. It often fits well with few parameters.
watch: If the correlation visibly fades with the distance between visits, ARH1 or TOEPH will fit better.

It keeps the single-correlation assumption of CS and lets the spread differ by visit. That is a good compromise: it follows changing variance and still needs only p + 1 parameters.

## cov:AR1
title: First-order autoregressive (AR1)
short: The correlation falls geometrically with the number of visits between two measurements.
formula: \operatorname{cov}(i,j)=\sigma^2\,\rho^{\,|i-j|}
params: Two parameters: σ and ρ.
npar: 2
use: Equally spaced visits where measurements closer in time are more alike. It has few parameters and a clear interpretation.
watch: The rate of decay is fixed by a single number, and unequal intervals are treated as equal. For irregular times use the exponential spatial structure (SP_EXP).

Neighbouring visits correlate with ρ, visits two steps apart with ρ², and so on, with a constant variance. The steps are counted in visit numbers, so the visits should be roughly equally spaced.

## cov:ARH1
title: Heterogeneous first-order autoregressive (ARH1)
short: AR1 correlation decay with a separate standard deviation for each visit.
formula: \operatorname{cov}(i,j)=\sigma_i\,\sigma_j\,\rho^{\,|i-j|}
params: One standard deviation per visit plus ρ: p + 1 parameters.
npar: p + 1
use: Equally spaced visits with both a fading correlation and a changing variance, which is common in trials.
watch: The same equal-spacing assumption as AR1. If the decay does not follow a single rate, TOEPH or ANTE1H are more flexible.

The correlation follows the autoregressive pattern of AR1, while each visit may have its own spread. It is AR1 for the correlation and CSH for the variances.

## cov:TOEP
title: Toeplitz (TOEP)
short: A separate correlation for every lag (distance in visits), with one common variance.
formula: \operatorname{cov}(i,j)=\sigma^2\,\rho_{|i-j|},\quad \rho_0=1
params: σ and one correlation for each lag: p parameters.
npar: p
use: Equally spaced visits where the correlation by lag has an irregular shape and the variance is stable.
watch: It needs p − 1 correlations, which are noisy with few subjects, and the fitted matrix must stay valid, which can stop the optimiser.

All pairs of visits that are k steps apart share one correlation ρₖ, with no assumption about how ρₖ changes with k. It contains CS and AR1 as special cases and is far less demanding than the unstructured matrix.

## cov:TOEPH
title: Heterogeneous Toeplitz (TOEPH)
short: A separate correlation for every lag, and a separate standard deviation for every visit.
formula: \operatorname{cov}(i,j)=\sigma_i\,\sigma_j\,\rho_{|i-j|},\quad \rho_0=1
params: p standard deviations and p − 1 lag correlations: 2p − 1 parameters.
npar: 2 * p - 1
use: When both the variance and the correlation pattern by lag are irregular but the unstructured matrix has too many parameters.
watch: At four visits it has 7 parameters against 10 for the unstructured matrix, so the saving is small for short series.

It relaxes the common-variance assumption of TOEP. For a few visits it is close to the unstructured matrix in flexibility.

## cov:ARMA11
title: Autoregressive moving average (ARMA11)
short: The correlation drops from lag 1 and then decays geometrically, using three parameters.
formula: \rho(1)=\frac{(1+\phi\theta)(\phi+\theta)}{1+2\phi\theta+\theta^2},\quad \rho(k)=\phi^{\,k-1}\rho(1),\quad \operatorname{cov}=\sigma^2\rho
params: Three parameters: σ, φ and θ.
npar: 3
use: Equally spaced visits where the correlation at lag 1 is clearly lower than an AR1 curve through the later lags would suggest.
watch: φ and θ are only weakly identified in small samples, so the estimates can land on the boundary.

It combines an autoregressive and a moving-average part. The first-lag correlation depends on both, and later lags shrink by the factor φ at each step, so a quick initial drop followed by a slow decay can be described, which AR1 cannot do.

## cov:ANTE1
title: First-order ante-dependence (ANTE1)
short: Each correlation between adjacent visits is free; the other correlations are products of them.
formula: \operatorname{cov}(i,j)=\sigma^2\,\rho_i\,\rho_{i+1}\cdots\rho_{j-1}\quad (i<j)
params: σ and the p − 1 correlations of adjacent visits: p parameters.
npar: p
use: Visits where the relation between neighbours changes along the schedule, for example when the gap between the last two visits is much longer than the others.
watch: It depends on the order of the visits and can be unstable on sparse data. It is more flexible than AR1 and has more parameters.

The correlation between visits i and j is the product of the adjacent correlations between them, so information from earlier visits reaches a later visit only through the visit just before. This needs p − 1 correlations instead of the p(p − 1)/2 of the unstructured matrix.

## cov:ANTE1H
title: Heterogeneous first-order ante-dependence (ANTE1H)
short: ANTE1 with a separate standard deviation for each visit.
formula: \operatorname{cov}(i,j)=\sigma_i\,\sigma_j\,\rho_i\,\rho_{i+1}\cdots\rho_{j-1}\quad (i<j)
params: p standard deviations and p − 1 adjacent correlations: 2p − 1 parameters.
npar: 2 * p - 1
use: As ANTE1 when the variance also changes across the visits. A good alternative to the unstructured matrix with longer schedules.
watch: The number of parameters is the same as for TOEPH. With few subjects it may not converge.

The adjacent correlations are free and the variance is free at every visit. Among the structured choices it is the most flexible one that still has only 2p − 1 parameters.

## cov:UN
title: Unstructured (UN)
short: Every variance and every covariance is estimated freely.
formula: \operatorname{cov}(i,j)=\sigma_{ij},\quad \text{any positive definite matrix}
params: p(p + 1)/2 parameters: 10 for four visits, 28 for seven.
npar: p * (p + 1) / 2
use: Up to about five or six visits and enough subjects. It makes the fewest assumptions and is the usual choice for the main analysis of a trial with few visits.
watch: The number of parameters grows quickly. With sparse data the fit may fail to converge or sit on the boundary, and a structured alternative then gives more stable inference.

No assumption about the pattern of the variances or the correlations is made. It describes the covariance of the visits as well as any structure can, at the price of the largest number of parameters.

## cov:SP_EXP
title: Exponential spatial (SP_EXP)
short: The correlation decays exponentially with the actual time between two measurements.
formula: \operatorname{cov}=\sigma^2\exp\!\left(-\frac{d}{r}\right),\quad d=\text{time difference},\; r=\text{range}
params: Two parameters: σ and the range.
npar: 2
use: Irregular visit times or continuous time. It is the first structure to try for such data, and it is the continuous-time counterpart of AR1.
watch: There is no nugget: independent measurement noise is not separated from the correlated part, so the correlation approaches 1 for very close measurements. The range is in the unit of your time variable.

It works with real time differences d instead of visit numbers, so unequal intervals are handled properly. The correlation is about 0.37 when the distance equals the range.

## cov:SP_GAU
title: Gaussian spatial (SP_GAU)
short: The correlation stays high for short distances and then falls quickly.
formula: \operatorname{cov}=\sigma^2\exp\!\left(-\frac{d^2}{r^2}\right)
params: Two parameters: σ and the range.
npar: 2
use: Very smooth processes, where measurements close in time are almost equal.
watch: It is often too smooth for biological measurements, and the fit can be numerically delicate. Compare it with SP_EXP.

The correlation curve is flat near zero distance and then drops. This describes a process that changes gradually and has no rough, short-range variation.

## cov:SP_SPH
title: Spherical spatial (SP_SPH)
short: The correlation falls to exactly zero at the range and stays zero beyond it.
formula: \operatorname{cov}=\begin{cases}\sigma^2\left(1-\tfrac{3}{2}u+\tfrac{1}{2}u^3\right) & u=d/r<1\\ 0 & \text{otherwise}\end{cases}
params: Two parameters: σ and the range.
npar: 2
use: When measurements farther apart than a time window can be treated as unrelated.
watch: The range is the distance at which the correlation reaches zero. It is not estimated well when most pairs of measurements are closer than the range.

Unlike the exponential structure, the correlation vanishes completely at a finite distance. This makes the matrix sparse for long series and gives the range a direct meaning.

## cov:SP_LIN
title: Linear spatial (SP_LIN)
short: The correlation falls linearly from 1 at distance zero to 0 at the range.
formula: \operatorname{cov}=\sigma^2\max\!\left(0,\;1-\frac{d}{r}\right)
params: Two parameters: σ and the range.
npar: 2
use: A simple alternative to the spherical structure when the correlation decreases steadily to zero.
watch: The same limits as for SP_SPH. On a few distinct times it can be nearly indistinguishable from the exponential structure.

The correlation declines along a straight line and is zero beyond the range. It is the simplest curve that reaches zero.

## ranef:RI
title: Random intercept (RI)
short: Each subject has its own overall level, and everything else is shared.
formula: y_{ij}=\mu+b_i+\varepsilon_{ij},\quad b_i\sim N(0,\tau^2)
params: One parameter: the standard deviation τ of the intercepts (the residual standard deviation σ is estimated in addition).
npar: 1
use: Subjects differ in level but follow similar trajectories. A first model for continuous time.
watch: If subjects also differ in their rate of change, the uncertainty of the time effect is understated. Add a random slope then.

Subjects differ by a constant shift from the population curve. With independent residuals, the correlation between any two visits of a subject is the same, τ² / (τ² + σ²), which is compound symmetry.

## ranef:RI_SLOPE_DIAG
title: Random intercept and slope, uncorrelated (RI_SLOPE_DIAG)
short: Subjects differ in level and in rate of change, and the two are assumed to be unrelated.
formula: y_{ij}=\mu+b_{0i}+b_{1i}\,t_{ij}+\varepsilon_{ij},\quad \operatorname{cov}(b_0,b_1)=0
params: Two parameters: the standard deviations of the intercept and of the slope.
npar: 2
use: When time has a natural origin, such as baseline = 0, and there is no reason to expect level and slope to be related.
watch: The assumption of zero correlation depends on where time is zero. Measured from another origin, it is a different model. The correlated version does not have this problem.

Each subject has an own intercept and an own slope in time, with separate variances. The variance of the outcome then grows with time like τ₀² + τ₁² · t².

## ranef:RI_SLOPE_UN
title: Random intercept and slope, correlated (RI_SLOPE_UN)
short: Level and rate of change vary between subjects and may be related.
formula: G=\begin{pmatrix}\tau_0^2 & \tau_{01}\\ \tau_{01} & \tau_1^2\end{pmatrix}
params: Three parameters: two standard deviations and their correlation.
npar: 3
use: The standard choice when trajectories differ in level and in slope and there are enough subjects with several measurements each.
watch: With few subjects or few measurements per subject the correlation often lands on −1 or +1, which makes the fit singular. Then the simpler model is the better choice.

It adds the correlation between intercept and slope: subjects who start higher may improve faster or slower. The fit does not change when time is shifted or rescaled, which makes it the safer default for random-slope models.

## space:marginal
title: Marginal model (residual structure)
short: The correlation between the visits of a subject is modelled directly, without random effects.
use: Trials with a visit factor, where the covariance of the visits is the object of the analysis. Spatial structures cover numeric time.
watch: Only for Gaussian responses. Index-based structures need a visit factor, spatial structures need a numeric time.

The covariance matrix of the residuals across the visits is chosen from the list of structures (UN, CS, AR1, and so on). The mean model gives population-average effects, which is what a trial usually reports.

## space:ranef
title: Random-effects model
short: Subjects get their own intercepts (and slopes); the residuals are independent.
use: Continuous time and subject-specific trajectories. It is the only space for non-Gaussian responses.
watch: Random slopes need a numeric time and enough measurements per subject.

The correlation within a subject is produced by random effects. The coefficients of the mean model have a subject-specific interpretation for non-Gaussian responses and a population-average one for Gaussian responses.

## space:mixed
title: Random effects plus a residual structure
short: Random effects together with a correlated residual structure, for example RI with AR1.
use: When random effects alone do not remove the serial correlation, which shows in the autocorrelation of the residuals.
watch: Both parts compete for the same correlation and the model is easily over-parameterised. It is only for Gaussian responses and not every combination can be fitted.

The covariance of a subject is built from the random effects (G side) and from a structure for the residuals (R side). A random intercept with AR1 residuals is the typical example.
