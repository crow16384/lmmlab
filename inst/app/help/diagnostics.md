# Atlas of diagnostics. One block per plot (`## plot:<id>`) with its patterns (`### <pattern>`).
# Plot fields: title, checks, reading, cannot. Pattern fields: title, scenario, see, cause, try, numbers.
# `healthy` is the reference pattern. The numbers named in `numbers` are computed from the scenario when the page is drawn.

## plot:resid_fitted
title: Residuals against fitted values
checks: Whether the mean model describes the data, and whether the spread of the residuals is the same at every level of the fitted values.
reading: Every point is one observation. The horizontal axis is the value the model predicts, the vertical axis is the residual, the observed value minus that prediction. The left panel (marginal) uses the fixed effects only, so it shows everything the mean model leaves unexplained, including the differences between subjects. The right panel, present when the model has random effects, also subtracts the predicted random effects of the subject (conditional) and shows what is left within subjects. The orange curve is a smooth trend through the points. In a healthy plot the points form an even band around zero, the orange curve stays flat near the zero line, and the band is equally wide on the left and on the right.
cannot: It says nothing about the correlation between the visits of one subject, because residuals of the same subject are correlated in a correct model too; the covariance plots check that. When the fitted values take only a few distinct values, as they do in a model with a visit factor and one or two groups, the points fall into vertical strips and a trend is hard to see; the plot of the residuals by visit is then clearer.

### healthy
title: Nothing to see
scenario: lin_ok
see: The points form an even band around zero and the orange curve follows the zero line in both panels. A few points lie two or three units from the middle of the band, which is expected with a few hundred observations. The right panel is narrower than the left one because the random intercepts have been taken out.
cause: The mean model fits and the variance does not change with the level of the response.
try: Nothing. Continue with the other plots; this one has no complaint.
numbers: curv_p

### curve
title: The orange curve bends
scenario: curve
see: The orange curve is an arch or a bowl instead of a flat line: the residuals are positive over one stretch of fitted values and negative over the rest. Here it is an arch, positive in the middle of the range and negative at both ends. The bend shows in both panels, and the points follow it.
cause: The mean model is too simple. Here the true trend flattens with time while the model draws a straight line. The same picture appears when a covariate acts in a non-linear way, or when an interaction, for example of group and time, is missing.
try: Add curvature, for example the square of time, or a spline; or use time as a visit factor so that the mean at each visit is free. Then draw the plot again. If the bend belongs to one group only, add the interaction of group and time.
numbers: curv_p

### fan
title: The band opens up
scenario: het
see: The points lie in vertical strips, one for each combination of visit and group. The strips on the right are far longer than those on the left: the spread of the residuals grows with the fitted value. The orange curve may stay flat because the mean is right.
cause: The variance is not the same at every visit, while the model assumes one common variance. The estimates of the means are still reasonable, but their standard errors are not.
try: Choose a covariance structure with one variance per visit (CSH, ARH1, TOEPH, ANTE1H, DIAG_HET or UN) and compare it by the information criteria. If the spread grows with the size of the response itself, a log transformation or a different family may serve better.
numbers: sd_ratio

### outlier
title: One point stands apart
scenario: spike
see: One point lies far outside the band while the others look healthy; the orange curve hardly moves.
cause: A single recording error or a genuinely extreme measurement. A linear mixed model gives every observation the same weight, so one such point can inflate the variance estimate.
try: Look the record up and check it against the source. Remove it only if it is an error. If it is genuine, fit the model with and without it and compare the estimates; the influence analysis in lmm_diagnose() does this for whole subjects.
numbers: top_z

