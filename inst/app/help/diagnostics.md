# Atlas of diagnostics. One block per plot (`## plot:<id>`) with its patterns (`### <pattern>`).
# Plot fields: title, checks, reading, cannot, and wide (yes: the two plots are stacked, not side by side, for plots with labels in the cells). Pattern fields: title, scenario, see, cause, try, numbers.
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

## plot:variogram
title: Semivariogram of the marginal residuals
checks: Whether the way the model lets the correlation fade with the time between two observations of a subject agrees with the data.
reading: For every pair of observations of one subject the plot takes half the squared difference of their marginal residuals and averages it over all pairs with the same time lag. These are the points, and their size shows how many pairs stand behind them. The orange line is the same quantity computed from the model's covariance matrices over exactly the same pairs. Semivariance is half the variance of the difference, so with equal variances it equals the variance times one minus the correlation at that lag. A line that rises with the lag therefore means that observations further apart are less correlated, a flat line means that the correlation does not depend on the distance (compound symmetry), and the height at which the line levels off is the variance. A healthy plot has the points on the line, with the tiny points at the longest lags allowed to wander.
cannot: Only differences within a subject enter, so anything shared by all visits of a subject cancels: a random intercept does not show in this plot, and the plot cannot tell you whether the level of the variance is right. The points at the longest lags rest on few pairs and are the least reliable; judge the fit by the large points. The plot also does not separate a wrong correlation from a wrong mean, because the residuals contain both.

### healthy
title: Points on the line
scenario: ar1_ok
see: The large points at the short lags lie on the orange line, and the line rises and levels off as the points do. The points at the longest lags may scatter a little around it.
cause: The correlation structure of the model describes how observations of a subject fade apart in time.
try: Nothing.
numbers: vg_start, vg_end

### flat_model
title: The line is flat while the points climb
scenario: cs_for_ar1
see: The orange line is a horizontal line, but the points rise with the lag: observations close in time differ little, and observations far apart differ much more. The model is too high at the shortest lag and too low at the longest.
cause: The model assumes one common correlation between all visits (compound symmetry), while in the data the correlation fades with the distance between visits. Here the data come from an autoregressive process.
try: Use a structure in which the correlation depends on the distance: AR1, ARH1, ARMA11, TOEP, or the spatial structures when the visits are not equally spaced. Compare the candidates by the information criteria and draw the plot again.
numbers: vg_start, vg_end

### too_steep
title: The line climbs while the points stay level
scenario: ar1_for_cs
see: The points hardly change with the lag, but the orange line rises steeply and levels off at a much higher value. The model expects far-apart observations to differ more than they do.
cause: The model lets the correlation fade quickly with the distance, while in the data every pair of visits is about equally correlated, whatever their distance.
try: Use a structure in which the correlation does not fade, or fades slowly: CS or CSH, or TOEP, which estimates one correlation for every lag.
numbers: vg_start, vg_end

### few_pairs
title: Tiny points far from the line
scenario: sparse
see: The large points at the short lags are close to the line, though not on it. At the longest lags the points are tiny, because they come from a handful of pairs, and they lie far below the line.
cause: Subjects dropped out, so few of them were seen at both of two distant visits. A mean of two or four squared differences varies a great deal by chance.
try: Do not read these points as evidence against the model. Look at the large points, and use the pair counts in the covariance plots to see how much each part of the matrix rests on.

## plot:acf
title: Autocorrelation of the decorrelated residuals
checks: Whether any correlation between the observations of a subject is left once the correlation of the model has been taken out.
reading: The residuals are decorrelated with the Cholesky factor of the model covariance matrix of each subject, as in the QQ plot. If the covariance model is right, the results are uncorrelated. Each bar is the correlation, pooled over all subjects, between decorrelated residuals that lie k observations apart; k is the lag and is counted in observations, not in time units. The dashed lines are approximate 95 per cent bounds, plus and minus 1.96 over the square root of the number of pairs. In a healthy plot all bars are inside the bounds; about one bar in twenty may leave them by chance. A tall bar at lag 1 means that neighbouring observations are still correlated, so the model removes too little correlation. A bar below the lower bound means the opposite, that the model has removed too much.
cannot: Correlation is pooled over visits, so a structure that fits early visits and fails late ones is averaged out. Lags count observations, so with unequally spaced visits one lag mixes different time distances. The plot says nothing about the variance. Where subjects have dropped out, the bounds widen with the lag because fewer pairs remain.

### healthy
title: All bars inside the bounds
scenario: ar1_ok
see: Every bar is small and lies between the dashed lines, with no pattern from lag to lag.
cause: The covariance structure removes the correlation of the data.
try: Nothing.
numbers: acf1, acf_out

### serial
title: A tall bar at lag 1
scenario: cs_for_ar1
see: The bar at lag 1 is far above the dashed bound. The bar at lag 2 is smaller but still outside it, and at the longer lags the bars turn negative and leave the bounds on the lower side.
cause: Neighbouring observations are still correlated after the model has done its work. Here the model has one common correlation, while the data have a correlation that fades with the distance.
try: Use a structure whose correlation depends on the distance between visits (AR1, ARH1, ARMA11, TOEP, or a spatial structure) and draw the plot again; the bars should fall inside the bounds. The negative bars at the long lags are the other side of the same misfit: a constant correlation removes too much from distant visits.
numbers: acf1, acf_out

### over
title: Negative at lag 1, positive further on
scenario: ar1_for_cs
see: The bar at lag 1 is below the lower bound, and the bars at the longer lags are positive and leave the upper bound.
cause: The model lets the correlation fade fast, so it removes too much of it between neighbouring visits and too little between distant ones. The data have the same correlation between all visits.
try: Use a structure with a correlation that stays high at long distances: CS, CSH, TOEP or UN.
numbers: acf1, acf_out

