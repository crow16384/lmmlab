# Atlas of diagnostics

Every diagnostic plot of the package has a page in this atlas: what the
plot checks, how to read it, what it cannot tell you, and examples. The
examples are simulated studies, each with one flaw that is known because
it was put there. The data have fixed seeds, the models are fitted by
the package, and the plots are the ones that
[`lmm_plot()`](../reference/lmm_plot.md) draws on a
[`lmm_diagnose()`](../reference/lmm_diagnose.md) result. Each flaw is
shown next to a healthy example, with the numbers behind it. The same
pages are in the application, in the tab *Atlas of diagnostics*
([`lmm_run()`](../reference/lmm_app.md)), where a plot of a model that
you fitted links to its page.

Read a diagnostic plot as a question, not as a verdict. Small departures
are normal, and a plot that looks good can hide a problem that another
plot shows; the pages say which plots cannot see which flaw.

## Residuals

### Residuals against fitted values

*Plot id:* `resid_fitted`.

**What it checks.** Whether the mean model describes the data, and
whether the spread of the residuals is the same at every level of the
fitted values.

**How to read it.** Every point is one observation. The horizontal axis
is the value the model predicts, the vertical axis is the residual, the
observed value minus that prediction. The left panel (marginal) uses the
fixed effects only, so it shows everything the mean model leaves
unexplained, including the differences between subjects. The right
panel, present when the model has random effects, also subtracts the
predicted random effects of the subject (conditional) and shows what is
left within subjects. The orange curve is a smooth trend through the
points. In a healthy plot the points form an even band around zero, the
orange curve stays flat near the zero line, and the band is equally wide
on the left and on the right.

**What it cannot tell you.** It says nothing about the correlation
between the visits of one subject, because residuals of the same subject
are correlated in a correct model too; the covariance plots check that.
When the fitted values take only a few distinct values, as they do in a
model with a visit factor and one or two groups, the points fall into
vertical strips and a trend is hard to see; the plot of the residuals by
visit is then clearer.

------------------------------------------------------------------------

#### Healthy: nothing to see