## plot:qq
title: Normal QQ plot of the decorrelated residuals
checks: Whether the residuals follow a normal distribution once the correlation between the visits of a subject has been removed.
reading: Residuals of one subject are correlated, so a QQ plot of the raw residuals would not mean much. lmmlab multiplies the residuals of each subject by the inverse of the Cholesky factor of the model covariance matrix of that subject. If the mean model and the covariance model are right, the results are independent standard normal values. Each point compares one of these values with the value a standard normal distribution would give at the same rank. The orange line is the line of equality. Points on the line mean a good fit. A different slope means that the variance is estimated too small (steeper) or too large (flatter), a bend means skewness, and points that leave the line at both ends mean heavy tails.
cannot: It cannot tell which part of the model is wrong, because a wrong mean, a wrong covariance structure and non-normal data all bend the plot. With fewer than about a hundred values the ends of the line wander even for perfect data, so read the ends with some tolerance.

### healthy
title: Points on the line
scenario: lin_ok
see: The points follow the orange line from the lowest to the highest. The last few points at each end may drift away a little.
cause: Mean model, covariance model and normality are consistent with the data.
try: Nothing.
numbers: skew, ex_kurt

### heavy
title: Tails leave the line at both ends
scenario: heavy
see: The points follow the line in the middle, but the lowest ones fall below it and the highest ones rise above it, giving a flat S. More values are extreme than a normal distribution would produce.
cause: The residuals have heavier tails than a normal distribution: measurement errors that now and then are large, a mixture of two kinds of subjects, or several outliers.
try: Look at the extreme points in the plot of the residuals against the fitted values and check them against the source. The fixed-effect estimates are usually robust to this, but standard errors and p-values rest on the tails, so compare the estimates with and without the extreme observations. lmmlab does not fit models with t-distributed errors.
numbers: ex_kurt

### skew
title: A one-sided bend
scenario: skew
see: The points form a bow: both ends bend away from the line in the same direction. Here the upper end rises far above the line, while the lower end lies on the line or just above it.
cause: The distribution is skewed, which is typical for concentrations, durations and costs. The residuals pile up at the low end and trail off to the right.
try: Analyse the logarithm of the response, so that effects become ratios, or use a family with a log link and a variance that grows with the mean (Gamma) in a generalized model. Draw the plot again after the change.
numbers: skew

### outlier
title: A single point far from the line
scenario: spike
see: Almost all points lie on the line, and one point at an end lies far away from it.
cause: One recording error or one extreme value. A decorrelated residual beyond four standard deviations is rare in normal data of this size.
try: Check the record against the source; refit without it if it is an error, and compare.
numbers: top_z

## plot:hist
title: Distribution of the decorrelated residuals
checks: The same question as the QQ plot, shown as a histogram: whether the decorrelated residuals follow a standard normal distribution.
reading: The bars are the histogram of the decorrelated residuals and the orange curve is the standard normal density. In a healthy plot the bars follow the curve: a single symmetric peak at zero with a spread of one. Look at the symmetry, the height of the peak and the length of the tails.
cannot: The tails are where the trouble is, and a histogram hides them: a few extreme values are bars too small to see. Use the QQ plot for the tails. With fewer than about a hundred residuals the shape of the bars changes with the number of bins and says little.

### healthy
title: Bars follow the curve
scenario: lin_ok
see: One peak at zero, symmetric, with bars that follow the orange curve apart from the usual irregularities of a histogram.
cause: The residuals are consistent with a normal distribution of variance one.
try: Nothing.
numbers: skew, ex_kurt

### skew
title: Lopsided
scenario: skew
see: The peak sits to the left of zero and the bars trail off into a long right tail, while the orange curve is symmetric.
cause: A skewed response. Residuals of skewed data have the same shape.
try: Analyse the logarithm of the response, or use a family with a log link and a variance that grows with the mean in a generalized model.
numbers: skew

### heavy
title: Tall peak, long thin tails
scenario: heavy
see: The bars are higher than the curve at the centre and the tails extend further than the curve does, although the bars there are too small to count.
cause: Heavy-tailed residuals, so many values are small and a few are very large.
try: Confirm the tails in the QQ plot, check the extreme records, and compare the estimates with and without them.
numbers: ex_kurt