### unequal
title: Bars at the longer lags are outside the bounds
scenario: spacing
see: The bars at lag 1 and lag 2 are small. The bar at lag 3 is below the lower bound, and the bar at lag 4 is negative too.
cause: The visits are not equally spaced (here at times 0, 1, 2, 4 and 8), and the autoregressive structure treats one step between visits as the same distance wherever it occurs. The step from the fourth to the fifth visit spans four time units and is treated like the step from the first to the second, which spans one.
try: Use a spatial structure, SP_EXP for instance, which takes the correlation from the time between visits, not from their number.
numbers: acf_out

## plot:cov_heatmap
title: Covariance by visit, model and empirical
wide: yes
checks: Whether the covariance matrix that the model implies for the visits agrees with the covariance matrix seen in the data.
reading: Two squares stand side by side, with the visits along both axes. The left square is the model: its covariance matrix, averaged over the subjects who have both visits. The right square is the empirical matrix: the mean product of the marginal residuals of two visits, over the same subjects. The diagonal holds the variance of each visit and the other cells the covariance of two visits. Each cell also gives n, the number of subjects with both visits, and cells with fewer than 30 per cent of the largest count are drawn pale because the empirical value rests on few subjects. The model fits when the two squares look alike: the same level on the diagonal and the same behaviour away from it, whether the cells fade, stay level or grow. Compare the patterns, not the last decimal; every empirical cell is an estimate with its own noise.
cannot: The empirical matrix assumes that the mean model is right: a wrong mean inflates it, because the residuals then contain the error of the mean. It is estimated pair by pair from whichever subjects have both visits, so with incomplete data it need not be positive definite; the plot says so when that happens. Because the diagonal dominates the colours, small differences in the covariance between visits are easier to see on the correlation scale.

### healthy
title: The two squares look alike
scenario: ar1_ok
see: The model and the empirical square have the same level on the diagonal and the same fading of the cells away from it. The cells differ by small amounts in both directions, with no pattern; every cell rests on the same number of subjects, so none is pale.
cause: The structure of the model describes the covariance of the data.
try: Nothing. The plot of the empirical minus the model covariance shows the small differences on a scale of their own.
numbers: rel_diff

### level
title: The model is level where the data fade
scenario: cs_for_ar1
see: In the model square every cell off the diagonal has the same value, while in the empirical square the cells fade away from the diagonal: they are large next to the diagonal and small in the corners.
cause: The model has one common covariance between all visits (compound symmetry), while the data have a covariance that falls with the distance between visits.
try: Use a structure in which the covariance depends on the distance (AR1, ARH1, ARMA11, TOEP, spatial). The correlation plot shows the same difference without the influence of the variances.
numbers: rel_diff, cor_gap

### variances
title: The diagonals differ
scenario: het
see: The diagonal of the model square has one value at every visit, while the diagonal of the empirical square grows from the first visit to the last, from a fraction of the model value to a multiple of it.
cause: The variance changes from visit to visit, and the model gives every visit the same variance.
try: Use a structure with one variance per visit: CSH, ARH1, TOEPH, ANTE1H, DIAG_HET or UN.
numbers: var_range, rel_diff

### thin
title: Pale cells and a warning
scenario: sparse
see: Many cells in the lower part of the squares are pale and carry small counts, in places only two subjects. The empirical square has cells that are far from the model and some with the wrong sign. The subtitle warns that the empirical matrix is not positive definite.
cause: Few subjects were observed at both of the two visits, because many dropped out. An empirical covariance estimated from two or three subjects is mostly noise, and such an empirical matrix, assembled from different subjects in different cells, need not be a possible covariance matrix.
try: Do not reject the model because of the pale cells. Compare the model and the empirical matrix only where the counts are reasonable, and use the information criteria for the choice of structure; with so little data, prefer a structure with few parameters.
numbers: n_range, min_eig

## plot:cor_heatmap
title: Correlation by visit, model and empirical
wide: yes
checks: Whether the correlation between visits that the model implies agrees with the correlation seen in the data, without the influence of the variances.
reading: The same two squares as in the covariance plot, divided by the standard deviations of the two visits in every cell, so that the diagonal is 1 and every other cell is a correlation between minus one and one. The left square is the model, the right square is the empirical matrix, and each cell gives the number of subjects n behind it; pale cells have fewer than 30 per cent of the largest count. Read how the correlation changes with the distance from the diagonal: a model with a correlation that fades has its largest values next to the diagonal and the smallest in the corners, a model with one common correlation has the same value in every cell.
cannot: It shows the correlation only; it does not show whether the variances are right, for which the covariance plot or the plot of the residuals by visit serves. Every empirical correlation is an estimate with an error of roughly one over the square root of its count: with 150 subjects differences of 0.1 are noise, with 20 subjects differences of 0.3 may be.

### healthy
title: The patterns agree
scenario: ar1_ok
see: Both squares have their largest values next to the diagonal and smaller values towards the corners, at nearly the same rate. Individual cells differ by a few hundredths.
cause: The correlation structure describes the data.
try: Nothing.
numbers: cor_gap

### forgets
title: The model forgets too fast
scenario: ar1_for_cs
see: In the model square the correlation falls quickly away from the diagonal and is close to zero in the corners. In the empirical square the cells off the diagonal are all about the same, around one half.
cause: The model lets the correlation fade with the distance, while in the data it does not: all visits are about equally correlated.
try: Use a structure with a constant or slowly fading correlation: CS or CSH, TOEP, or UN.
numbers: cor_gap

### spacing
title: Visits are not equally far apart
scenario: spacing
see: In the model square the first and the second visit, one time unit apart, and the fourth and the fifth visit, four time units apart, have exactly the same correlation. In the empirical square the first pair is more strongly correlated than the model says and the second pair is clearly less correlated.
cause: The visits are at times 0, 1, 2, 4 and 8, and the structure used, AR1, counts visits, so that every step has the same length. The data fade with the time between visits.
try: Use a spatial structure, which takes the correlation from the time between the visits: SP_EXP, SP_GAU, SP_SPH or SP_LIN.
numbers: cor_gap