![](diagnostics-atlas_files/figure-html/resid-fitted-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* Adding the square of the fitted values to the
residuals gives p = 0.5421 (a small p-value means that the residuals
bend).

**What you see.** The points form an even band around zero and the
orange curve follows the zero line in both panels. A few points lie two
or three units from the middle of the band, which is expected with a few
hundred observations. The right panel is narrower than the left one
because the random intercepts have been taken out.

**Likely cause.** The mean model fits and the variance does not change
with the level of the response.

**What to try.** Nothing. Continue with the other plots; this one has no
complaint.

------------------------------------------------------------------------

#### The orange curve bends

![](diagnostics-atlas_files/figure-html/resid-fitted-curve-1.png)

*Simulated study:* The true trend bends; fitted with a straight line in
time.

*In this example.* Adding the square of the fitted values to the
residuals gives p below 0.0001 (a small p-value means that the residuals
bend).

**What you see.** The orange curve is an arch or a bowl instead of a
flat line: the residuals are positive over one stretch of fitted values
and negative over the rest. Here it is an arch, positive in the middle
of the range and negative at both ends. The bend shows in both panels,
and the points follow it.

**Likely cause.** The mean model is too simple. Here the true trend
flattens with time while the model draws a straight line. The same
picture appears when a covariate acts in a non-linear way, or when an
interaction, for example of group and time, is missing.

**What to try.** Add curvature, for example the square of time, or a
spline; or use time as a visit factor so that the mean at each visit is
free. Then draw the plot again. If the bend belongs to one group only,
add the interaction of group and time.

------------------------------------------------------------------------

#### The band opens up

![](diagnostics-atlas_files/figure-html/resid-fitted-fan-1.png)

*Simulated study:* The residual spread grows from visit to visit; fitted
with one common variance (compound symmetry).

*In this example.* The spread of the standardised residuals at the last
visit is 4.9 times that at the first (1 means equal spread).

**What you see.** The points lie in vertical strips, one for each
combination of visit and group. The strips on the right are far longer
than those on the left: the spread of the residuals grows with the
fitted value. The orange curve may stay flat because the mean is right.

**Likely cause.** The variance is not the same at every visit, while the
model assumes one common variance. The estimates of the means are still
reasonable, but their standard errors are not.

**What to try.** Choose a covariance structure with one variance per
visit (CSH, ARH1, TOEPH, ANTE1H, DIAG_HET or UN) and compare it by the
information criteria. If the spread grows with the size of the response
itself, a log transformation or a different family may serve better.

------------------------------------------------------------------------

#### One point stands apart

![](diagnostics-atlas_files/figure-html/resid-fitted-outlier-1.png)

*Simulated study:* One recorded value is far too high (a recording
error); fitted as if all values were reliable.

*In this example.* The largest decorrelated residual is 4.3 standard
deviations from zero (subject S007).

**What you see.** One point lies far outside the band while the others
look healthy; the orange curve hardly moves.

**Likely cause.** A single recording error or a genuinely extreme
measurement. A linear mixed model gives every observation the same
weight, so one such point can inflate the variance estimate.

**What to try.** Look the record up and check it against the source.
Remove it only if it is an error. If it is genuine, fit the model with
and without it and compare the estimates; the influence analysis in
lmm_diagnose() does this for whole subjects.

### Normal QQ plot of the decorrelated residuals

*Plot id:* `qq`.

**What it checks.** Whether the residuals follow a normal distribution
once the correlation between the visits of a subject has been removed.

**How to read it.** Residuals of one subject are correlated, so a QQ
plot of the raw residuals would not mean much. lmmlab multiplies the
residuals of each subject by the inverse of the Cholesky factor of the
model covariance matrix of that subject. If the mean model and the
covariance model are right, the results are independent standard normal
values. Each point compares one of these values with the value a
standard normal distribution would give at the same rank. The orange
line is the line of equality. Points on the line mean a good fit. A
different slope means that the variance is estimated too small (steeper)
or too large (flatter), a bend means skewness, and points that leave the
line at both ends mean heavy tails.

**What it cannot tell you.** It cannot tell which part of the model is
wrong, because a wrong mean, a wrong covariance structure and non-normal
data all bend the plot. With fewer than about a hundred values the ends
of the line wander even for perfect data, so read the ends with some
tolerance.

------------------------------------------------------------------------

#### Healthy: points on the line

![](diagnostics-atlas_files/figure-html/qq-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* Skewness of the decorrelated residuals: 0.04 (0 for a
symmetric distribution). Excess kurtosis of the decorrelated residuals:
-0.32 (0 for a normal distribution; positive values mean heavier tails).

**What you see.** The points follow the orange line from the lowest to
the highest. The last few points at each end may drift away a little.

**Likely cause.** Mean model, covariance model and normality are
consistent with the data.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Tails leave the line at both ends

![](diagnostics-atlas_files/figure-html/qq-heavy-1.png)

*Simulated study:* Residuals with heavy tails (t distribution, 3 degrees
of freedom); fitted as if normal.

*In this example.* Excess kurtosis of the decorrelated residuals: 4.90
(0 for a normal distribution; positive values mean heavier tails).

**What you see.** The points follow the line in the middle, but the
lowest ones fall below it and the highest ones rise above it, giving a
flat S. More values are extreme than a normal distribution would
produce.

**Likely cause.** The residuals have heavier tails than a normal
distribution: measurement errors that now and then are large, a mixture
of two kinds of subjects, or several outliers.

**What to try.** Look at the extreme points in the plot of the residuals
against the fitted values and check them against the source. The
fixed-effect estimates are usually robust to this, but standard errors
and p-values rest on the tails, so compare the estimates with and
without the extreme observations. lmmlab does not fit models with
t-distributed errors.

------------------------------------------------------------------------

#### A one-sided bend

![](diagnostics-atlas_files/figure-html/qq-skew-1.png)

*Simulated study:* Right-skewed residuals (log-normal); fitted as if
normal.

*In this example.* Skewness of the decorrelated residuals: 2.14 (0 for a
symmetric distribution).

**What you see.** The points form a bow: both ends bend away from the
line in the same direction. Here the upper end rises far above the line,
while the lower end lies on the line or just above it.

**Likely cause.** The distribution is skewed, which is typical for
concentrations, durations and costs. The residuals pile up at the low
end and trail off to the right.

**What to try.** Analyse the logarithm of the response, so that effects
become ratios, or use a family with a log link and a variance that grows
with the mean (Gamma) in a generalized model. Draw the plot again after
the change.

------------------------------------------------------------------------

#### A single point far from the line

![](diagnostics-atlas_files/figure-html/qq-outlier-1.png)

*Simulated study:* One recorded value is far too high (a recording
error); fitted as if all values were reliable.

*In this example.* The largest decorrelated residual is 4.3 standard
deviations from zero (subject S007).

**What you see.** Almost all points lie on the line, and one point at an
end lies far away from it.

**Likely cause.** One recording error or one extreme value. A
decorrelated residual beyond four standard deviations is rare in normal
data of this size.

**What to try.** Check the record against the source; refit without it
if it is an error, and compare.

### Distribution of the decorrelated residuals

*Plot id:* `hist`.

**What it checks.** The same question as the QQ plot, shown as a
histogram: whether the decorrelated residuals follow a standard normal
distribution.

**How to read it.** The bars are the histogram of the decorrelated
residuals and the orange curve is the standard normal density. In a
healthy plot the bars follow the curve: a single symmetric peak at zero
with a spread of one. Look at the symmetry, the height of the peak and
the length of the tails.

**What it cannot tell you.** The tails are where the trouble is, and a
histogram hides them: a few extreme values are bars too small to see.
Use the QQ plot for the tails. With fewer than about a hundred residuals
the shape of the bars changes with the number of bins and says little.

------------------------------------------------------------------------

#### Healthy: bars follow the curve

![](diagnostics-atlas_files/figure-html/hist-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* Skewness of the decorrelated residuals: 0.04 (0 for a
symmetric distribution). Excess kurtosis of the decorrelated residuals:
-0.32 (0 for a normal distribution; positive values mean heavier tails).

**What you see.** One peak at zero, symmetric, with bars that follow the
orange curve apart from the usual irregularities of a histogram.

**Likely cause.** The residuals are consistent with a normal
distribution of variance one.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Lopsided

![](diagnostics-atlas_files/figure-html/hist-skew-1.png)

*Simulated study:* Right-skewed residuals (log-normal); fitted as if
normal.

*In this example.* Skewness of the decorrelated residuals: 2.14 (0 for a
symmetric distribution).

**What you see.** The peak sits to the left of zero and the bars trail
off into a long right tail, while the orange curve is symmetric.

**Likely cause.** A skewed response. Residuals of skewed data have the
same shape.

**What to try.** Analyse the logarithm of the response, or use a family
with a log link and a variance that grows with the mean in a generalized
model.

------------------------------------------------------------------------

#### Tall peak, long thin tails

![](diagnostics-atlas_files/figure-html/hist-heavy-1.png)

*Simulated study:* Residuals with heavy tails (t distribution, 3 degrees
of freedom); fitted as if normal.

*In this example.* Excess kurtosis of the decorrelated residuals: 4.90
(0 for a normal distribution; positive values mean heavier tails).

**What you see.** The bars are higher than the curve at the centre and
the tails extend further than the curve does, although the bars there
are too small to count.

**Likely cause.** Heavy-tailed residuals, so many values are small and a
few are very large.

**What to try.** Confirm the tails in the QQ plot, check the extreme
records, and compare the estimates with and without them.

### Standardised residuals by visit

*Plot id:* `resid_visit`.

**What it checks.** Whether the mean and the spread of the residuals are
the same at every visit, as the model assumes.

**How to read it.** Each residual is the marginal residual divided by
the model standard deviation of its observation, so with a correct
variance model the spread is one at every visit. Every point is one
observation. The box holds the middle half of the points and its line is
the median; the diamond is the mean of the visit. In a healthy plot the
boxes have about the same height, the medians and the diamonds lie on
zero, and no visit has a swarm of points far from the rest.

**What it cannot tell you.** The plot looks at one visit at a time. It
does not show the correlation between visits, so boxes of equal height
do not prove that the covariance model is right; use the covariance
plots for that.

------------------------------------------------------------------------

#### Healthy: equal boxes on zero

![](diagnostics-atlas_files/figure-html/resid-visit-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* The spread of the standardised residuals at the last
visit is 1.3 times that at the first (1 means equal spread). The mean
standardised residual at the visit with the largest mean is 0.12 (0 for
a correct mean).

**What you see.** The boxes have about the same height, the diamonds sit
near zero and the points spread evenly. Differences of 20 or 30 per cent
in the spread can occur with sixty subjects without any cause.

**Likely cause.** Mean and variance are the same at all visits, as the
model says.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Boxes grow from visit to visit

![](diagnostics-atlas_files/figure-html/resid-visit-het-1.png)

*Simulated study:* The residual spread grows from visit to visit; fitted
with one common variance (compound symmetry).

*In this example.* The spread of the standardised residuals at the last
visit is 4.9 times that at the first (1 means equal spread).

**What you see.** The boxes grow steadily from the first visit to the
last, and the points at the right form a much wider cloud. The diamonds
stay near zero, so the means are right and the spread is not. The first
visit is the narrowest of all.

**Likely cause.** The variance differs between visits, while the
compound-symmetry model used here gives every visit the same variance.

**What to try.** Choose a covariance structure with one variance per
visit (CSH, ARH1, TOEPH, ANTE1H, DIAG_HET or UN) and draw the plot
again. After the change the standardised boxes should have the same
height.

------------------------------------------------------------------------

#### The spread widens with time

![](diagnostics-atlas_files/figure-html/resid-visit-slope-1.png)

*Simulated study:* Subjects differ in their slopes; fitted with a random
intercept only.

*In this example.* The spread of the standardised residuals at the last
visit is 2.1 times that at the first (1 means equal spread).

**What you see.** The boxes grow with time, though less abruptly than in
the previous case, and the points at the last visits spread widely. The
diamonds stay near zero.

**Likely cause.** Subjects differ in the slope of their trends. A model
with a random intercept only gives every visit the same variance, but in
the data the differences between subjects grow with time.

**What to try.** Add a random slope (RI_SLOPE_DIAG or RI_SLOPE_UN), or
use a covariance structure with variances that change over the visits.
Compare the candidates by the information criteria.

------------------------------------------------------------------------

#### The diamonds are off the line

![](diagnostics-atlas_files/figure-html/resid-visit-shift-1.png)

*Simulated study:* The true trend bends; fitted with a straight line in
time.

*In this example.* The mean standardised residual at the visit with the
largest mean is -0.54 (0 for a correct mean).

**What you see.** The diamonds, and often the medians, are off zero in a
smooth pattern: below zero at some visits and above it at others. Here
they are negative at both ends of the time axis and positive in the
middle.

**Likely cause.** The mean model misses a pattern in time: the true
trend bends, and a straight line leaves positive residuals at some
visits and negative ones at others.

**What to try.** Add curvature or use time as a visit factor, as in the
plot of the residuals against the fitted values.

### Observed against fitted

*Plot id:* `obs_pred`.

**What it checks.** Whether the population-level predictions follow the
observed values over the whole range, or are systematically too high or
too low somewhere.

**How to read it.** The horizontal axis is the fitted value from the
fixed effects alone, with the random effects at zero, and the vertical
axis is the observed value. The orange line is the line of equality,
where observed equals fitted. With a correct mean model the points
scatter evenly around the line over the whole range. The width of the
scatter is not a measure of the error of the model: it contains the
differences between subjects and the residual variation.

**What it cannot tell you.** A wide cloud around the line is normal for
data with large differences between subjects, and a tight cloud proves
nothing about the covariance model. When the fitted values take only a
few distinct values, for example one mean per visit and group, the
points stand in vertical columns; the plot of the residuals by visit is
then easier to read.

------------------------------------------------------------------------

#### Healthy: an even cloud around the line

![](diagnostics-atlas_files/figure-html/obs-pred-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* Adding the square of the fitted values to the
residuals gives p = 0.5421 (a small p-value means that the residuals
bend).

**What you see.** The points scatter evenly around the orange line from
the lowest fitted value to the highest, with a similar width everywhere.

**Likely cause.** The mean model fits.

**What to try.** Nothing.

------------------------------------------------------------------------

#### The cloud bends away from the line

![](diagnostics-atlas_files/figure-html/obs-pred-curve-1.png)

*Simulated study:* The true trend bends; fitted with a straight line in
time.

*In this example.* Adding the square of the fitted values to the
residuals gives p below 0.0001 (a small p-value means that the residuals
bend).

**What you see.** The points lie above the line at one stretch of the
fitted range and below it at another, so the centre of the cloud follows
a curve, not the line.

**Likely cause.** The mean model is too simple and misses a bend in the
trend.

**What to try.** Add curvature or a spline, or use time as a visit
factor. The plot of the residuals against the fitted values shows the
same bend more clearly, because it removes the slope.

------------------------------------------------------------------------

#### The cloud widens to the right

![](diagnostics-atlas_files/figure-html/obs-pred-wedge-1.png)

*Simulated study:* The residual spread grows from visit to visit; fitted
with one common variance (compound symmetry).

*In this example.* The spread of the standardised residuals at the last
visit is 4.9 times that at the first (1 means equal spread).

**What you see.** The points are tight around the line on the left and
spread much further on the right.

**Likely cause.** The variance grows with the visit, or with the level
of the response, while the model assumes one common variance.

**What to try.** Choose a covariance structure with one variance per
visit, or transform the response, and compare the plot of the residuals
by visit.

## Covariance and correlation

### Semivariogram of the marginal residuals

*Plot id:* `variogram`.

**What it checks.** Whether the way the model lets the correlation fade
with the time between two observations of a subject agrees with the
data.

**How to read it.** For every pair of observations of one subject the
plot takes half the squared difference of their marginal residuals and
averages it over all pairs with the same time lag. These are the points,
and their size shows how many pairs stand behind them. The orange line
is the same quantity computed from the model’s covariance matrices over
exactly the same pairs. Semivariance is half the variance of the
difference, so with equal variances it equals the variance times one
minus the correlation at that lag. A line that rises with the lag
therefore means that observations further apart are less correlated, a
flat line means that the correlation does not depend on the distance
(compound symmetry), and the height at which the line levels off is the
variance. A healthy plot has the points on the line, with the tiny
points at the longest lags allowed to wander.

**What it cannot tell you.** Only differences within a subject enter, so
anything shared by all visits of a subject cancels: a random intercept
does not show in this plot, and the plot cannot tell you whether the
level of the variance is right. The points at the longest lags rest on
few pairs and are the least reliable; judge the fit by the large points.
The plot also does not separate a wrong correlation from a wrong mean,
because the residuals contain both.

------------------------------------------------------------------------

#### Healthy: points on the line

![](diagnostics-atlas_files/figure-html/variogram-healthy-1.png)

*Simulated study:* Correlation that fades with the distance between
visits (AR1); fitted with an AR1 structure.

*In this example.* At the shortest lag the empirical semivariance is 1.0
times the model value (1 means agreement). At the longest lag the
empirical semivariance is 1.0 times the model value (1 means agreement).

**What you see.** The large points at the short lags lie on the orange
line, and the line rises and levels off as the points do. The points at
the longest lags may scatter a little around it.

**Likely cause.** The correlation structure of the model describes how
observations of a subject fade apart in time.

**What to try.** Nothing.

------------------------------------------------------------------------

#### The line is flat while the points climb

![](diagnostics-atlas_files/figure-html/variogram-flat_model-1.png)

*Simulated study:* Correlation that fades with the distance between
visits; fitted with one common correlation (compound symmetry).

*In this example.* At the shortest lag the empirical semivariance is 0.5
times the model value (1 means agreement). At the longest lag the
empirical semivariance is 1.9 times the model value (1 means agreement).

**What you see.** The orange line is a horizontal line, but the points
rise with the lag: observations close in time differ little, and
observations far apart differ much more. The model is too high at the
shortest lag and too low at the longest.

**Likely cause.** The model assumes one common correlation between all
visits (compound symmetry), while in the data the correlation fades with
the distance between visits. Here the data come from an autoregressive
process.

**What to try.** Use a structure in which the correlation depends on the
distance: AR1, ARH1, ARMA11, TOEP, or the spatial structures when the
visits are not equally spaced. Compare the candidates by the information
criteria and draw the plot again.

------------------------------------------------------------------------

#### The line climbs while the points stay level

![](diagnostics-atlas_files/figure-html/variogram-too_steep-1.png)

*Simulated study:* One common correlation between all visits; fitted
with a correlation that fades with the distance (AR1).

*In this example.* At the shortest lag the empirical semivariance is 1.0
times the model value (1 means agreement). At the longest lag the
empirical semivariance is 0.5 times the model value (1 means agreement).

**What you see.** The points hardly change with the lag, but the orange
line rises steeply and levels off at a much higher value. The model
expects far-apart observations to differ more than they do.

**Likely cause.** The model lets the correlation fade quickly with the
distance, while in the data every pair of visits is about equally
correlated, whatever their distance.

**What to try.** Use a structure in which the correlation does not fade,
or fades slowly: CS or CSH, or TOEP, which estimates one correlation for
every lag.

------------------------------------------------------------------------

#### Tiny points far from the line

![](diagnostics-atlas_files/figure-html/variogram-few_pairs-1.png)

*Simulated study:* Only 40 subjects, half of them dropping out early, so
that some pairs of visits are seen in a handful of subjects; fitted with
AR1.

**What you see.** The large points at the short lags are close to the
line, though not on it. At the longest lags the points are tiny, because
they come from a handful of pairs, and they lie far below the line.

**Likely cause.** Subjects dropped out, so few of them were seen at both
of two distant visits. A mean of two or four squared differences varies
a great deal by chance.

**What to try.** Do not read these points as evidence against the model.
Look at the large points, and use the pair counts in the covariance
plots to see how much each part of the matrix rests on.

### Autocorrelation of the decorrelated residuals

*Plot id:* `acf`.

**What it checks.** Whether any correlation between the observations of
a subject is left once the correlation of the model has been taken out.

**How to read it.** The residuals are decorrelated with the Cholesky
factor of the model covariance matrix of each subject, as in the QQ
plot. If the covariance model is right, the results are uncorrelated.
Each bar is the correlation, pooled over all subjects, between
decorrelated residuals that lie k observations apart; k is the lag and
is counted in observations, not in time units. The dashed lines are
approximate 95 per cent bounds, plus and minus 1.96 over the square root
of the number of pairs. In a healthy plot all bars are inside the
bounds; about one bar in twenty may leave them by chance. A tall bar at
lag 1 means that neighbouring observations are still correlated, so the
model removes too little correlation. A bar below the lower bound means
the opposite, that the model has removed too much.

**What it cannot tell you.** Correlation is pooled over visits, so a
structure that fits early visits and fails late ones is averaged out.
Lags count observations, so with unequally spaced visits one lag mixes
different time distances. The plot says nothing about the variance.
Where subjects have dropped out, the bounds widen with the lag because
fewer pairs remain.

------------------------------------------------------------------------

#### Healthy: all bars inside the bounds

![](diagnostics-atlas_files/figure-html/acf-healthy-1.png)

*Simulated study:* Correlation that fades with the distance between
visits (AR1); fitted with an AR1 structure.

*In this example.* Autocorrelation at lag 1: -0.01 (the dashed bounds
are at +/-0.07). 0 of the 5 lags lie outside the dashed bounds; with a
correct model about one in twenty does by chance.

**What you see.** Every bar is small and lies between the dashed lines,
with no pattern from lag to lag.

**Likely cause.** The covariance structure removes the correlation of
the data.

**What to try.** Nothing.

------------------------------------------------------------------------

#### A tall bar at lag 1

![](diagnostics-atlas_files/figure-html/acf-serial-1.png)

*Simulated study:* Correlation that fades with the distance between
visits; fitted with one common correlation (compound symmetry).

*In this example.* Autocorrelation at lag 1: 0.54 (the dashed bounds are
at +/-0.07). 5 of the 5 lags lie outside the dashed bounds; with a
correct model about one in twenty does by chance.

**What you see.** The bar at lag 1 is far above the dashed bound. The
bar at lag 2 is smaller but still outside it, and at the longer lags the
bars turn negative and leave the bounds on the lower side.

**Likely cause.** Neighbouring observations are still correlated after
the model has done its work. Here the model has one common correlation,
while the data have a correlation that fades with the distance.

**What to try.** Use a structure whose correlation depends on the
distance between visits (AR1, ARH1, ARMA11, TOEP, or a spatial
structure) and draw the plot again; the bars should fall inside the
bounds. The negative bars at the long lags are the other side of the
same misfit: a constant correlation removes too much from distant
visits.

------------------------------------------------------------------------

#### Negative at lag 1, positive further on

![](diagnostics-atlas_files/figure-html/acf-over-1.png)

*Simulated study:* One common correlation between all visits; fitted
with a correlation that fades with the distance (AR1).

*In this example.* Autocorrelation at lag 1: -0.15 (the dashed bounds
are at +/-0.07). 5 of the 5 lags lie outside the dashed bounds; with a
correct model about one in twenty does by chance.

**What you see.** The bar at lag 1 is below the lower bound, and the
bars at the longer lags are positive and leave the upper bound.

**Likely cause.** The model lets the correlation fade fast, so it
removes too much of it between neighbouring visits and too little
between distant ones. The data have the same correlation between all
visits.

**What to try.** Use a structure with a correlation that stays high at
long distances: CS, CSH, TOEP or UN.

------------------------------------------------------------------------

#### Bars at the longer lags are outside the bounds

![](diagnostics-atlas_files/figure-html/acf-unequal-1.png)

*Simulated study:* Visits at times 0, 1, 2, 4 and 8, correlation fading
with the time between them; fitted with AR1, which counts visits, not
time.

*In this example.* 1 of the 4 lags lies outside the dashed bounds; with
a correct model about one in twenty does by chance.

**What you see.** The bars at lag 1 and lag 2 are small. The bar at lag
3 is below the lower bound, and the bar at lag 4 is negative too.

**Likely cause.** The visits are not equally spaced (here at times 0, 1,
2, 4 and 8), and the autoregressive structure treats one step between
visits as the same distance wherever it occurs. The step from the fourth
to the fifth visit spans four time units and is treated like the step
from the first to the second, which spans one.

**What to try.** Use a spatial structure, SP_EXP for instance, which
takes the correlation from the time between visits, not from their
number.

### Covariance by visit, model and empirical

*Plot id:* `cov_heatmap`.

**What it checks.** Whether the covariance matrix that the model implies
for the visits agrees with the covariance matrix seen in the data.

**How to read it.** Two squares stand side by side, with the visits
along both axes. The left square is the model: its covariance matrix,
averaged over the subjects who have both visits. The right square is the
empirical matrix: the mean product of the marginal residuals of two
visits, over the same subjects. The diagonal holds the variance of each
visit and the other cells the covariance of two visits. Each cell also
gives n, the number of subjects with both visits, and cells with fewer
than 30 per cent of the largest count are drawn pale because the
empirical value rests on few subjects. The model fits when the two
squares look alike: the same level on the diagonal and the same
behaviour away from it, whether the cells fade, stay level or grow.
Compare the patterns, not the last decimal; every empirical cell is an
estimate with its own noise.

**What it cannot tell you.** The empirical matrix assumes that the mean
model is right: a wrong mean inflates it, because the residuals then
contain the error of the mean. It is estimated pair by pair from
whichever subjects have both visits, so with incomplete data it need not
be positive definite; the plot says so when that happens. Because the
diagonal dominates the colours, small differences in the covariance
between visits are easier to see on the correlation scale.

------------------------------------------------------------------------

#### Healthy: the two squares look alike

![](diagnostics-atlas_files/figure-html/cov-heatmap-healthy-1.png)

*Simulated study:* Correlation that fades with the distance between
visits (AR1); fitted with an AR1 structure.

*In this example.* The largest difference between the empirical and the
model covariance is 12% of the largest model covariance.

**What you see.** The model and the empirical square have the same level
on the diagonal and the same fading of the cells away from it. The cells
differ by small amounts in both directions, with no pattern; every cell
rests on the same number of subjects, so none is pale.

**Likely cause.** The structure of the model describes the covariance of
the data.

**What to try.** Nothing. The plot of the empirical minus the model
covariance shows the small differences on a scale of their own.

------------------------------------------------------------------------

#### The model is level where the data fade

![](diagnostics-atlas_files/figure-html/cov-heatmap-level-1.png)

*Simulated study:* Correlation that fades with the distance between
visits; fitted with one common correlation (compound symmetry).

*In this example.* The largest difference between the empirical and the
model covariance is 34% of the largest model covariance. The largest
difference between the empirical and the model correlation is 0.32,
between visits V1 and V6.

**What you see.** In the model square every cell off the diagonal has
the same value, while in the empirical square the cells fade away from
the diagonal: they are large next to the diagonal and small in the
corners.

**Likely cause.** The model has one common covariance between all visits
(compound symmetry), while the data have a covariance that falls with
the distance between visits.

**What to try.** Use a structure in which the covariance depends on the
distance (AR1, ARH1, ARMA11, TOEP, spatial). The correlation plot shows
the same difference without the influence of the variances.

------------------------------------------------------------------------

#### The diagonals differ

![](diagnostics-atlas_files/figure-html/cov-heatmap-variances-1.png)

*Simulated study:* The residual spread grows from visit to visit; fitted
with one common variance (compound symmetry).

*In this example.* The empirical variance is 0.1 to 2.3 times the model
variance, depending on the visit. The largest difference between the
empirical and the model covariance is 128% of the largest model
covariance.

**What you see.** The diagonal of the model square has one value at
every visit, while the diagonal of the empirical square grows from the
first visit to the last, from a fraction of the model value to a
multiple of it.

**Likely cause.** The variance changes from visit to visit, and the
model gives every visit the same variance.

**What to try.** Use a structure with one variance per visit: CSH, ARH1,
TOEPH, ANTE1H, DIAG_HET or UN.

------------------------------------------------------------------------

#### Pale cells and a warning

![](diagnostics-atlas_files/figure-html/cov-heatmap-thin-1.png)

*Simulated study:* Only 40 subjects, half of them dropping out early, so
that some pairs of visits are seen in a handful of subjects; fitted with
AR1.

*In this example.* Between 2 and 24 subjects stand behind a pair of
visits; 15 pair(s) have fewer than 30% of the largest count. The
smallest eigenvalue of the empirical correlation matrix is -0.64 (it
must be above zero for a matrix that can be a covariance matrix).

**What you see.** Many cells in the lower part of the squares are pale
and carry small counts, in places only two subjects. The empirical
square has cells that are far from the model and some with the wrong
sign. The subtitle warns that the empirical matrix is not positive
definite.

**Likely cause.** Few subjects were observed at both of the two visits,
because many dropped out. An empirical covariance estimated from two or
three subjects is mostly noise, and such an empirical matrix, assembled
from different subjects in different cells, need not be a possible
covariance matrix.

**What to try.** Do not reject the model because of the pale cells.
Compare the model and the empirical matrix only where the counts are
reasonable, and use the information criteria for the choice of
structure; with so little data, prefer a structure with few parameters.

### Correlation by visit, model and empirical

*Plot id:* `cor_heatmap`.

**What it checks.** Whether the correlation between visits that the
model implies agrees with the correlation seen in the data, without the
influence of the variances.

**How to read it.** The same two squares as in the covariance plot,
divided by the standard deviations of the two visits in every cell, so
that the diagonal is 1 and every other cell is a correlation between
minus one and one. The left square is the model, the right square is the
empirical matrix, and each cell gives the number of subjects n behind
it; pale cells have fewer than 30 per cent of the largest count. Read
how the correlation changes with the distance from the diagonal: a model
with a correlation that fades has its largest values next to the
diagonal and the smallest in the corners, a model with one common
correlation has the same value in every cell.

**What it cannot tell you.** It shows the correlation only; it does not
show whether the variances are right, for which the covariance plot or
the plot of the residuals by visit serves. Every empirical correlation
is an estimate with an error of roughly one over the square root of its
count: with 150 subjects differences of 0.1 are noise, with 20 subjects
differences of 0.3 may be.

------------------------------------------------------------------------

#### Healthy: the patterns agree

![](diagnostics-atlas_files/figure-html/cor-heatmap-healthy-1.png)

*Simulated study:* Correlation that fades with the distance between
visits (AR1); fitted with an AR1 structure.

*In this example.* The largest difference between the empirical and the
model correlation is 0.14, between visits V1 and V5.

**What you see.** Both squares have their largest values next to the
diagonal and smaller values towards the corners, at nearly the same
rate. Individual cells differ by a few hundredths.

**Likely cause.** The correlation structure describes the data.

**What to try.** Nothing.

------------------------------------------------------------------------

#### The model forgets too fast

![](diagnostics-atlas_files/figure-html/cor-heatmap-forgets-1.png)

*Simulated study:* One common correlation between all visits; fitted
with a correlation that fades with the distance (AR1).

*In this example.* The largest difference between the empirical and the
model correlation is 0.53, between visits V1 and V6.

**What you see.** In the model square the correlation falls quickly away
from the diagonal and is close to zero in the corners. In the empirical
square the cells off the diagonal are all about the same, around one
half.

**Likely cause.** The model lets the correlation fade with the distance,
while in the data it does not: all visits are about equally correlated.

**What to try.** Use a structure with a constant or slowly fading
correlation: CS or CSH, TOEP, or UN.

------------------------------------------------------------------------

#### Visits are not equally far apart

![](diagnostics-atlas_files/figure-html/cor-heatmap-spacing-1.png)

*Simulated study:* Visits at times 0, 1, 2, 4 and 8, correlation fading
with the time between them; fitted with AR1, which counts visits, not
time.

*In this example.* The largest difference between the empirical and the
model correlation is 0.29, between visits V3 and V5.

**What you see.** In the model square the first and the second visit,
one time unit apart, and the fourth and the fifth visit, four time units
apart, have exactly the same correlation. In the empirical square the
first pair is more strongly correlated than the model says and the
second pair is clearly less correlated.

**Likely cause.** The visits are at times 0, 1, 2, 4 and 8, and the
structure used, AR1, counts visits, so that every step has the same
length. The data fade with the time between visits.

**What to try.** Use a spatial structure, which takes the correlation
from the time between the visits: SP_EXP, SP_GAU, SP_SPH or SP_LIN.

------------------------------------------------------------------------

#### Correlations from a handful of subjects

![](diagnostics-atlas_files/figure-html/cor-heatmap-thin-1.png)

*Simulated study:* Only 40 subjects, half of them dropping out early, so
that some pairs of visits are seen in a handful of subjects; fitted with
AR1.

*In this example.* Between 2 and 24 subjects stand behind a pair of
visits; 15 pair(s) have fewer than 30% of the largest count. The
smallest eigenvalue of the empirical correlation matrix is -0.64 (it
must be above zero for a matrix that can be a covariance matrix).

**What you see.** Many empirical cells are pale, and some of them show
correlations that are far from the model and even of the opposite sign.
The subtitle gives the smallest eigenvalue of the empirical matrix,
which is negative.

**Likely cause.** Pairs of visits seen in only two or three subjects
give correlations that can be anything. The empirical matrix, assembled
pair by pair, then cannot be a correlation matrix, and its smallest
eigenvalue is below zero.

**What to try.** Look at the counts first and ignore the pale cells.
Compare structures by their information criteria, not by the empirical
square.

### Empirical minus model covariance

*Plot id:* `cov_diff`.

**What it checks.** Where in the covariance matrix the data and the
model disagree, and whether the disagreement has a pattern.

**How to read it.** Every cell is the empirical covariance of two visits
minus the covariance that the model implies, on a colour scale of its
own that is symmetric around zero. Orange means that the data have more
covariance than the model, blue means less. The subtitle gives the
largest difference as a percentage of the largest model covariance.
Noise looks like a speckle of small orange and blue cells without order.
A misfit has a pattern: a band along the diagonal, a pair of opposite
corners, or a diagonal that is colored differently from the rest. The
kind of pattern tells what to change in the structure.

**What it cannot tell you.** The size of the differences depends on the
scale of the response; the percentage in the subtitle is a guide, not a
test. The plot does not show how many subjects stand behind each cell;
the plots of the covariance and the correlation do, and with few
subjects in a cell a large difference may be noise. A wrong mean model
contributes to every empirical cell.

------------------------------------------------------------------------

#### Healthy: a speckle without order

![](diagnostics-atlas_files/figure-html/cov-diff-healthy-1.png)

*Simulated study:* Correlation that fades with the distance between
visits (AR1); fitted with an AR1 structure.

*In this example.* The largest difference between the empirical and the
model covariance is 12% of the largest model covariance.

**What you see.** Small differences of both signs, scattered over the
cells with no band, no corner and no coloured diagonal.

**Likely cause.** The model describes the covariance, up to the noise of
the estimates.

**What to try.** Nothing.

------------------------------------------------------------------------

#### A band along the diagonal, opposite corners

![](diagnostics-atlas_files/figure-html/cov-diff-band-1.png)

*Simulated study:* Correlation that fades with the distance between
visits; fitted with one common correlation (compound symmetry).

*In this example.* The largest difference between the empirical and the
model covariance is 34% of the largest model covariance.

**What you see.** The cells next to the diagonal are orange and the
cells in the far corners are blue: the data have more covariance than
the model between neighbouring visits and less between distant ones.

**Likely cause.** The model has the same covariance between all visits,
while the data have covariance that falls with the distance.

**What to try.** Use a structure whose covariance depends on the
distance between visits (AR1, ARH1, TOEP, ARMA11, spatial).

------------------------------------------------------------------------

#### The diagonal is coloured differently from the rest

![](diagnostics-atlas_files/figure-html/cov-diff-diagonal-1.png)

*Simulated study:* The residual spread grows from visit to visit; fitted
with one common variance (compound symmetry).

*In this example.* The largest difference between the empirical and the
model covariance is 128% of the largest model covariance. The empirical
variance is 0.1 to 2.3 times the model variance, depending on the visit.

**What you see.** The diagonal cells run from blue at the first visits
to orange at the last, with the largest difference at the last visit,
while most cells off the diagonal are pale.

**Likely cause.** The variance differs from visit to visit, but the
model gives every visit the same variance.

**What to try.** Use a structure with a variance of its own for each
visit (CSH, ARH1, TOEPH, ANTE1H, DIAG_HET, UN).

### R and V of one subject

*Plot id:* `matrices`.

**What it checks.** What covariance structure the model uses for one
subject, and whether it is the one that was meant.

**How to read it.** The plot shows the matrices of the subject with the
most observations. R is the residual covariance matrix, the covariance
of the observations of the subject once the random effects are fixed. V
is the total covariance matrix of the observations, V = Z G Z’ + R,
where Z G Z’ is the part due to the random effects. A model without
random effects has V = R and one square. The numbers belong to the model
alone, with no data involved, so this is a picture of what was assumed,
not a test of fit. Read the diagonal as the variance at each observation
and the other cells as the covariances. The same value in every
off-diagonal cell is compound symmetry, the result of a random
intercept. A band that fades away from the diagonal comes from a
correlation that depends on the distance. A diagonal that grows towards
the lower right comes from random slopes: the variance of a subject
grows with time.

**What it cannot tell you.** It does not show whether the data agree
with these matrices; the covariance plots and the variogram do. It
describes one subject: with missing visits the matrix is smaller, and
the subject with the most observations is shown.

------------------------------------------------------------------------

#### Healthy: a common level and a fading band

![](diagnostics-atlas_files/figure-html/matrices-healthy-1.png)

*Simulated study:* A random intercept plus residuals whose correlation
fades with the distance; fitted as such.

*In this example.* In the matrix V of subject S001 the correlation
between the first and the last observation is 0.55.

**What you see.** R has a band that fades away from the diagonal. V is R
plus a constant for every cell, so that all covariances are raised by
the same amount and the fading band stands on a floor.

**Likely cause.** The model combines a random intercept, which gives all
observations of a subject something in common, with a residual
correlation that fades with the distance between visits.

**What to try.** Nothing; this is a sensible structure for data in which
subjects differ in level and nearby visits resemble each other more than
distant ones.

------------------------------------------------------------------------

#### The same covariance everywhere

![](diagnostics-atlas_files/figure-html/matrices-constant-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* In the matrix V of subject S001 the correlation
between the first and the last observation is 0.68.

**What you see.** R has the variance on the diagonal and zeros
elsewhere. In V every cell off the diagonal has the same value, and the
diagonal is the same at every visit.

**Likely cause.** A random intercept with independent residuals, which
implies compound symmetry: the correlation between any two observations
of a subject is the same, however far apart in time they are.

**What to try.** If the data show correlation that fades with time (see
the covariance and the correlation plots), add a residual structure such
as AR1 or choose a structure that depends on the distance. Otherwise
nothing.

------------------------------------------------------------------------

#### The variance grows towards the lower right

![](diagnostics-atlas_files/figure-html/matrices-growing-1.png)

*Simulated study:* Subjects differ in intercept and slope; fitted with a
random intercept and a random slope.

*In this example.* In V the variance of the last observation is 4.4
times that of the first.

**What you see.** The diagonal of V grows from the first to the last
observation, and the covariances in the later rows and columns are
larger than in the first.

**Likely cause.** The model has a random slope in time: subjects differ
in their slopes, so that they drift apart and the variance between them
increases with time.

**What to try.** Nothing, if the data show the same widening (the plot
of the residuals by visit). If they do not, a model with a random
intercept only may be enough.

## Subjects and random effects

### Individual profiles with observed and model means

*Plot id:* `profiles`.

**What it checks.** Whether the mean model follows the average course of
the data, and how much subjects differ from each other and from that
average.

**How to read it.** Each grey line is one subject, joined over time. The
orange line is the mean the model predicts at each time (for each arm,
when there are arms), and the points are the observed means at the same
times. The comparison that matters is between points and line: if the
model has the right mean structure the points scatter around the line
without a pattern. Then look at the grey lines. Their vertical spread at
a time is the total variation between subjects, and a fan that opens
with time means that subjects differ more later (random slopes or a
variance that grows). A single line far from the others is a subject to
look at.

**What it cannot tell you.** It shows the population mean, not the
subject-specific fit, so it cannot show how well each subject is
described. With few subjects the observed means move around the line by
chance, and with many subjects the grey lines hide each other.

------------------------------------------------------------------------

#### Healthy: points on the line, lines in a parallel band

![](diagnostics-atlas_files/figure-html/profiles-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* The largest gap between an observed mean and the
model mean at a visit is 0.4, which is 15% of the residual SD (2.4). The
spread of the observed values at the last visit is 1.4 times that at the
first.

**What you see.** The observed means lie on the model line or very close
to it. The grey lines run roughly parallel, as a band that keeps its
width.

**Likely cause.** A straight mean trend, subjects who differ in level
only (a random intercept) and a constant residual variance.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Points leave the line in an arch

![](diagnostics-atlas_files/figure-html/profiles-curve-1.png)

*Simulated study:* The true trend bends; fitted with a straight line in
time.

*In this example.* The largest gap between an observed mean and the
model mean at a visit is 1.5, which is 56% of the residual SD (2.6).

**What you see.** The observed means form a curve while the model line
is straight. They lie below the line at both ends and above it in the
middle, so the gaps have a regular pattern and are far larger than the
scatter of the points would explain.

**Likely cause.** The mean trend is not a straight line (a plateau, a
peak, a saturating response), and the model has only a linear term in
time.

**What to try.** Add a quadratic term, use time as a categorical factor
(as in an MMRM) or a spline, and draw the plot again. The plot of the
residuals against the fitted values shows the same misfit as an arch.

------------------------------------------------------------------------

#### The lines fan out with time

![](diagnostics-atlas_files/figure-html/profiles-fan-1.png)

*Simulated study:* Subjects differ in their slopes; fitted with a random
intercept only.

*In this example.* The spread of the observed values at the last visit
is 2.0 times that at the first.

**What you see.** The model line and the observed means agree, but the
grey lines are close together at the start and far apart at the end. The
band between them widens.

**Likely cause.** Subjects differ in their rate of change, which a model
with a random intercept alone cannot describe: it assumes the same
spread at every time.

**What to try.** Add a random slope in time (an intercept-slope
structure) or choose a residual structure with a variance that changes
between visits; compare the models by the information criteria and look
at the plot of residuals by visit.

------------------------------------------------------------------------

#### One line far above the others

![](diagnostics-atlas_files/figure-html/profiles-subject-1.png)

*Simulated study:* One subject lies far above all the others over the
whole study; fitted with a random intercept.

*In this example.* The largest gap between an observed mean and the
model mean at a visit is 0.5, which is 17% of the residual SD (2.8).

**What you see.** One grey line runs far above all the others for the
whole study. The model line and the observed means hardly move, because
one subject out of many has little effect on a mean.

**Likely cause.** A subject with a much higher level than the rest: a
recording or coding error, a protocol violation or a subject who belongs
to another population.

**What to try.** Check the subject against the source data. The plot of
the random effects shows such a subject as a point far from the others,
and the influence plot shows how much it moves the fixed effects.

### Normal QQ plot of the predicted random effects

*Plot id:* `blup_qq`.

**What it checks.** Whether the random effects, which the model assumes
normal, look normal, and whether single subjects stand out.

**How to read it.** A random effect is not observed; the plot uses its
prediction for each subject (the BLUP). The points are those predictions
sorted against the values a normal distribution would give, one panel
for each random term, and the line is the line of equality up to the
scale of the predictions. Points on the line mean normal random effects.
Predictions are shrunk towards zero, most for subjects with few or noisy
observations, so the points are less spread out than the true values.
Read the shape, not the exact scale.

**What it cannot tell you.** With fewer than about 30 subjects the shape
of the plot is hard to judge. The shrinkage makes predictions look more
normal than the true effects, so a clean plot is weaker evidence than a
clean residual plot, and a bend that is clear is real.

------------------------------------------------------------------------

#### Healthy: points on the line

![](diagnostics-atlas_files/figure-html/blup-qq-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
fitted with a random intercept.

*In this example.* Predicted (Intercept): skewness -0.09, excess
kurtosis -0.54 (both 0 for a normal distribution). The most extreme
predicted (Intercept) lies 2.4 standard deviations from the mean
(subject S037); among 60 normal values the largest is typically near
2.5.

**What you see.** The points follow the line from end to end, with small
wobbles at the ends.

**Likely cause.** Subject levels that are roughly normal.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Both ends leave the line

![](diagnostics-atlas_files/figure-html/blup-qq-heavy-1.png)

*Simulated study:* The subject intercepts have heavy tails (t
distribution, 3 degrees of freedom); fitted as if normal.

*In this example.* Predicted (Intercept): skewness 1.36, excess kurtosis
5.31 (both 0 for a normal distribution). The most extreme predicted
(Intercept) lies 4.4 standard deviations from the mean (subject S019);
among 80 normal values the largest is typically near 2.6.

**What you see.** The points follow the line in the middle, while a few
subjects lie far from it. In this example two points are far above the
line and one is below it, so the departure is mostly at the upper end.

**Likely cause.** The distribution of subject levels has heavy tails:
most subjects are close to the average and a few are far from it, on one
side or on both.

**What to try.** Find the subjects at the ends and check their data. If
they are real, the fixed effects are usually still sound, but their
standard errors rest on the normal assumption; compare the results with
and without those subjects. A normal random-effect distribution cannot
be replaced in lmmlab.

------------------------------------------------------------------------

#### A step in the middle

![](diagnostics-atlas_files/figure-html/blup-qq-groups-1.png)

*Simulated study:* Two kinds of subjects: 40% start about 6 units higher
for a reason that is not in the model; fitted with one random intercept.

*In this example.* Predicted (Intercept): skewness 0.34, excess kurtosis
-1.50 (both 0 for a normal distribution).

**What you see.** The points do not form a straight line but a
staircase: a stretch of values bunched together, then a jump, then a
second stretch bunched together. In this example the jump comes at about
the 55th percentile.

**Likely cause.** Two kinds of subjects with different levels, a sex, a
site or a disease subtype that the model does not contain. A mixture of
two groups is flatter than a normal distribution, so its excess kurtosis
is negative.

**What to try.** Look for a variable that separates the subjects and add
it to the model as a fixed effect or an interaction; the plot should
straighten.

------------------------------------------------------------------------

#### One point far from the others

![](diagnostics-atlas_files/figure-html/blup-qq-subject-1.png)

*Simulated study:* One subject lies far above all the others over the
whole study; fitted with a random intercept.

*In this example.* The most extreme predicted (Intercept) lies 4.4
standard deviations from the mean (subject S012); among 60 normal values
the largest is typically near 2.5.

**What you see.** Almost all points are on the line and one lies far
above it. Its distance is much greater than the largest value expected
among this many normal values.

**Likely cause.** A single subject whose whole record lies well above
the others. Because the random intercept absorbs a level difference, the
residual plots look healthy and this plot is where the subject shows.

**What to try.** Check the subject’s data, then see the influence plot
for how much it changes the fixed effects. Refit without it and compare.

### Scatter of the predicted random effects

*Plot id:* `blup_pairs`.

**What it checks.** Whether the random effects of one subject, intercept
and slope, are related to each other, whether they are spread as the
model assumes, and whether single subjects stand out.

**How to read it.** Each point is one subject, with the predicted
intercept on the horizontal axis and the predicted slope on the vertical
axis. Grey lines mark zero. A round cloud means that the two effects are
unrelated and equally spread. A slanted cloud means that they are
correlated; a cloud as wide as it is high with a clear centre is what
the model assumes. The plot shows the first two terms only. Predictions
are shrunk, and shrinkage makes predicted effects look more related than
the true ones when one of them has almost no variance.

**What it cannot tell you.** It does not show whether the correlation is
real: the estimated correlation in the covariance matrix of the random
effects is the number to read. With few subjects any cloud looks slanted
by chance.

------------------------------------------------------------------------

#### Healthy: a round cloud

![](diagnostics-atlas_files/figure-html/blup-pairs-healthy-1.png)

*Simulated study:* Subjects differ in intercept and slope; fitted with a
random intercept and a random slope.

*In this example.* Correlation of the predicted (Intercept) and TIME:
0.23. Estimated correlation of (Intercept) and TIME: 0.06.

**What you see.** The points form a roundish cloud around the crossing
of the grey lines, without a slant, and without separate groups.

**Likely cause.** Intercepts and slopes that vary independently and are
close to normal.

**What to try.** Nothing.

------------------------------------------------------------------------

#### A slanted cloud

![](diagnostics-atlas_files/figure-html/blup-pairs-slanted-1.png)

*Simulated study:* Subjects who start higher also rise faster (true
correlation 0.7); fitted with an unstructured intercept-slope matrix.

*In this example.* Correlation of the predicted (Intercept) and TIME:
0.83. Estimated correlation of (Intercept) and TIME: 0.71.

**What you see.** The cloud slopes upwards from left to right: subjects
with a high predicted intercept have a high predicted slope.

**Likely cause.** A real relation between the starting level and the
rate of change. The model can describe it, because the covariance matrix
of the random effects is unstructured and estimates the correlation.

**What to try.** If the model has independent random effects, switch to
an unstructured matrix. Note that the correlation of the predictions is
higher than the estimated one, because of shrinkage; the estimated value
is the one to report.

------------------------------------------------------------------------

#### The slopes are squeezed to a line

![](diagnostics-atlas_files/figure-html/blup-pairs-flat-1.png)

*Simulated study:* Subjects hardly differ in their slopes (SD 0.1);
fitted with a random slope anyway.

*In this example.* Correlation of the predicted (Intercept) and TIME:
0.81. Estimated standard deviation of (Intercept): 1.90; of TIME: 0.09.
Estimated correlation of (Intercept) and TIME: 0.17.

**What you see.** The cloud is a flat band: the points spread widely
along the horizontal axis and hardly at all along the vertical axis,
which uses a scale of a few hundredths.

**Likely cause.** Subjects hardly differ in their slopes, so the model
has nothing to estimate for the random slope. The predicted slopes are
almost zero apart from a small part that follows the intercepts; their
correlation with the intercepts looks high but means nothing.

**What to try.** Drop the random slope and keep the intercept, and
compare the models by the information criteria. Treat a correlation
estimated next to a variance near zero as undefined.

------------------------------------------------------------------------

#### One point far from the cloud

![](diagnostics-atlas_files/figure-html/blup-pairs-subject-1.png)

*Simulated study:* One subject lies far above all the others over the
whole study; fitted with a random intercept and a random slope.

*In this example.* The most extreme predicted (Intercept) lies 4.7
standard deviations from the mean (subject S012); among 60 normal values
the largest is typically near 2.5.

**What you see.** One subject lies far to the right on the intercept
axis, well beyond the rest of the cloud. On the slope axis it is higher
than most, but by much less.

**Likely cause.** A subject with a much higher level over the whole
study (a shift, not a different trend).

**What to try.** Check the data of the subject. Because the model has a
random intercept, this subject is described by its intercept without
distorting the other estimates much; the influence plot tells how much
it changes the fixed effects.

### Covariance matrix of the random effects (G)

*Plot id:* `G_matrix`.

**What it checks.** What variation between subjects the model has
estimated, and whether the estimated relations between the random
effects are sensible.

**How to read it.** The cells of the diagonal are the variances of the
random effects (the square root is the standard deviation between
subjects in the units of the term), and the cells off the diagonal are
the covariances. The colour is the sign and size of the number, and the
number is printed in the cell. Covariances are on the scale of the
product of the two effects, so compare correlations, which are
covariance divided by the two standard deviations, rather than the
printed numbers. This is a picture of an estimate and has no uncertainty
attached.

**What it cannot tell you.** It does not show whether the estimates are
accurate or whether the structure fits the data. A variance close to
zero or a correlation near plus or minus one means that the estimate is
at the edge of the possible values and the model may be too large for
the data.

------------------------------------------------------------------------

#### Healthy: variances and a small covariance

![](diagnostics-atlas_files/figure-html/G-matrix-healthy-1.png)

*Simulated study:* Subjects differ in intercept and slope; fitted with a
random intercept and a random slope.

*In this example.* Estimated standard deviation of (Intercept): 1.79; of
TIME: 0.99. Estimated correlation of (Intercept) and TIME: 0.06.

**What you see.** Both diagonal cells are clearly positive and the
off-diagonal cells are close to zero.

**Likely cause.** Subjects differ in level and slope, and the two are
almost unrelated.

**What to try.** Nothing.

------------------------------------------------------------------------

#### A large covariance off the diagonal

![](diagnostics-atlas_files/figure-html/G-matrix-correlated-1.png)

*Simulated study:* Subjects who start higher also rise faster (true
correlation 0.7); fitted with an unstructured intercept-slope matrix.

*In this example.* Estimated standard deviation of (Intercept): 2.01; of
TIME: 1.15. Estimated correlation of (Intercept) and TIME: 0.71.

**What you see.** The off-diagonal cells are as strongly coloured as the
diagonal ones.

**Likely cause.** A relation between the effects: subjects who start
high also rise faster. Compute the correlation from the matrix to judge
its size.

**What to try.** Nothing, if it makes sense. Report the correlation with
the variances.

------------------------------------------------------------------------

#### A variance near zero

![](diagnostics-atlas_files/figure-html/G-matrix-flat-1.png)

*Simulated study:* Subjects hardly differ in their slopes (SD 0.1);
fitted with a random slope anyway.

*In this example.* Estimated standard deviation of (Intercept): 1.90; of
TIME: 0.09. Estimated correlation of (Intercept) and TIME: 0.17.

**What you see.** One diagonal cell has the number 0.01 and the cells
next to it are almost white, with the covariance near zero too. The
variance of the slopes is negligible beside the variance of the
intercepts.

**Likely cause.** Subjects hardly differ in their slopes. The
correlation of intercepts and slopes is undefined when one variance is
near zero, and the estimate has no meaning.

**What to try.** Remove the random slope and compare. A boundary warning
in the report points to the same.

### Influence of subjects on the fixed effects

*Plot id:* `influence`.

**What it checks.** Which subjects change the estimates of the fixed
effects most when they are left out.

**How to read it.** The model is refitted once for each subject, and
Cook’s distance measures how far the fixed-effect estimates move
relative to their uncertainty. Each stem is one subject, in the order of
the subject list, and the dashed line is the common rule of thumb, 4
divided by the number of subjects. A subject above the line is flagged
and named. The rule flags a few subjects even in healthy data, so the
sizes matter more than the flags. A subject far above all the others
deserves a look.

**What it cannot tell you.** Leaving out one subject at a time misses
groups of subjects who act together. A shifted subject moves the
intercept mostly and the treatment effect little, so Cook’s distance is
moderate. A large value shows influence, not that the subject is wrong.

------------------------------------------------------------------------

#### Healthy: stems below the dashed line

![](diagnostics-atlas_files/figure-html/influence-healthy-1.png)

*Simulated study:* Straight trends, random intercept, normal residuals;
influence from leaving each subject out in turn.

*In this example.* The largest Cook’s distance is 0.06 (subject S017),
0.9 times the dashed line at 0.067. 0 of 60 subjects lie above the
dashed line.

**What you see.** All stems are short and none rises above the dashed
line.

**Likely cause.** No subject has an influence beyond what chance gives.

**What to try.** Nothing.

------------------------------------------------------------------------

#### One stem towers above the others

![](diagnostics-atlas_files/figure-html/influence-subject-1.png)

*Simulated study:* One subject lies far above all the others over the
whole study; fitted with a random intercept.

*In this example.* The largest Cook’s distance is 0.18 (subject S012),
2.8 times the dashed line at 0.067. 3 of 60 subjects lie above the
dashed line.

**What you see.** One stem is about twice as high as the next and well
above the dashed line, with its name above it. Two other subjects are
also flagged, above the line by a smaller margin.

**Likely cause.** The subject whose whole record is much higher than the
others. The other two flags are what the rule of thumb produces in
ordinary data.

**What to try.** Check the subject against the source. Refit without it
and compare the fixed effects; if the conclusions do not change, report
both.

------------------------------------------------------------------------

#### Several stems, of different heights

![](diagnostics-atlas_files/figure-html/influence-group-1.png)

*Simulated study:* Four subjects lie far above the others over the whole
study; fitted with a random intercept.

*In this example.* The largest Cook’s distance is 0.17 (subject S006),
2.5 times the dashed line at 0.067. 3 of 60 subjects lie above the
dashed line.

**What you see.** Three stems rise above the dashed line, at clearly
different heights, and a fourth subject of the same kind stays below the
line. The more subjects share a fault, the less each of them stands out.

**Likely cause.** A small group of subjects far above the rest (four of
60 here). Leaving one out changes little, because the other three still
pull the estimates in the same direction, so each stem is lower than a
single such subject would give.

**What to try.** Do not stop at the flagged subjects. Look at the
random-effects plots for subjects that stand out together, and refit
without the whole group to see what it does to the fixed effects.

## Count and binary models

### QQ plot of the quantile residuals

*Plot id:* `q_qq`.

**What it checks.** Whether the model for counts or binary data produces
data like the ones observed, in the whole distribution.

**How to read it.** For a non-normal response the usual residuals have
no known distribution, so lmmlab simulates the data from the fitted
model many times, with new random effects, and for each observation
counts the share of simulated values below the observed one. For
discrete data the tie is broken at random. That share is the quantile
residual. If the model is right it is uniform on the interval from 0 to
1: any value is as likely as any other. The plot sorts the quantile
residuals and sets them against the evenly spaced values a uniform
distribution would give. The orange line is the line of equality. Points
on the line mean that the simulated data resemble the real data. A curve
below the line at the left and above it at the right (an S) means that
the data are more spread out than the model allows: too many
observations fall in the extreme tails of the model. The reverse S,
above the line at the left and below it at the right, means that the
data are more tightly packed than the model allows.

**What it cannot tell you.** It tests the shape of the whole
distribution and says almost nothing about where the model is wrong.
Overdispersion, extra zeros and a wrong family all give the same S. A
mean that is wrong in a way that averages out (too high at some visits,
too low at others) can leave the plot almost straight; the plots by
visit and by predicted mean show it. A random-effects variance that is
wrong is also seen only in part.

------------------------------------------------------------------------

#### Healthy: points on the line

![](diagnostics-atlas_files/figure-html/q-qq-healthy-1.png)

*Simulated study:* Counts from a Poisson model with a random intercept;
fitted with a Poisson model.

*In this example.* Kolmogorov-Smirnov distance of the quantile residuals
from the uniform distribution: 0.025 (p = 0.980).

**What you see.** The points follow the diagonal from the lower left
corner to the upper right, with small wobbles.

**Likely cause.** The family, the mean and the random-effects variance
are consistent with the data.

**What to try.** Nothing. Read the plots by visit and by predicted mean
as well, because this one can look good when the mean is wrong.

------------------------------------------------------------------------

#### An S shape

![](diagnostics-atlas_files/figure-html/q-qq-over-1.png)

*Simulated study:* Overdispersed counts (negative binomial); fitted with
a Poisson model.

*In this example.* Kolmogorov-Smirnov distance of the quantile residuals
from the uniform distribution: 0.216 (p below 0.0001). Share of the
quantile residuals below 0.1: 27%; above 0.9: 14% (10% each under a
correct model).

**What you see.** The curve runs below the diagonal at the left, above
it at the right and is steep in the middle. The bend is stronger at the
left.

**Likely cause.** The counts vary more than a Poisson model allows
(overdispersion): the model expects values near the mean and sees many
far from it, mostly zeros and a few large values.

**What to try.** Fit a negative binomial model (a family that adds a
dispersion parameter), or add an observation-level random effect, and
draw the plot again. The dispersion check tells how large the excess is.

------------------------------------------------------------------------

#### An S shape from extra zeros

![](diagnostics-atlas_files/figure-html/q-qq-zeros-1.png)

*Simulated study:* A third of the counts are structural zeros; fitted
with a Poisson model.

*In this example.* Kolmogorov-Smirnov distance of the quantile residuals
from the uniform distribution: 0.221 (p below 0.0001). Share of the
quantile residuals below 0.1: 30%; above 0.9: 17% (10% each under a
correct model).

**What you see.** The same S as for overdispersion, with a strong bend
at the left: about a third of the points lie in the lowest tenth.

**Likely cause.** A share of the observations is zero for a reason that
the count model does not contain (subjects who cannot respond, a
measurement that fails). The zeros are more numerous than the Poisson
distribution gives at that mean.

**What to try.** Compare the number of zeros with the number the model
gives (the zero check). If they differ, use a model with zero inflation
or a hurdle; a negative binomial model may take care of part of it.

------------------------------------------------------------------------

#### A reverse S

![](diagnostics-atlas_files/figure-html/q-qq-under-1.png)

*Simulated study:* Counts that vary less than a Poisson model allows
(binomial with 5 trials); fitted with a Poisson model.

*In this example.* Kolmogorov-Smirnov distance of the quantile residuals
from the uniform distribution: 0.095 (p below 0.0001). Share of the
quantile residuals between 0.4 and 0.6: 27% (20% under a correct model).

**What you see.** The curve runs above the diagonal at the left, below
it at the right and is flat in the middle. The deviation is smaller than
in the overdispersed example, and it matters just as much.

**Likely cause.** The counts vary less than a Poisson model allows
(underdispersion): they are bounded above, or are made of a limited
number of trials, or an event cannot occur twice close together.

**What to try.** A family with a fixed number of trials (binomial) when
that is the structure of the data, or a model that allows the variance
to be smaller than the mean. A Poisson model gives standard errors that
are too large here, so conclusions are on the safe side, but the
intervals of the predictions are too wide.

------------------------------------------------------------------------

#### Nearly straight with a wrong mean

![](diagnostics-atlas_files/figure-html/q-qq-bend-1.png)

*Simulated study:* The log-mean of the counts rises and falls in time;
fitted with a straight line in time.

*In this example.* Kolmogorov-Smirnov distance of the quantile residuals
from the uniform distribution: 0.086 (p = 0.009). The mean quantile
residual by visit runs from 0.29 (visit 5) to 0.65 (visit 2); 0.5 under
a correct model.

**What you see.** The points follow the line closely, with a slight
wobble. Nothing in the plot says that the model is wrong.

**Likely cause.** The mean in time was modelled as a straight line on
the log scale while it rises and falls. Errors in the two directions
largely cancel in the distribution of all the residuals.

**What to try.** Do not stop at this plot. The quantile residuals by
visit show the error (they are far from 0.5 at both ends and in the
middle). Add a quadratic term or use time as a factor.

### Histogram of the quantile residuals

*Plot id:* `q_hist`.

**What it checks.** The same as the QQ plot, in a form that shows where
on the interval from 0 to 1 the residuals pile up.

**How to read it.** The quantile residuals are uniform on the interval
from 0 to 1 under a correct model, so the histogram, with the density on
the vertical axis, is flat at the height of the orange line, 1. Ten bars
of equal width each hold a tenth of the values. A bar above the line
holds more values than expected, and a bar below it fewer. Values near 0
mean observations lower than the model expected, and values near 1 mean
observations higher than expected. The bars wander by chance; with a few
hundred observations a bar can be 20 to 30 percent off the line in a
good model.

**What it cannot tell you.** Like the QQ plot, it shows the shape of the
whole distribution, not the cause. With a few dozen observations the
bars are too noisy to read, and the discrete nature of counts makes the
first and last bars wobble.

------------------------------------------------------------------------

#### Healthy: a flat histogram

![](diagnostics-atlas_files/figure-html/q-hist-healthy-1.png)

*Simulated study:* Counts from a Poisson model with a random intercept;
fitted with a Poisson model.

*In this example.* Kolmogorov-Smirnov distance of the quantile residuals
from the uniform distribution: 0.025 (p = 0.980). Share of the quantile
residuals below 0.1: 10%; above 0.9: 8% (10% each under a correct
model).

**What you see.** All ten bars are near the orange line at height 1,
without a trend.

**Likely cause.** The model reproduces the distribution of the data.

**What to try.** Nothing.

------------------------------------------------------------------------

#### High at both ends

![](diagnostics-atlas_files/figure-html/q-hist-over-1.png)

*Simulated study:* Overdispersed counts (negative binomial); fitted with
a Poisson model.

*In this example.* Share of the quantile residuals below 0.1: 27%; above
0.9: 14% (10% each under a correct model). Share of the quantile
residuals between 0.4 and 0.6: 11% (20% under a correct model).

**What you see.** The first and the last bars are well above the line,
the first much higher, and the bars between them are below it: a U.

**Likely cause.** Overdispersion: more observations than expected are
far below or far above the mean.

**What to try.** Use a family with a dispersion parameter (negative
binomial) or an observation-level random effect.

------------------------------------------------------------------------

#### A very tall first bar

![](diagnostics-atlas_files/figure-html/q-hist-zeros-1.png)

*Simulated study:* A third of the counts are structural zeros; fitted
with a Poisson model.

*In this example.* Share of the quantile residuals below 0.1: 30%; above
0.9: 17% (10% each under a correct model).

**What you see.** The first bar is about three times the height of the
line, the last bar is also above it, and most of the others are below.

**Likely cause.** Many zeros that the model does not expect. Each zero
gets a quantile residual in the lowest tenth.

**What to try.** Check the number of zeros against the model (the zero
check); add zero inflation or a hurdle part.

------------------------------------------------------------------------

#### A hump in the middle

![](diagnostics-atlas_files/figure-html/q-hist-under-1.png)

*Simulated study:* Counts that vary less than a Poisson model allows
(binomial with 5 trials); fitted with a Poisson model.

*In this example.* Share of the quantile residuals between 0.4 and 0.6:
27% (20% under a correct model). Share of the quantile residuals below
0.1: 5%; above 0.9: 3% (10% each under a correct model).

**What you see.** The bars at both ends are well below the line, the
last one very low, and the bars in the middle are above it.

**Likely cause.** Underdispersion: the data are packed more tightly
around the mean than the model expects.

**What to try.** Use a family that matches the structure of the data
(binomial with a known number of trials), or a model with a variance
below the mean.

### Quantile residuals against the predicted mean

*Plot id:* `q_fitted`.

**What it checks.** Whether the model fits equally well for small and
large predicted means.

**How to read it.** The horizontal axis is the rank of the predicted
mean: the left side holds the observations with the lowest means, and
the right side those with the highest means. The ranks spread the points
evenly, whatever the scale. Each point is one quantile residual. The
grey dashed lines mark the expected quartiles 0.25, 0.5 and 0.75, and
the orange lines are the observed quartiles in ten bins of equal size.
If the model is right, the orange lines follow the dashed ones, flat and
at the same heights. An orange line that moves away from its dashed line
in some part of the plot shows where the model is wrong.

**What it cannot tell you.** The predicted mean here is the
population-level mean (the random effects are set to zero), so it is a
combination of time and covariates, and the plot cannot distinguish
between them. With a handful of bins and ties in the predicted means the
lines wiggle even in a good model; look for a trend or a clear shift,
not for every bump.

------------------------------------------------------------------------

#### Healthy: orange lines on the dashed lines

![](diagnostics-atlas_files/figure-html/q-fitted-healthy-1.png)

*Simulated study:* Counts from a Poisson model with a random intercept;
fitted with a Poisson model.

*In this example.* Quartiles of the quantile residuals in the lowest
tenth of the predicted means: 0.31 and 0.78; in the highest tenth: 0.31
and 0.75 (0.25 and 0.75 under a correct model). Share of the quantile
residuals between the quartiles 0.25 and 0.75: 51% (50% under a correct
model).

**What you see.** The three orange lines run close to the dashed ones,
with small irregular bumps.

**Likely cause.** The model fits equally well over the whole range of
means.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Orange lines pulled down and apart

![](diagnostics-atlas_files/figure-html/q-fitted-over-1.png)

*Simulated study:* Overdispersed counts (negative binomial); fitted with
a Poisson model.

*In this example.* Quartiles of the quantile residuals in the lowest
tenth of the predicted means: 0.15 and 0.65; in the highest tenth: 0.04
and 0.71 (0.25 and 0.75 under a correct model). Share of the quantile
residuals between the quartiles 0.25 and 0.75: 31% (50% under a correct
model).

**What you see.** The orange lines lie lower than the dashed ones along
the whole plot. The lower line falls well below the dashed line at 0.25,
and the median line lies below 0.5. The orange lines are further apart
than the dashed ones.

**Likely cause.** Overdispersion with many zeros: there are more very
low residuals than the model expects. The lack of fit does not depend on
the size of the mean, so the lines are shifted along their whole length
and not tilted.

**What to try.** A negative binomial model or an observation-level
random effect.

------------------------------------------------------------------------

#### Orange lines pressed together

![](diagnostics-atlas_files/figure-html/q-fitted-under-1.png)

*Simulated study:* Counts that vary less than a Poisson model allows
(binomial with 5 trials); fitted with a Poisson model.

*In this example.* Quartiles of the quantile residuals in the lowest
tenth of the predicted means: 0.28 and 0.76; in the highest tenth: 0.35
and 0.70 (0.25 and 0.75 under a correct model). Share of the quantile
residuals between the quartiles 0.25 and 0.75: 60% (50% under a correct
model).

**What you see.** The lower and upper orange lines lie closer to the
median line than the dashed ones do, so that the band between them is
narrow.

**Likely cause.** Underdispersion: the data lie closer to the mean than
the model expects.

**What to try.** A family with a variance below the mean, or a binomial
family when the number of trials is known.

------------------------------------------------------------------------

#### The median line rises and falls

![](diagnostics-atlas_files/figure-html/q-fitted-curve-1.png)

*Simulated study:* The log-mean of the counts rises and falls in time;
fitted with a straight line in time.

*In this example.* Quartiles of the quantile residuals in the lowest
tenth of the predicted means: 0.20 and 0.67; in the highest tenth: 0.20
and 0.58 (0.25 and 0.75 under a correct model). The mean quantile
residual by visit runs from 0.29 (visit 5) to 0.65 (visit 2); 0.5 under
a correct model.

**What you see.** The median line starts well below the dashed line at
0.5 (near 0.3), climbs to about 0.5 and above in the middle, and ends
below 0.5 again (near 0.3) at the right.

**Likely cause.** The mean model has the wrong shape in time: it is a
straight line on the log scale while the data rise and then fall.
Observations with the lowest and highest predicted means are the ones at
the first and last visits, where the model predicts too high a value.

**What to try.** Add a quadratic term or a spline in time, or treat time
as a factor, and draw the plot again.

### Quantile residuals by visit

*Plot id:* `q_visit`.

**What it checks.** Whether the model fits equally well at every visit.

**How to read it.** The plot has one box per visit. The line in the box
is the median, the box covers the middle half of the values and the dots
are single observations, spread sideways so that they do not hide each
other. The diamond is the mean. Under a correct model the median is 0.5
and the box runs from 0.25 to 0.75 at every visit, and the diamond sits
close to the median. A box that is shifted up or down shows that at this
visit the model predicts too high or too low a value; a box that is
taller or shorter than the others shows that the variance is wrong at
this visit.

**What it cannot tell you.** The plot does not say whether a shifted
visit is a mean problem or a variance problem on its own: the two can
look alike. With few observations per visit the boxes are noisy. Visit
means in a model with random effects can be shifted by single subjects.

------------------------------------------------------------------------

#### Healthy: boxes at 0.5 with equal height

![](diagnostics-atlas_files/figure-html/q-visit-healthy-1.png)

*Simulated study:* Counts from a Poisson model with a random intercept;
fitted with a Poisson model.

*In this example.* The mean quantile residual by visit runs from 0.46
(visit 1) to 0.53 (visit 0); 0.5 under a correct model. Share of the
quantile residuals between the quartiles 0.25 and 0.75: 51% (50% under a
correct model).

**What you see.** At every visit the box is centred near the horizontal
line at 0.5 and its height is about half of the plot, from 0.25 to 0.75.
The diamonds lie near the medians.

**Likely cause.** The model fits every visit.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Diamonds below, above, below

![](diagnostics-atlas_files/figure-html/q-visit-arch-1.png)

*Simulated study:* The log-mean of the counts rises and falls in time;
fitted with a straight line in time.

*In this example.* The mean quantile residual by visit runs from 0.29
(visit 5) to 0.65 (visit 2); 0.5 under a correct model.

**What you see.** The diamonds are low at the first and the last visit
(about 0.3) and high at the third and the fourth (above 0.6).

**Likely cause.** The mean model has the wrong shape in time. Where the
model predicts too much the residuals are small, where it predicts too
little they are large.

**What to try.** Add a quadratic term, a spline or time as a factor to
the mean model. The QQ plot of the same model is almost straight, so
this plot is the one that shows the problem.

------------------------------------------------------------------------

#### Tall boxes at every visit

![](diagnostics-atlas_files/figure-html/q-visit-over-1.png)

*Simulated study:* Overdispersed counts (negative binomial); fitted with
a Poisson model.

*In this example.* The mean quantile residual by visit runs from 0.40
(visit 1) to 0.42 (visit 5); 0.5 under a correct model. Share of the
quantile residuals between the quartiles 0.25 and 0.75: 31% (50% under a
correct model).

**What you see.** The boxes are taller than half of the plot at every
visit, the dots fill the whole range from 0 to 1 with many at the
bottom, and the diamonds are below 0.5 at every visit and almost at the
same height.

**Likely cause.** Overdispersion: the problem does not depend on the
visit, so the plots by visit show the same fault everywhere.

**What to try.** A model with a dispersion parameter (negative binomial)
or an observation-level random effect.

------------------------------------------------------------------------

#### Short boxes at every visit

![](diagnostics-atlas_files/figure-html/q-visit-under-1.png)

*Simulated study:* Counts that vary less than a Poisson model allows
(binomial with 5 trials); fitted with a Poisson model.

*In this example.* Share of the quantile residuals between the quartiles
0.25 and 0.75: 60% (50% under a correct model).

**What you see.** The boxes are much shorter than half of the plot at
every visit, with few dots near 0 and near 1.

**Likely cause.** Underdispersion: the data lie closer to the mean than
a Poisson model expects.

**What to try.** A binomial family when the number of trials is known,
or a model with a variance below the mean.

### Calibration of the mean

*Plot id:* `calibration`.

**What it checks.** Whether the average of the observed values agrees
with the average the model predicts, over the whole range of predicted
means.

**How to read it.** The observations are sorted by the predicted mean
(random effects at zero) and divided into ten groups of equal size. Each
point is one group: the predicted mean on the horizontal axis and the
observed mean on the vertical axis; the size of the point is the number
of observations. The grey bar is the 95% interval of the observed mean.
The orange diagonal is the line where observed and predicted agree.
Points on the diagonal, with the diagonal passing through the grey bars,
mean that the model gets the average right everywhere.

**What it cannot tell you.** It checks the mean only. A model whose
variance is wrong, or that has too many zeros, can have a perfect
calibration. The groups are made by the predicted mean, so if the
predictions hardly differ (a model with a flat trend) all the points sit
close together and the plot can say little. Intervals are wide with few
observations.

------------------------------------------------------------------------

#### Healthy: points along the diagonal

![](diagnostics-atlas_files/figure-html/calibration-healthy-1.png)

*Simulated study:* Counts from a Poisson model with a random intercept;
fitted with a Poisson model.

*In this example.* 0 of the 10 bins have an interval of the observed
mean that does not contain the predicted mean; the largest gap between
the observed and the predicted mean is 0.65.

**What you see.** The ten points lie on the diagonal or close to it, and
the grey bars cross the diagonal.

**Likely cause.** The mean model describes the data over the whole
range.

**What to try.** Nothing. A good calibration does not prove that the
variance and the zeros are right; see the dispersion and zero checks.

------------------------------------------------------------------------

#### Points leave the diagonal in an arch

![](diagnostics-atlas_files/figure-html/calibration-curve-1.png)

*Simulated study:* The log-mean of the counts rises and falls in time
(150 subjects); fitted with a straight line in time.

*In this example.* 4 of the 10 bins have an interval of the observed
mean that does not contain the predicted mean; the largest gap between
the observed and the predicted mean is 1.03.

**What you see.** The points at the ends are below the diagonal, those
in the middle are above it, and for several groups the diagonal passes
outside the grey bar.

**Likely cause.** The mean in time has the wrong shape (a straight line
on the log scale for data that rise and fall).

**What to try.** Add a quadratic term or a spline in time, or use time
as a factor. The quantile residuals by visit show where in time the
model fails.

------------------------------------------------------------------------

#### On the diagonal although the variance is wrong

![](diagnostics-atlas_files/figure-html/calibration-blind-1.png)

*Simulated study:* Overdispersed counts (negative binomial); fitted with
a Poisson model.

*In this example.* 0 of the 10 bins have an interval of the observed
mean that does not contain the predicted mean; the largest gap between
the observed and the predicted mean is 1.28.

**What you see.** The points lie along the diagonal and the bars cross
it, as in the healthy example.

**Likely cause.** The counts are overdispersed, which changes the spread
of the values and not their average. A Poisson model gets the mean right
and the variance wrong.

**What to try.** Do not read the calibration alone: the dispersion check
and the quantile residuals show this fault.

### Binned residuals

*Plot id:* `binned`.

**What it checks.** Whether a model for binary data predicts
probabilities that agree with the observed shares over the whole range
of predicted probabilities.

**How to read it.** Single residuals of a binary response are either
small or large and tell nothing, so the observations are sorted by the
predicted probability and put into bins of about equal size. Each point
is one bin: the mean of observed minus predicted on the vertical axis,
and the mean predicted probability on the horizontal axis. The dashed
lines are two standard errors, wide for small bins. In a correct model
about 95% of the points lie between them and show no pattern. A point
outside the lines is orange.

**What it cannot tell you.** Bins are formed by the predicted
probability, so a fault that does not change the predicted probability,
such as a wrong shape in time when the predicted probabilities hardly
differ, can leave all the points inside the lines. The rule of two
standard errors allows about one point in twenty outside in a correct
model.

------------------------------------------------------------------------

#### Healthy: points between the dashed lines

![](diagnostics-atlas_files/figure-html/binned-healthy-1.png)

*Simulated study:* Binary responses, a logistic trend in time and a
random intercept; fitted with a logistic model.

*In this example.* 3 of the 26 bins lie outside the dashed lines (about
one in twenty does by chance in a correct model).

**What you see.** Almost all points lie inside the dashed lines, with no
pattern in their signs.

**Likely cause.** The predicted probabilities agree with the observed
shares.

**What to try.** Nothing.

------------------------------------------------------------------------

#### Many points outside, in a pattern

![](diagnostics-atlas_files/figure-html/binned-jump-1.png)

*Simulated study:* The probability jumps at the last visit; fitted with
a straight line in time on the logit scale.

*In this example.* 12 of the 26 bins lie outside the dashed lines (about
one in twenty does by chance in a correct model).

**What you see.** Many points lie outside the dashed lines, far more
than one in twenty. They are not random: the points on the left and on
the right are above zero and a long stretch in the middle is below zero.

**Likely cause.** The probability makes a jump that the straight line on
the logit scale cannot follow (here, a higher probability at the last
visit). Observations at the last visit have the highest predicted
probabilities but are higher than predicted, and the visits before are
lower.

**What to try.** Look at the quantile residuals by visit to find the
visit. Add time as a factor or a term for the visit that stands out.

------------------------------------------------------------------------

#### All points inside although the model is wrong

![](diagnostics-atlas_files/figure-html/binned-blind-1.png)

*Simulated study:* The logit of the probability rises and falls in time;
fitted with a straight line in time.

*In this example.* 0 of the 26 bins lie outside the dashed lines (about
one in twenty does by chance in a correct model).

**What you see.** All points lie inside the dashed lines, with no
pattern. The plot looks healthy.

**Likely cause.** The logit of the probability rises and falls in time,
and the model has a straight line. The predicted probabilities hardly
differ between visits, so observations of the visits that fit badly are
mixed together in the same bins and their errors cancel.

**What to try.** Plot the residuals by visit as well (quantile residuals
by visit) and add a quadratic term if they show a pattern. Do not
conclude from this plot alone.

### Dispersion check

*Plot id:* `dispersion`.

**What it checks.** Whether the counts vary as much as the model says
they should.

**How to read it.** The model simulates many new data sets. For each of
them, and for the observed data, the plot computes the sum of squared
standardised deviations from the model mean, which grows with the spread
of the data. The histogram shows the values for the simulated data sets,
the orange line is the observed value. The subtitle gives the ratio of
the observed value to the simulated one: 1 for a correct model, above 1
for overdispersion (more variation than the model allows) and below 1
for underdispersion. When the orange line is far in the right tail of
the histogram, the data are overdispersed. The conditional ratio in the
subtitle uses the random effects as estimated and is more sensitive.

**What it cannot tell you.** The check does not say why the data vary
too much (a wrong family, missing covariates, extra zeros, clustering
that is not in the model). With few observations the histogram is wide
and the check weak. The p-value of the simulation can only be as small
as the number of simulations allows, 0.008 for 250.

------------------------------------------------------------------------

#### Healthy: the orange line in the middle of the histogram

![](diagnostics-atlas_files/figure-html/dispersion-healthy-1.png)

*Simulated study:* Counts from a Poisson model with a random intercept;
fitted with a Poisson model.

*In this example.* Dispersion ratio 1.08 (1 for a correct model, above 1
for overdispersion), simulation p = 0.550. Conditional dispersion ratio
0.82 (1 for a correct model), p = 0.993.

**What you see.** The orange line lies inside the histogram, near its
centre.

**Likely cause.** The variance of the data agrees with the model.

**What to try.** Nothing.

------------------------------------------------------------------------

#### The orange line to the right of the histogram

![](diagnostics-atlas_files/figure-html/dispersion-over-1.png)

*Simulated study:* Overdispersed counts (negative binomial); fitted with
a Poisson model.

*In this example.* Dispersion ratio 2.03 (1 for a correct model, above 1
for overdispersion), simulation p = 0.024. Conditional dispersion ratio
4.57 (1 for a correct model), p below 0.0001.

**What you see.** The orange line lies far right of the simulated
values, with a ratio of about 2.

**Likely cause.** Overdispersion: the counts vary much more than a
Poisson model allows.

**What to try.** A negative binomial model, or an observation-level
random effect; check that the dispersion ratio goes to about 1.

------------------------------------------------------------------------

#### The orange line to the left of the histogram

![](diagnostics-atlas_files/figure-html/dispersion-under-1.png)

*Simulated study:* Counts that vary less than a Poisson model allows
(binomial with 5 trials); fitted with a Poisson model.

*In this example.* Dispersion ratio 0.52 (1 for a correct model, above 1
for overdispersion), simulation p = 0.008. Conditional dispersion ratio
0.50 (1 for a correct model), p = 1.000.

**What you see.** The orange line lies left of nearly all the simulated
values, with a ratio of about a half.

**Likely cause.** Underdispersion: the counts are bounded or have a
limited number of trials, so they vary less than a Poisson model says.

**What to try.** A binomial family with a known number of trials, or a
model that allows a variance below the mean.

------------------------------------------------------------------------

#### A weak signal that the conditional ratio sharpens

![](diagnostics-atlas_files/figure-html/dispersion-zeros-1.png)

*Simulated study:* A third of the counts are structural zeros; fitted
with a Poisson model.

*In this example.* Dispersion ratio 1.74 (1 for a correct model, above 1
for overdispersion), simulation p = 0.120. Conditional dispersion ratio
2.32 (1 for a correct model), p below 0.0001.

**What you see.** The orange line lies to the right of the middle of the
histogram, but still within its range; the ratio is clearly above 1
without being convincing on its own.

**Likely cause.** Extra zeros inflate the spread, but a Poisson
distribution with many zeros has a variance that is large to begin with,
so the global check lacks power. The conditional ratio, which does not
allow new random effects, is far above 1.

**What to try.** Read the conditional ratio and the zero check, then use
a model that allows for the zeros.

### Zero count check

*Plot id:* `zeros`.

**What it checks.** Whether the model gives as many zero counts as the
data have.

**How to read it.** The model simulates many new data sets and counts
the zeros in each. The histogram shows these numbers, the orange line
the number of zeros in the data. The subtitle gives the ratio of the
observed to the simulated mean and the p-value of the simulation. An
orange line far in the right tail means more zeros than the model can
produce, far in the left tail fewer.

**What it cannot tell you.** It does not say why the number of zeros is
wrong. Too many zeros come from overdispersion as well as from a
separate zero process, and the check cannot tell them apart. The p-value
cannot be below the resolution of the simulation, 0.008 for 250 data
sets.

------------------------------------------------------------------------

#### Healthy: the orange line inside the histogram

![](diagnostics-atlas_files/figure-html/zeros-healthy-1.png)

*Simulated study:* Counts from a Poisson model with a random intercept;
fitted with a Poisson model.

*In this example.* Observed zeros: 17; the average over the simulated
data sets: 13 (p = 0.398).

**What you see.** The orange line lies among the simulated values.

**Likely cause.** The model produces about as many zeros as the data
have.

**What to try.** Nothing.

------------------------------------------------------------------------

#### The orange line far to the right

![](diagnostics-atlas_files/figure-html/zeros-excess-1.png)

*Simulated study:* A third of the counts are structural zeros; fitted
with a Poisson model.

*In this example.* Observed zeros: 131; the average over the simulated
data sets: 44 (p = 0.008).

**What you see.** The orange line is far to the right of the histogram:
about three times the number of zeros that the model gives.

**Likely cause.** A share of the observations is zero for a reason the
count model does not contain, or the counts are overdispersed.

**What to try.** Fit a negative binomial model first and check the zeros
again; if too many remain, use a model with zero inflation or a hurdle.

------------------------------------------------------------------------

#### The same excess, from overdispersion

![](diagnostics-atlas_files/figure-html/zeros-overdispersed-1.png)

*Simulated study:* Overdispersed counts (negative binomial); fitted with
a Poisson model.

*In this example.* Observed zeros: 149; the average over the simulated
data sets: 52 (p = 0.008). Dispersion ratio 2.03 (1 for a correct model,
above 1 for overdispersion), simulation p = 0.024.

**What you see.** The orange line is again far to the right, at about
three times the simulated number.

**Likely cause.** There is no separate process: a Poisson model of
overdispersed counts gives too few zeros, as it gives too few of the
large values.

**What to try.** A negative binomial model, which allows more zeros and
large values together, and then check again. The dispersion check shows
the overdispersion.

------------------------------------------------------------------------

#### The orange line far to the left

![](diagnostics-atlas_files/figure-html/zeros-few-1.png)

*Simulated study:* Counts that vary less than a Poisson model allows
(binomial with 5 trials); fitted with a Poisson model.

*In this example.* Observed zeros: 21; the average over the simulated
data sets: 46 (p = 0.008).

**What you see.** The orange line is to the left of the histogram, at
about half of the simulated number.

**Likely cause.** The counts vary less than a Poisson model allows, so
the model gives more zeros than the data have.

**What to try.** A family with a variance below the mean, or a binomial
family when the number of trials is known.
