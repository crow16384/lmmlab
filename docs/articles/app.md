# The application

The application is the wizard with buttons: the same steps, the same
functions, the same journal. It is started from the RStudio menu
*Addins* (*lmmlab: model builder*) or from the console:

\
[`lmm_run`](../reference/lmm_app.md)`(``)``                 ``# the data frames of the R session, a file or an example are offered`\
[`lmm_run`](../reference/lmm_app.md)`(``data ``=`` ``Loblolly``)``  ``# start with a data frame`\
[`lmm_run`](../reference/lmm_app.md)`(``viewer ``=`` ``"pane"``)``  ``# in the Viewer pane of RStudio instead of a window`

It needs the packages `shiny` and `bslib`. They are suggested, so the
analysis functions work without them; the application says which package
is missing and how to install it. A newly installed package adds its
addins to the menu after RStudio is restarted.

## The tabs

Start with **Analysis goal**. Record the analysis question, the intended
interpretation and the available time scale. After saving, the Data tab
shows a suggested route through the analysis.

1.  **Data.** Choose a data frame of the R session, a file (csv, tsv,
    txt, rds or xpt) or an example. A preview shows what will be used.
    **Restore a session** reopens a saved journal.
2.  **Roles.** The roles are proposed from the data and can be changed:
    response, subject, visit factor, numeric time, group, baseline,
    covariates. The findings (errors, warnings and notes with their
    codes) appear next to the controls; an error blocks the next step.
3.  **Model.** The response family, the link, the estimation method and
    the mean model. The specification is shown as a fixed-effects
    formula for each design. Open **Specification details** for the
    defaults.
4.  **Structures.** Tick the covariance structures to try. Clicking a
    name shows its explanation: formula, number of parameters, when to
    use it, what to watch for. The candidate list shows what was kept
    and why anything was dropped. You can apply the editable **Starter
    set** before building the candidates. Open **Step-by-step examples:
    visit and time** for five separate model guides and a comparison.
5.  **Plan and fit.** The plan previews the engines, observation counts
    and exclusions. Select a common cohort to use the intersection of
    eligible rows. **Design checks** shows participant counts for a
    planned fit, including pairs with a selected reference visit. With
    `callr` installed, plans of ten fits or more run in the background.
    Stop fitting at any time and rerun the same plan to resume from
    completed jobs in this app session.
6.  **Compare and select.** The criterion and the corridor, a plot of
    the candidates, the table, and the chosen model with its standalone
    code. When the ranking has several groups, **Comparison groups**
    shows which model or sample conditions separate them.
7.  **Diagnose.** The plots defined for the model, each with a note on
    how to read it, and the summary.
8.  **Atlas of structures.** Choose a structure and move its parameters;
    the covariance and correlation matrices and the decay of the
    correlation follow. A combination of values that is not a valid
    covariance matrix is reported with the reason.
9.  **Script and export.** The analysis as an R script, the session
    journal for replay, and an export to a folder. After diagnostics,
    save your reason for choosing the model and download **Decision
    report (.html)**.