### thin
title: Correlations from a handful of subjects
scenario: sparse
see: Many empirical cells are pale, and some of them show correlations that are far from the model and even of the opposite sign. The subtitle gives the smallest eigenvalue of the empirical matrix, which is negative.
cause: Pairs of visits seen in only two or three subjects give correlations that can be anything. The empirical matrix, assembled pair by pair, then cannot be a correlation matrix, and its smallest eigenvalue is below zero.
try: Look at the counts first and ignore the pale cells. Compare structures by their information criteria, not by the empirical square.
numbers: n_range, min_eig

## plot:cov_diff
title: Empirical minus model covariance
wide: yes
checks: Where in the covariance matrix the data and the model disagree, and whether the disagreement has a pattern.
reading: Every cell is the empirical covariance of two visits minus the covariance that the model implies, on a colour scale of its own that is symmetric around zero. Orange means that the data have more covariance than the model, blue means less. The subtitle gives the largest difference as a percentage of the largest model covariance. Noise looks like a speckle of small orange and blue cells without order. A misfit has a pattern: a band along the diagonal, a pair of opposite corners, or a diagonal that is colored differently from the rest. The kind of pattern tells what to change in the structure.
cannot: The size of the differences depends on the scale of the response; the percentage in the subtitle is a guide, not a test. The plot does not show how many subjects stand behind each cell; the plots of the covariance and the correlation do, and with few subjects in a cell a large difference may be noise. A wrong mean model contributes to every empirical cell.

### healthy
title: A speckle without order
scenario: ar1_ok
see: Small differences of both signs, scattered over the cells with no band, no corner and no coloured diagonal.
cause: The model describes the covariance, up to the noise of the estimates.
try: Nothing.
numbers: rel_diff

### band
title: A band along the diagonal, opposite corners
scenario: cs_for_ar1
see: The cells next to the diagonal are orange and the cells in the far corners are blue: the data have more covariance than the model between neighbouring visits and less between distant ones.
cause: The model has the same covariance between all visits, while the data have covariance that falls with the distance.
try: Use a structure whose covariance depends on the distance between visits (AR1, ARH1, TOEP, ARMA11, spatial).
numbers: rel_diff

### diagonal
title: The diagonal is coloured differently from the rest
scenario: het
see: The diagonal cells run from blue at the first visits to orange at the last, with the largest difference at the last visit, while most cells off the diagonal are pale.
cause: The variance differs from visit to visit, but the model gives every visit the same variance.
try: Use a structure with a variance of its own for each visit (CSH, ARH1, TOEPH, ANTE1H, DIAG_HET, UN).
numbers: rel_diff, var_range

## plot:matrices
title: R and V of one subject
wide: yes
checks: What covariance structure the model uses for one subject, and whether it is the one that was meant.
reading: The plot shows the matrices of the subject with the most observations. R is the residual covariance matrix, the covariance of the observations of the subject once the random effects are fixed. V is the total covariance matrix of the observations, V = Z G Z' + R, where Z G Z' is the part due to the random effects. A model without random effects has V = R and one square. The numbers belong to the model alone, with no data involved, so this is a picture of what was assumed, not a test of fit. Read the diagonal as the variance at each observation and the other cells as the covariances. The same value in every off-diagonal cell is compound symmetry, the result of a random intercept. A band that fades away from the diagonal comes from a correlation that depends on the distance. A diagonal that grows towards the lower right comes from random slopes: the variance of a subject grows with time.
cannot: It does not show whether the data agree with these matrices; the covariance plots and the variogram do. It describes one subject: with missing visits the matrix is smaller, and the subject with the most observations is shown.

### healthy
title: A common level and a fading band
scenario: ar1_ri
see: R has a band that fades away from the diagonal. V is R plus a constant for every cell, so that all covariances are raised by the same amount and the fading band stands on a floor.
cause: The model combines a random intercept, which gives all observations of a subject something in common, with a residual correlation that fades with the distance between visits.
try: Nothing; this is a sensible structure for data in which subjects differ in level and nearby visits resemble each other more than distant ones.
numbers: v_cor_ends

### constant
title: The same covariance everywhere
scenario: lin_ok
see: R has the variance on the diagonal and zeros elsewhere. In V every cell off the diagonal has the same value, and the diagonal is the same at every visit.
cause: A random intercept with independent residuals, which implies compound symmetry: the correlation between any two observations of a subject is the same, however far apart in time they are.
try: If the data show correlation that fades with time (see the covariance and the correlation plots), add a residual structure such as AR1 or choose a structure that depends on the distance. Otherwise nothing.
numbers: v_cor_ends

### growing
title: The variance grows towards the lower right
scenario: slope_ok
see: The diagonal of V grows from the first to the last observation, and the covariances in the later rows and columns are larger than in the first.
cause: The model has a random slope in time: subjects differ in their slopes, so that they drift apart and the variance between them increases with time.
try: Nothing, if the data show the same widening (the plot of the residuals by visit). If they do not, a model with a random intercept only may be enough.
numbers: v_var_ratio

## plot:profiles
title: Individual profiles with observed and model means
checks: Whether the mean model follows the average course of the data, and how much subjects differ from each other and from that average.
reading: Each grey line is one subject, joined over time. The orange line is the mean the model predicts at each time (for each arm, when there are arms), and the points are the observed means at the same times. The comparison that matters is between points and line: if the model has the right mean structure the points scatter around the line without a pattern. Then look at the grey lines. Their vertical spread at a time is the total variation between subjects, and a fan that opens with time means that subjects differ more later (random slopes or a variance that grows). A single line far from the others is a subject to look at.
cannot: It shows the population mean, not the subject-specific fit, so it cannot show how well each subject is described. With few subjects the observed means move around the line by chance, and with many subjects the grey lines hide each other.