## plot:resid_visit
title: Standardised residuals by visit
checks: Whether the mean and the spread of the residuals are the same at every visit, as the model assumes.
reading: Each residual is the marginal residual divided by the model standard deviation of its observation, so with a correct variance model the spread is one at every visit. Every point is one observation. The box holds the middle half of the points and its line is the median; the diamond is the mean of the visit. In a healthy plot the boxes have about the same height, the medians and the diamonds lie on zero, and no visit has a swarm of points far from the rest.
cannot: The plot looks at one visit at a time. It does not show the correlation between visits, so boxes of equal height do not prove that the covariance model is right; use the covariance plots for that.

### healthy
title: Equal boxes on zero
scenario: lin_ok
see: The boxes have about the same height, the diamonds sit near zero and the points spread evenly. Differences of 20 or 30 per cent in the spread can occur with sixty subjects without any cause.
cause: Mean and variance are the same at all visits, as the model says.
try: Nothing.
numbers: sd_ratio, max_mean

### het
title: Boxes grow from visit to visit
scenario: het
see: The boxes grow steadily from the first visit to the last, and the points at the right form a much wider cloud. The diamonds stay near zero, so the means are right and the spread is not. The first visit is the narrowest of all.
cause: The variance differs between visits, while the compound-symmetry model used here gives every visit the same variance.
try: Choose a covariance structure with one variance per visit (CSH, ARH1, TOEPH, ANTE1H, DIAG_HET or UN) and draw the plot again. After the change the standardised boxes should have the same height.
numbers: sd_ratio

### slope
title: The spread widens with time
scenario: slope
see: The boxes grow with time, though less abruptly than in the previous case, and the points at the last visits spread widely. The diamonds stay near zero.
cause: Subjects differ in the slope of their trends. A model with a random intercept only gives every visit the same variance, but in the data the differences between subjects grow with time.
try: Add a random slope (RI_SLOPE_DIAG or RI_SLOPE_UN), or use a covariance structure with variances that change over the visits. Compare the candidates by the information criteria.
numbers: sd_ratio

### shift
title: The diamonds are off the line
scenario: curve
see: The diamonds, and often the medians, are off zero in a smooth pattern: below zero at some visits and above it at others. Here they are negative at both ends of the time axis and positive in the middle.
cause: The mean model misses a pattern in time: the true trend bends, and a straight line leaves positive residuals at some visits and negative ones at others.
try: Add curvature or use time as a visit factor, as in the plot of the residuals against the fitted values.
numbers: max_mean

## plot:obs_pred
title: Observed against fitted
checks: Whether the population-level predictions follow the observed values over the whole range, or are systematically too high or too low somewhere.
reading: The horizontal axis is the fitted value from the fixed effects alone, with the random effects at zero, and the vertical axis is the observed value. The orange line is the line of equality, where observed equals fitted. With a correct mean model the points scatter evenly around the line over the whole range. The width of the scatter is not a measure of the error of the model: it contains the differences between subjects and the residual variation.
cannot: A wide cloud around the line is normal for data with large differences between subjects, and a tight cloud proves nothing about the covariance model. When the fitted values take only a few distinct values, for example one mean per visit and group, the points stand in vertical columns; the plot of the residuals by visit is then easier to read.

### healthy
title: An even cloud around the line
scenario: lin_ok
see: The points scatter evenly around the orange line from the lowest fitted value to the highest, with a similar width everywhere.
cause: The mean model fits.
try: Nothing.
numbers: curv_p

### curve
title: The cloud bends away from the line
scenario: curve
see: The points lie above the line at one stretch of the fitted range and below it at another, so the centre of the cloud follows a curve, not the line.
cause: The mean model is too simple and misses a bend in the trend.
try: Add curvature or a spline, or use time as a visit factor. The plot of the residuals against the fitted values shows the same bend more clearly, because it removes the slope.
numbers: curv_p

### wedge
title: The cloud widens to the right
scenario: het
see: The points are tight around the line on the left and spread much further on the right.
cause: The variance grows with the visit, or with the level of the response, while the model assumes one common variance.
try: Choose a covariance structure with one variance per visit, or transform the response, and compare the plot of the residuals by visit.
numbers: sd_ratio