The [visit and time
walkthrough](component-times.html#build-the-models-in-the-gui) uses a
built-in example and gives the exact inputs for each model, from
**Data** to **Compare and select**. The discrete and continuous residual
models each have their own guide. A separate guide compares them in one
plan.

### Roles and the fixed-effects formula

When **Fixed-effects formula** is empty, the app builds the formula from
the assigned roles and the interaction controls. A formula you enter
explicitly defines the fixed effects, including interactions. For
example, in `Y ~ BASE * VISIT + ACTARM * VISIT + TIMEDEV`, the term
`ACTARM * VISIT` allows treatment differences to vary by visit. You can
also set **Roles → Group (treatment, exposure)** to `ACTARM` to enable
diagnostic profiles by treatment arm. Keep the explicit formula as
entered.

### Use the panels as a sequence, not a scorecard

Verify the engine, fitted structure and estimation method before
comparing panels. A dispersion histogram for a count GLMM and a
covariance heatmap for a Gaussian MMRM answer different questions even
if they look equally reassuring. Start with profiles and residuals
versus fitted values to check the mean; then inspect visit spread and
covariance differences before interpreting the Gaussian Q–Q plot. For a
random-effects fit, examine predicted coefficients and subject influence
separately. For count models, compare the observed statistic with the
simulated reference, and read the conditional Pearson check as a
separate, one-sided screen for excess dispersion, not as evidence of
underdispersion when its ratio is below one.

In the Atlas, compare matrices at the same times and outcome scale. A
constant correlation can produce different covariances when visit SDs
differ. Invalid parameter combinations are informative: pairwise
plausible entries do not necessarily form a positive-definite joint
matrix. The Atlas illustrates assumptions; it does not estimate
parameters or compare fitted models.

For the diagnostic calculations and interpretation, see
[`vignette("mmrm-trial")`](../articles/mmrm-trial.md),
[`vignette("random-slopes")`](../articles/random-slopes.md) and
[`vignette("spatial-structures")`](../articles/spatial-structures.md).

## The application builds the scripting analysis

The analysis steps call
[`lmm_session_do()`](../reference/lmm_session.md), so the GUI builds a
reproducible session:

\
`s`` ``<-`` `[`lmm_session`](../reference/lmm_session.md)`(``Loblolly``, ``"Loblolly"``)`\
`s`` ``<-`` `[`lmm_session_do`](../reference/lmm_session.md)`(``s``, ``"roles"``, response ``=`` ``"height"``, subject ``=`` ``"Seed"``, time_cont ``=`` ``"age"``)`\
`s`` ``<-`` `[`lmm_session_do`](../reference/lmm_session.md)`(``s``, ``"model"``, family ``=`` ``"gaussian"``)`\
[`cat`](https://rdrr.io/r/base/cat.html)`(`[`lmm_session_script`](../reference/lmm_session.md)`(``s``)``, sep ``=`` ``"\n"``)`\
`#> # lmmlab analysis script. Data: Loblolly (hash 607ea4cc).`\
`#> # Built with R 4.6.2, lmmlab 0.1.0, nlme 3.1.173, mmrm 0.3.19, lme4 2.1.0, glmmTMB 1.1.15.2.`\
`` #> # `data` must be that data frame. ``\
`#> library(lmmlab)`\
`#> `\
`#> study <- lmm_data(data, name = "Loblolly")`\
`#> study <- lmm_roles(study, response = "height", subject = "Seed", time_cont = "age")`\
`#> spec <- lmm_spec(study, family = "gaussian")`

The last tab shows exactly this text for the analysis built in the
application, and the journal can be loaded again with
[`lmm_session_load()`](../reference/lmm_session.md). Changing an earlier
step drops the results that depend on it, as in the API.

## Save and restore a session in the app

1.  In **Script and export**, click **Session journal (.rds)**. Tick
    **Include the analysis data in the journal** before downloading if
    you want to open the file without supplying the data separately.
2.  In **1 Data → Restore a session**, select the downloaded `.rds`
    file.
3.  Under **Data for replay**, select **Data included in the journal**
    if you saved the data. For an older journal or a download without
    data, choose the original data frame, file or example under
    **Source**, then select **Data selected under Source**. If the
    original data are already active, choose **Data currently in use**.
4.  Click **Restore session**. The app verifies the data and rebuilds
    the saved steps, including any fits and diagnostics. It opens the
    tab where you can continue. If the file or data do not match, you
    can correct the choice and retry while the current analysis stays
    open.

## The atlas without the application

The matrices of the atlas are those of
[`lmm_cov_matrix()`](../reference/lmm_cov_matrix.md):

\
`theta`` ``<-`` `[`c`](https://rdrr.io/r/base/c.html)`(``2``, ``0.6``)``                              ``# standard deviation, correlation`\
[`lmm_cov_matrix`](../reference/lmm_cov_matrix.md)`(``"AR1"``, ``theta``, times ``=`` ``1``:``4``)`