### healthy
title: Points on the line, lines in a parallel band
scenario: lin_ok
see: The observed means lie on the model line or very close to it. The grey lines run roughly parallel, as a band that keeps its width.
cause: A straight mean trend, subjects who differ in level only (a random intercept) and a constant residual variance.
try: Nothing.
numbers: mean_gap, obs_spread

### curve
title: Points leave the line in an arch
scenario: curve
see: The observed means form a curve while the model line is straight. They lie below the line at both ends and above it in the middle, so the gaps have a regular pattern and are far larger than the scatter of the points would explain.
cause: The mean trend is not a straight line (a plateau, a peak, a saturating response), and the model has only a linear term in time.
try: Add a quadratic term, use time as a categorical factor (as in an MMRM) or a spline, and draw the plot again. The plot of the residuals against the fitted values shows the same misfit as an arch.
numbers: mean_gap

### fan
title: The lines fan out with time
scenario: slope
see: The model line and the observed means agree, but the grey lines are close together at the start and far apart at the end. The band between them widens.
cause: Subjects differ in their rate of change, which a model with a random intercept alone cannot describe: it assumes the same spread at every time.
try: Add a random slope in time (an intercept-slope structure) or choose a residual structure with a variance that changes between visits; compare the models by the information criteria and look at the plot of residuals by visit.
numbers: obs_spread

### subject
title: One line far above the others
scenario: subj_out
see: One grey line runs far above all the others for the whole study. The model line and the observed means hardly move, because one subject out of many has little effect on a mean.
cause: A subject with a much higher level than the rest: a recording or coding error, a protocol violation or a subject who belongs to another population.
try: Check the subject against the source data. The plot of the random effects shows such a subject as a point far from the others, and the influence plot shows how much it moves the fixed effects.
numbers: mean_gap

## plot:blup_qq
title: Normal QQ plot of the predicted random effects
checks: Whether the random effects, which the model assumes normal, look normal, and whether single subjects stand out.
reading: A random effect is not observed; the plot uses its prediction for each subject (the BLUP). The points are those predictions sorted against the values a normal distribution would give, one panel for each random term, and the line is the line of equality up to the scale of the predictions. Points on the line mean normal random effects. Predictions are shrunk towards zero, most for subjects with few or noisy observations, so the points are less spread out than the true values. Read the shape, not the exact scale.
cannot: With fewer than about 30 subjects the shape of the plot is hard to judge. The shrinkage makes predictions look more normal than the true effects, so a clean plot is weaker evidence than a clean residual plot, and a bend that is clear is real.

### healthy
title: Points on the line
scenario: lin_ok
see: The points follow the line from end to end, with small wobbles at the ends.
cause: Subject levels that are roughly normal.
try: Nothing.
numbers: re_shape, re_top

### heavy
title: Both ends leave the line
scenario: re_heavy
see: The points follow the line in the middle, while a few subjects lie far from it. In this example two points are far above the line and one is below it, so the departure is mostly at the upper end.
cause: The distribution of subject levels has heavy tails: most subjects are close to the average and a few are far from it, on one side or on both.
try: Find the subjects at the ends and check their data. If they are real, the fixed effects are usually still sound, but their standard errors rest on the normal assumption; compare the results with and without those subjects. A normal random-effect distribution cannot be replaced in lmmlab.
numbers: re_shape, re_top

### groups
title: A step in the middle
scenario: re_mix
see: The points do not form a straight line but a staircase: a stretch of values bunched together, then a jump, then a second stretch bunched together. In this example the jump comes at about the 55th percentile.
cause: Two kinds of subjects with different levels, a sex, a site or a disease subtype that the model does not contain. A mixture of two groups is flatter than a normal distribution, so its excess kurtosis is negative.
try: Look for a variable that separates the subjects and add it to the model as a fixed effect or an interaction; the plot should straighten.
numbers: re_shape

### subject
title: One point far from the others
scenario: subj_out
see: Almost all points are on the line and one lies far above it. Its distance is much greater than the largest value expected among this many normal values.
cause: A single subject whose whole record lies well above the others. Because the random intercept absorbs a level difference, the residual plots look healthy and this plot is where the subject shows.
try: Check the subject's data, then see the influence plot for how much it changes the fixed effects. Refit without it and compare.
numbers: re_top

## plot:blup_pairs
title: Scatter of the predicted random effects
checks: Whether the random effects of one subject, intercept and slope, are related to each other, whether they are spread as the model assumes, and whether single subjects stand out.
reading: Each point is one subject, with the predicted intercept on the horizontal axis and the predicted slope on the vertical axis. Grey lines mark zero. A round cloud means that the two effects are unrelated and equally spread. A slanted cloud means that they are correlated; a cloud as wide as it is high with a clear centre is what the model assumes. The plot shows the first two terms only. Predictions are shrunk, and shrinkage makes predicted effects look more related than the true ones when one of them has almost no variance.
cannot: It does not show whether the correlation is real: the estimated correlation in the covariance matrix of the random effects is the number to read. With few subjects any cloud looks slanted by chance.

### healthy
title: A round cloud
scenario: slope_ok
see: The points form a roundish cloud around the crossing of the grey lines, without a slant, and without separate groups.
cause: Intercepts and slopes that vary independently and are close to normal.
try: Nothing.
numbers: re_cor, g_cor

### slanted
title: A slanted cloud
scenario: re_corr
see: The cloud slopes upwards from left to right: subjects with a high predicted intercept have a high predicted slope.
cause: A real relation between the starting level and the rate of change. The model can describe it, because the covariance matrix of the random effects is unstructured and estimates the correlation.
try: If the model has independent random effects, switch to an unstructured matrix. Note that the correlation of the predictions is higher than the estimated one, because of shrinkage; the estimated value is the one to report.
numbers: re_cor, g_cor

### flat
title: The slopes are squeezed to a line
scenario: re_flat
see: The cloud is a flat band: the points spread widely along the horizontal axis and hardly at all along the vertical axis, which uses a scale of a few hundredths.
cause: Subjects hardly differ in their slopes, so the model has nothing to estimate for the random slope. The predicted slopes are almost zero apart from a small part that follows the intercepts; their correlation with the intercepts looks high but means nothing.
try: Drop the random slope and keep the intercept, and compare the models by the information criteria. Treat a correlation estimated next to a variance near zero as undefined.
numbers: re_cor, g_sd, g_cor

### subject
title: One point far from the cloud
scenario: subj_out_sl
see: One subject lies far to the right on the intercept axis, well beyond the rest of the cloud. On the slope axis it is higher than most, but by much less.
cause: A subject with a much higher level over the whole study (a shift, not a different trend).
try: Check the data of the subject. Because the model has a random intercept, this subject is described by its intercept without distorting the other estimates much; the influence plot tells how much it changes the fixed effects.
numbers: re_top

## plot:G_matrix
title: Covariance matrix of the random effects (G)
checks: What variation between subjects the model has estimated, and whether the estimated relations between the random effects are sensible.
reading: The cells of the diagonal are the variances of the random effects (the square root is the standard deviation between subjects in the units of the term), and the cells off the diagonal are the covariances. The colour is the sign and size of the number, and the number is printed in the cell. Covariances are on the scale of the product of the two effects, so compare correlations, which are covariance divided by the two standard deviations, rather than the printed numbers. This is a picture of an estimate and has no uncertainty attached.
cannot: It does not show whether the estimates are accurate or whether the structure fits the data. A variance close to zero or a correlation near plus or minus one means that the estimate is at the edge of the possible values and the model may be too large for the data.

### healthy
title: Variances and a small covariance
scenario: slope_ok
see: Both diagonal cells are clearly positive and the off-diagonal cells are close to zero.
cause: Subjects differ in level and slope, and the two are almost unrelated.
try: Nothing.
numbers: g_sd, g_cor

### correlated
title: A large covariance off the diagonal
scenario: re_corr
see: The off-diagonal cells are as strongly coloured as the diagonal ones.
cause: A relation between the effects: subjects who start high also rise faster. Compute the correlation from the matrix to judge its size.
try: Nothing, if it makes sense. Report the correlation with the variances.
numbers: g_sd, g_cor

### flat
title: A variance near zero
scenario: re_flat
see: One diagonal cell has the number 0.01 and the cells next to it are almost white, with the covariance near zero too. The variance of the slopes is negligible beside the variance of the intercepts.
cause: Subjects hardly differ in their slopes. The correlation of intercepts and slopes is undefined when one variance is near zero, and the estimate has no meaning.
try: Remove the random slope and compare. A boundary warning in the report points to the same.
numbers: g_sd, g_cor

## plot:influence
title: Influence of subjects on the fixed effects
checks: Which subjects change the estimates of the fixed effects most when they are left out.
reading: The model is refitted once for each subject, and Cook's distance measures how far the fixed-effect estimates move relative to their uncertainty. Each stem is one subject, in the order of the subject list, and the dashed line is the common rule of thumb, 4 divided by the number of subjects. A subject above the line is flagged and named. The rule flags a few subjects even in healthy data, so the sizes matter more than the flags. A subject far above all the others deserves a look.
cannot: Leaving out one subject at a time misses groups of subjects who act together. A shifted subject moves the intercept mostly and the treatment effect little, so Cook's distance is moderate. A large value shows influence, not that the subject is wrong.

### healthy
title: Stems below the dashed line
scenario: infl_ok
see: All stems are short and none rises above the dashed line.
cause: No subject has an influence beyond what chance gives.
try: Nothing.
numbers: infl_top, infl_n

### subject
title: One stem towers above the others
scenario: subj_out
see: One stem is about twice as high as the next and well above the dashed line, with its name above it. Two other subjects are also flagged, above the line by a smaller margin.
cause: The subject whose whole record is much higher than the others. The other two flags are what the rule of thumb produces in ordinary data.
try: Check the subject against the source. Refit without it and compare the fixed effects; if the conclusions do not change, report both.
numbers: infl_top, infl_n

### group
title: Several stems, of different heights
scenario: infl_group
see: Three stems rise above the dashed line, at clearly different heights, and a fourth subject of the same kind stays below the line. The more subjects share a fault, the less each of them stands out.
cause: A small group of subjects far above the rest (four of 60 here). Leaving one out changes little, because the other three still pull the estimates in the same direction, so each stem is lower than a single such subject would give.
try: Do not stop at the flagged subjects. Look at the random-effects plots for subjects that stand out together, and refit without the whole group to see what it does to the fixed effects.
numbers: infl_top, infl_n

## plot:q_qq
title: QQ plot of the quantile residuals
checks: Whether the model for counts or binary data produces data like the ones observed, in the whole distribution.
reading: For a non-normal response the usual residuals have no known distribution, so lmmlab simulates the data from the fitted model many times, with new random effects, and for each observation counts the share of simulated values below the observed one. For discrete data the tie is broken at random. That share is the quantile residual. If the model is right it is uniform on the interval from 0 to 1: any value is as likely as any other. The plot sorts the quantile residuals and sets them against the evenly spaced values a uniform distribution would give. The orange line is the line of equality. Points on the line mean that the simulated data resemble the real data. A curve below the line at the left and above it at the right (an S) means that the data are more spread out than the model allows: too many observations fall in the extreme tails of the model. The reverse S, above the line at the left and below it at the right, means that the data are more tightly packed than the model allows.
cannot: It tests the shape of the whole distribution and says almost nothing about where the model is wrong. Overdispersion, extra zeros and a wrong family all give the same S. A mean that is wrong in a way that averages out (too high at some visits, too low at others) can leave the plot almost straight; the plots by visit and by predicted mean show it. A random-effects variance that is wrong is also seen only in part.

### healthy
title: Points on the line
scenario: q_ok
see: The points follow the diagonal from the lower left corner to the upper right, with small wobbles.
cause: The family, the mean and the random-effects variance are consistent with the data.
try: Nothing. Read the plots by visit and by predicted mean as well, because this one can look good when the mean is wrong.
numbers: q_ks

### over
title: An S shape
scenario: q_over
see: The curve runs below the diagonal at the left, above it at the right and is steep in the middle. The bend is stronger at the left.
cause: The counts vary more than a Poisson model allows (overdispersion): the model expects values near the mean and sees many far from it, mostly zeros and a few large values.
try: Fit a negative binomial model (a family that adds a dispersion parameter), or add an observation-level random effect, and draw the plot again. The dispersion check tells how large the excess is.
numbers: q_ks, q_tails

### zeros
title: An S shape from extra zeros
scenario: q_zero
see: The same S as for overdispersion, with a strong bend at the left: about a third of the points lie in the lowest tenth.
cause: A share of the observations is zero for a reason that the count model does not contain (subjects who cannot respond, a measurement that fails). The zeros are more numerous than the Poisson distribution gives at that mean.
try: Compare the number of zeros with the number the model gives (the zero check). If they differ, use a model with zero inflation or a hurdle; a negative binomial model may take care of part of it.
numbers: q_ks, q_tails

### under
title: A reverse S
scenario: q_under
see: The curve runs above the diagonal at the left, below it at the right and is flat in the middle. The deviation is smaller than in the overdispersed example, and it matters just as much.
cause: The counts vary less than a Poisson model allows (underdispersion): they are bounded above, or are made of a limited number of trials, or an event cannot occur twice close together.
try: A family with a fixed number of trials (binomial) when that is the structure of the data, or a model that allows the variance to be smaller than the mean. A Poisson model gives standard errors that are too large here, so conclusions are on the safe side, but the intervals of the predictions are too wide.
numbers: q_ks, q_mid

### bend
title: Nearly straight with a wrong mean
scenario: q_arch
see: The points follow the line closely, with a slight wobble. Nothing in the plot says that the model is wrong.
cause: The mean in time was modelled as a straight line on the log scale while it rises and falls. Errors in the two directions largely cancel in the distribution of all the residuals.
try: Do not stop at this plot. The quantile residuals by visit show the error (they are far from 0.5 at both ends and in the middle). Add a quadratic term or use time as a factor.
numbers: q_ks, q_visit

## plot:q_hist
title: Histogram of the quantile residuals
checks: The same as the QQ plot, in a form that shows where on the interval from 0 to 1 the residuals pile up.
reading: The quantile residuals are uniform on the interval from 0 to 1 under a correct model, so the histogram, with the density on the vertical axis, is flat at the height of the orange line, 1. Ten bars of equal width each hold a tenth of the values. A bar above the line holds more values than expected, and a bar below it fewer. Values near 0 mean observations lower than the model expected, and values near 1 mean observations higher than expected. The bars wander by chance; with a few hundred observations a bar can be 20 to 30 percent off the line in a good model.
cannot: Like the QQ plot, it shows the shape of the whole distribution, not the cause. With a few dozen observations the bars are too noisy to read, and the discrete nature of counts makes the first and last bars wobble.

### healthy
title: A flat histogram
scenario: q_ok
see: All ten bars are near the orange line at height 1, without a trend.
cause: The model reproduces the distribution of the data.
try: Nothing.
numbers: q_ks, q_tails

### over
title: High at both ends
scenario: q_over
see: The first and the last bars are well above the line, the first much higher, and the bars between them are below it: a U.
cause: Overdispersion: more observations than expected are far below or far above the mean.
try: Use a family with a dispersion parameter (negative binomial) or an observation-level random effect.
numbers: q_tails, q_mid

### zeros
title: A very tall first bar
scenario: q_zero
see: The first bar is about three times the height of the line, the last bar is also above it, and most of the others are below.
cause: Many zeros that the model does not expect. Each zero gets a quantile residual in the lowest tenth.
try: Check the number of zeros against the model (the zero check); add zero inflation or a hurdle part.
numbers: q_tails

### under
title: A hump in the middle
scenario: q_under
see: The bars at both ends are well below the line, the last one very low, and the bars in the middle are above it.
cause: Underdispersion: the data are packed more tightly around the mean than the model expects.
try: Use a family that matches the structure of the data (binomial with a known number of trials), or a model with a variance below the mean.
numbers: q_mid, q_tails

## plot:q_fitted
title: Quantile residuals against the predicted mean
checks: Whether the model fits equally well for small and large predicted means.
reading: The horizontal axis is the rank of the predicted mean: the left side holds the observations with the lowest means, and the right side those with the highest means. The ranks spread the points evenly, whatever the scale. Each point is one quantile residual. The grey dashed lines mark the expected quartiles 0.25, 0.5 and 0.75, and the orange lines are the observed quartiles in ten bins of equal size. If the model is right, the orange lines follow the dashed ones, flat and at the same heights. An orange line that moves away from its dashed line in some part of the plot shows where the model is wrong.
cannot: The predicted mean here is the population-level mean (the random effects are set to zero), so it is a combination of time and covariates, and the plot cannot distinguish between them. With a handful of bins and ties in the predicted means the lines wiggle even in a good model; look for a trend or a clear shift, not for every bump.

### healthy
title: Orange lines on the dashed lines
scenario: q_ok
see: The three orange lines run close to the dashed ones, with small irregular bumps.
cause: The model fits equally well over the whole range of means.
try: Nothing.
numbers: q_bins, q_iqr

### over
title: Orange lines pulled down and apart
scenario: q_over
see: The orange lines lie lower than the dashed ones along the whole plot. The lower line falls well below the dashed line at 0.25, and the median line lies below 0.5. The orange lines are further apart than the dashed ones.
cause: Overdispersion with many zeros: there are more very low residuals than the model expects. The lack of fit does not depend on the size of the mean, so the lines are shifted along their whole length and not tilted.
try: A negative binomial model or an observation-level random effect.
numbers: q_bins, q_iqr

### under
title: Orange lines pressed together
scenario: q_under
see: The lower and upper orange lines lie closer to the median line than the dashed ones do, so that the band between them is narrow.
cause: Underdispersion: the data lie closer to the mean than the model expects.
try: A family with a variance below the mean, or a binomial family when the number of trials is known.
numbers: q_bins, q_iqr

### curve
title: The median line rises and falls
scenario: q_arch
see: The median line starts well below the dashed line at 0.5 (near 0.3), climbs to about 0.5 and above in the middle, and ends below 0.5 again (near 0.3) at the right.
cause: The mean model has the wrong shape in time: it is a straight line on the log scale while the data rise and then fall. Observations with the lowest and highest predicted means are the ones at the first and last visits, where the model predicts too high a value.
try: Add a quadratic term or a spline in time, or treat time as a factor, and draw the plot again.
numbers: q_bins, q_visit

## plot:q_visit
title: Quantile residuals by visit
checks: Whether the model fits equally well at every visit.
reading: The plot has one box per visit. The line in the box is the median, the box covers the middle half of the values and the dots are single observations, spread sideways so that they do not hide each other. The diamond is the mean. Under a correct model the median is 0.5 and the box runs from 0.25 to 0.75 at every visit, and the diamond sits close to the median. A box that is shifted up or down shows that at this visit the model predicts too high or too low a value; a box that is taller or shorter than the others shows that the variance is wrong at this visit.
cannot: The plot does not say whether a shifted visit is a mean problem or a variance problem on its own: the two can look alike. With few observations per visit the boxes are noisy. Visit means in a model with random effects can be shifted by single subjects.

### healthy
title: Boxes at 0.5 with equal height
scenario: q_ok
see: At every visit the box is centred near the horizontal line at 0.5 and its height is about half of the plot, from 0.25 to 0.75. The diamonds lie near the medians.
cause: The model fits every visit.
try: Nothing.
numbers: q_visit, q_iqr

### arch
title: Diamonds below, above, below
scenario: q_arch
see: The diamonds are low at the first and the last visit (about 0.3) and high at the third and the fourth (above 0.6).
cause: The mean model has the wrong shape in time. Where the model predicts too much the residuals are small, where it predicts too little they are large.
try: Add a quadratic term, a spline or time as a factor to the mean model. The QQ plot of the same model is almost straight, so this plot is the one that shows the problem.
numbers: q_visit

### over
title: Tall boxes at every visit
scenario: q_over
see: The boxes are taller than half of the plot at every visit, the dots fill the whole range from 0 to 1 with many at the bottom, and the diamonds are below 0.5 at every visit and almost at the same height.
cause: Overdispersion: the problem does not depend on the visit, so the plots by visit show the same fault everywhere.
try: A model with a dispersion parameter (negative binomial) or an observation-level random effect.
numbers: q_visit, q_iqr

### under
title: Short boxes at every visit
scenario: q_under
see: The boxes are much shorter than half of the plot at every visit, with few dots near 0 and near 1.
cause: Underdispersion: the data lie closer to the mean than a Poisson model expects.
try: A binomial family when the number of trials is known, or a model with a variance below the mean.
numbers: q_iqr

## plot:calibration
title: Calibration of the mean
checks: Whether the average of the observed values agrees with the average the model predicts, over the whole range of predicted means.
reading: The observations are sorted by the predicted mean (random effects at zero) and divided into ten groups of equal size. Each point is one group: the predicted mean on the horizontal axis and the observed mean on the vertical axis; the size of the point is the number of observations. The grey bar is the 95% interval of the observed mean. The orange diagonal is the line where observed and predicted agree. Points on the diagonal, with the diagonal passing through the grey bars, mean that the model gets the average right everywhere.
cannot: It checks the mean only. A model whose variance is wrong, or that has too many zeros, can have a perfect calibration. The groups are made by the predicted mean, so if the predictions hardly differ (a model with a flat trend) all the points sit close together and the plot can say little. Intervals are wide with few observations.

### healthy
title: Points along the diagonal
scenario: q_ok
see: The ten points lie on the diagonal or close to it, and the grey bars cross the diagonal.
cause: The mean model describes the data over the whole range.
try: Nothing. A good calibration does not prove that the variance and the zeros are right; see the dispersion and zero checks.
numbers: q_cal

### curve
title: Points leave the diagonal in an arch
scenario: cal_arch
see: The points at the ends are below the diagonal, those in the middle are above it, and for several groups the diagonal passes outside the grey bar.
cause: The mean in time has the wrong shape (a straight line on the log scale for data that rise and fall).
try: Add a quadratic term or a spline in time, or use time as a factor. The quantile residuals by visit show where in time the model fails.
numbers: q_cal

### blind
title: On the diagonal although the variance is wrong
scenario: q_over
see: The points lie along the diagonal and the bars cross it, as in the healthy example.
cause: The counts are overdispersed, which changes the spread of the values and not their average. A Poisson model gets the mean right and the variance wrong.
try: Do not read the calibration alone: the dispersion check and the quantile residuals show this fault.
numbers: q_cal

## plot:binned
title: Binned residuals
checks: Whether a model for binary data predicts probabilities that agree with the observed shares over the whole range of predicted probabilities.
reading: Single residuals of a binary response are either small or large and tell nothing, so the observations are sorted by the predicted probability and put into bins of about equal size. Each point is one bin: the mean of observed minus predicted on the vertical axis, and the mean predicted probability on the horizontal axis. The dashed lines are two standard errors, wide for small bins. In a correct model about 95% of the points lie between them and show no pattern. A point outside the lines is orange.
cannot: Bins are formed by the predicted probability, so a fault that does not change the predicted probability, such as a wrong shape in time when the predicted probabilities hardly differ, can leave all the points inside the lines. The rule of two standard errors allows about one point in twenty outside in a correct model.

### healthy
title: Points between the dashed lines
scenario: b_ok
see: Almost all points lie inside the dashed lines, with no pattern in their signs.
cause: The predicted probabilities agree with the observed shares.
try: Nothing.
numbers: q_binned

### jump
title: Many points outside, in a pattern
scenario: b_jump
see: Many points lie outside the dashed lines, far more than one in twenty. They are not random: the points on the left and on the right are above zero and a long stretch in the middle is below zero.
cause: The probability makes a jump that the straight line on the logit scale cannot follow (here, a higher probability at the last visit). Observations at the last visit have the highest predicted probabilities but are higher than predicted, and the visits before are lower.
try: Look at the quantile residuals by visit to find the visit. Add time as a factor or a term for the visit that stands out.
numbers: q_binned

### blind
title: Few points outside, without a clear pattern
scenario: b_arch
see: Few points lie outside the dashed lines, without a clear pattern. The plot can still look fairly healthy.
cause: The logit of the probability rises and falls in time, and the model has a straight line. The predicted probabilities hardly differ between visits, so observations of visits that fit badly are mixed together in the same bins and their errors can partly cancel.
try: Plot the residuals by visit as well (quantile residuals by visit) and add a quadratic term if they show a pattern. Do not conclude from this plot alone.
numbers: q_binned

## plot:dispersion
title: Dispersion check
checks: Whether the counts vary as much as the model says they should.
reading: The model simulates many new data sets. For each of them, and for the observed data, the plot computes the sum of squared standardised deviations from the model mean, which grows with the spread of the data. The histogram shows the values for the simulated data sets, the orange line is the observed value. The subtitle gives the ratio of the observed value to the simulated one: 1 for a correct model, above 1 for overdispersion (more variation than the model allows) and below 1 for underdispersion. When the orange line is far in the right tail of the histogram, the data are overdispersed. The conditional ratio in the subtitle uses the random effects as estimated and is more sensitive.
cannot: The check does not say why the data vary too much (a wrong family, missing covariates, extra zeros, clustering that is not in the model). With few observations the histogram is wide and the check weak. The p-value of the simulation can only be as small as the number of simulations allows, 0.008 for 250.

### healthy
title: The orange line in the middle of the histogram
scenario: q_ok
see: The orange line lies inside the histogram, near its centre.
cause: The variance of the data agrees with the model.
try: Nothing.
numbers: q_disp, q_cdisp

### over
title: The orange line to the right of the histogram
scenario: q_over
see: The orange line lies far right of the simulated values, with a ratio of about 2.
cause: Overdispersion: the counts vary much more than a Poisson model allows.
try: A negative binomial model, or an observation-level random effect; check that the dispersion ratio goes to about 1.
numbers: q_disp, q_cdisp

### under
title: The orange line to the left of the histogram
scenario: q_under
see: The orange line lies left of nearly all the simulated values, with a ratio of about a half.
cause: Underdispersion: the counts are bounded or have a limited number of trials, so they vary less than a Poisson model says.
try: A binomial family with a known number of trials, or a model that allows a variance below the mean.
numbers: q_disp, q_cdisp

### zeros
title: A weak signal that the conditional ratio sharpens
scenario: q_zero
see: The orange line lies to the right of the middle of the histogram, but still within its range; the ratio is clearly above 1 without being convincing on its own.
cause: Extra zeros inflate the spread, but a Poisson distribution with many zeros has a variance that is large to begin with, so the global check lacks power. The conditional ratio, which does not allow new random effects, is far above 1.
try: Read the conditional ratio and the zero check, then use a model that allows for the zeros.
numbers: q_disp, q_cdisp

## plot:zeros
title: Zero count check
checks: Whether the model gives as many zero counts as the data have.
reading: The model simulates many new data sets and counts the zeros in each. The histogram shows these numbers, the orange line the number of zeros in the data. The subtitle gives the ratio of the observed to the simulated mean and the p-value of the simulation. An orange line far in the right tail means more zeros than the model can produce, far in the left tail fewer.
cannot: It does not say why the number of zeros is wrong. Too many zeros come from overdispersion as well as from a separate zero process, and the check cannot tell them apart. The p-value cannot be below the resolution of the simulation, 0.008 for 250 data sets.

### healthy
title: The orange line inside the histogram
scenario: q_ok
see: The orange line lies among the simulated values.
cause: The model produces about as many zeros as the data have.
try: Nothing.
numbers: q_zeros

### excess
title: The orange line far to the right
scenario: q_zero
see: The orange line is far to the right of the histogram: about three times the number of zeros that the model gives.
cause: A share of the observations is zero for a reason the count model does not contain, or the counts are overdispersed.
try: Fit a negative binomial model first and check the zeros again; if too many remain, use a model with zero inflation or a hurdle.
numbers: q_zeros

### overdispersed
title: The same excess, from overdispersion
scenario: q_over
see: The orange line is again far to the right, at about three times the simulated number.
cause: There is no separate process: a Poisson model of overdispersed counts gives too few zeros, as it gives too few of the large values.
try: A negative binomial model, which allows more zeros and large values together, and then check again. The dispersion check shows the overdispersion.
numbers: q_zeros, q_disp

### few
title: The orange line far to the left
scenario: q_under
see: The orange line is to the left of the histogram, at about half of the simulated number.
cause: The counts vary less than a Poisson model allows, so the model gives more zeros than the data have.
try: A family with a variance below the mean, or a binomial family when the number of trials is known.
numbers: q_zeros
