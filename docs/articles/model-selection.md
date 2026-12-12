# Step-by-step model selection in lmmlab

This guide describes a practical workflow for building a longitudinal
model in the [`lmm_run()`](../reference/lmm_app.md) graphical
application. It is intended for repeated-measures analysis, not for
selecting a model solely by the smallest information criterion. Begin
with the research question and data structure; apply comparison criteria
only after the mean model, family, and analysis sample have been
specified appropriately.

## Overview

1.  Define the estimand and target population.
2.  Check the data and assign variable roles.
3.  Choose the response family and specify the mean model.
4.  Choose a scientifically plausible set of covariance structures.
5.  Check the plan and ensure models being compared use the same sample.
6.  Fit models and review each fit’s status.
7.  Compare only comparable models, then select and justify one.
8.  Review diagnostics; revisit the mean, family, or structure if
    needed.
9.  Save the session journal, script, and results.

Tab names below match the current English-language GUI.

## 1. Analysis goal: define the question

In **Analysis goal**, record the analysis goal, primary hypothesis,
effect interpretation, and available representation of time. After
saving, a suggested workflow appears on **Data**. These questions help
identify the settings needed for your analysis.

- Which effect is of interest: an average group difference over the full
  period, a difference in trajectories, change from baseline,
  prediction, or association?
- What is the target population: a population-average response or a
  conditional effect for a typical participant given their random
  effects?
- What are the observational and clustering units? Are participants
  nested within centers or clinics?
- How is time measured: scheduled visits, actual numeric time, or both?
- Which covariates are prespecified by protocol or subject-matter
  knowledge? Which interactions are needed to interpret the effect?
- Which missing-data mechanism is plausible, and does visit availability
  differ between groups?

Define the primary estimand and a reasonable set of sensitivity analyses
before starting. Do not try every available combination merely because
the interface lets you select them all.

## 2. Data: load and check the data

1.  Open the app through RStudio Addins → **lmmlab: model builder**, or
    call [`lmm_run()`](../reference/lmm_app.md) in the console.
2.  On **1 Data**, select a data frame from the current R session, a
    file, or a built-in example.
3.  Click **Use these data** and inspect the preview.
4.  Ensure each row represents one participant measurement at one time
    point. Check that participant-visit keys are unique, and verify
    units and category coding.
5.  Check for missing values in the outcome, time, group, and
    covariates. Determine whether an absent row means a missed visit
    rather than a zero outcome.
6.  Make sure numeric columns are truly numeric, categorical variables
    are not inadvertently treated as numeric codes, and participant IDs
    are not used as predictors.

If the source table has multiple rows per participant and visit, decide
in advance how to aggregate them or define an additional observational
level. The app does not replace data preparation or subject-matter
review.

## 3. Roles: assign roles and review notices

The app suggests roles based on column names and types. This is a
heuristic, not confirmation of a variable’s meaning. On **2 Roles**,
assign and verify:

- **Response** — the outcome being modeled.
- **Subject** — the participant identifier for repeated measurements.
- **Visit factor** — a visit factor when separate means are needed at
  each scheduled visit.
- **Numeric time** — actual numeric time when intervals, a linear trend,
  random slope, or spatial correlation matter.
- **Group (treatment, exposure)** — a group/exposure constant within
  participant, for group profiles and interactions with time.
- **Baseline** — the pre-observation value, if used as a covariate.
- **Covariates** — other prespecified predictors.
- **Ignored variables** — columns that should not be considered when
  suggesting roles.

If both scheduled visit and actual numeric time are available, assign
both. This allows separate visit means and correlation based on actual
time distances. Visit categories and numeric intervals answer different
questions; do not choose a time representation merely because it is
convenient.

Read the errors, warnings, and notes next to the controls. Errors block
the next step. Interpret warnings about few participants, sparse visits,
and missingness in the context of the design rather than simply
dismissing them. Verify that group is constant within participant and
visits are correctly ordered.

## 4. Model: specify the mean before the covariance

On **3 Model**, define the outcome distribution and its conditional or
population mean.

### Choose a family

- Continuous outcome with approximately symmetric errors: start with
  **Gaussian**.
- Binary outcome: **Binomial**; check whether it is represented as 0/1
  or as events out of trials.
- Event counts: consider **Poisson**, or **Negative binomial** when
  overdispersed.
- Positive, skewed continuous outcome: consider **Gamma**.
- Proportion strictly between 0 and 1: consider **Beta**; exact zeros
  and ones require a separate data and modeling decision.

A response-type hint is useful but does not choose the family
automatically. Check the value range, frequency of zeros and ones,
relation between spread and mean, and scientific meaning of the link. In
non-Gaussian mixed models, coefficients are conditional on random
effects; they are not the same as marginal population-average effects.

### Specify the fixed-effects part

Choose how time enters the mean:

- **Visit factor** gives a separate mean at each visit and is usually
  natural for a limited set of scheduled visits.
- **Numeric time** specifies a trend (linear by default) and is
  appropriate when numeric intervals are meaningful and a smoother
  trajectory is plausible.

Include **Group-by-time** when the group effect may change over time or
the scientific question concerns differences in trajectories. Without
this interaction, the model assumes a common group shift at every visit.
With it, interpret group effects at specific visits using the
corresponding contrasts, not just the group main-effect coefficient.

Add baseline and prespecified covariates. **Baseline-by-time
interaction** allows the baseline effect to vary by visit; include it
when required by the analysis plan or scientific hypothesis. Avoid
automatically including every available column.

If you enter a **Fixed-effects formula** manually, it becomes the
complete fixed-effects specification. Ensure it contains all required
main effects and interactions: automatic role settings will not add
terms to it. Random effects and residual structures are specified
separately.

For Gaussian models, retain **REML** when comparing covariance
structures with the same fixed-effects part. Choose **ML** when
comparing models with different fixed effects. Do not rank different
mean formulas directly using REML criteria. Change the estimation method
here and click **Apply model**.

Before proceeding, review the printed specification: family, link,
formula, time term, estimation method, and applied defaults. Correct
anything that does not match the analysis plan.

## 5. Structures: choose plausible candidates

The **4 Structures** tab distinguishes Gaussian models by how they
represent within-subject dependence:

- **Marginal** specifies repeated-measures covariance directly through a
  residual R structure. This is a common route for MMRM with categorical
  visits.
- **Random effects** represents between-participant variation through
  random effects G and assumes conditionally independent residuals. This
  is natural for random-intercept/slope models and generalized mixed
  models.
- **Random effects with a residual structure** includes both G and R. It
  is more flexible but may be redundant or difficult to identify; use it
  when there is a rationale for separating these sources of variation.

In Gaussian models, these approaches can represent similar marginal
covariance using different parameters. Similar fit does not prove that
the G and R components are individually well identified.

### Narrow the structure list

Review each structure’s description, parameter count, applicability, and
limitations. Start with a small set spanning plausible dependence
patterns:

| Pattern | Candidates to consider | Main caveat |
|----|----|----|
| Independent measurements with common variance; baseline model | `VC` | Does not account for within-subject correlation; usually only a starting point for repeated measures. |
| Common positive correlation between any pair of visits | `CS` or random intercept `RI` | Does not represent weakening association with increasing visit distance. |
| Correlation decays with lag for equally spaced visits | `AR1` | Uses visit-index steps; ignores unequal actual intervals. |
| Unequal actual time intervals | `SP_EXP` or another spatial structure | Requires valid numeric time; unequal intervals and missingness affect row availability. |
| Variance differs by visit | `CSH`, `ARH1`, `TOEPH`, `DIAG_HET` | Flexible variances need more information at each visit. |
| Short series, enough participants, unknown correlation form | `UN` | Has p(p+1)/2 parameters; sparse data can cause instability or convergence failures. |
| Lag correlation not described by a simple geometric decay | `TOEP`, `ANTE1` | Requires more parameters and data support than `AR1`. |
| Participant-specific longitudinal growth | Random slope `RI_SLOPE` or `RI_SLOPE_COR` | Requires sufficient within-participant time information; correlated intercepts and slopes are harder to estimate. |

This table is a guide to hypotheses, not an automatic selection
algorithm. Consider the number of visits and participants, measurement
density, actual intervals, and scientific meaning of parameters. With
few participants, prefer constrained structures and treat more flexible
ones as sensitivity analyses.

Select only the needed **Model spaces** and structures. For non-Gaussian
outcomes, random-effects structures are available; residual R structures
are not supported for them in this interface. For a random slope, set
the relevant time in **Time and variance by model component**. Link
spatial correlation to actual numeric time, not automatically to visit
index.

Click **Build the candidate list** and check that the requested
structures are present, why others were excluded (for example, unequal
visit grids or unsupported engines), which engines support each
structure, and whether the candidate grid is too large.

The GUI can retain structures based on equally spaced visits through
**Keep the selected**. Do so only when that assumption is substantively
reasonable, not merely to bypass a warning.

## 6. Plan and fit: check comparability before fitting

On **5 Plan and fit**, configure engines:

- **The first engine that supports each candidate** reduces the number
  of fits and is suitable for an initial analysis.
- **Every supporting engine** can check reproducibility for Gaussian
  models, but increases the number of runs.
- **Choose the engines** limits analysis to one or more prespecified
  engines.

Different engines may not support the same structures. Do not conclude
that a model is worse simply because a particular engine does not
support it. Cross-engine comparison is permitted separately for Gaussian
models when pooling is enabled and likelihood consistency is checked;
non-Gaussian comparison groups remain within engine.

Review the plan before running:

1.  Number of models and maximum optimizer attempts.
2.  Available observations and participants for each fit, where shown.
3.  Reasons rows are excluded and whether all model variables are
    available.
4.  For covariance comparisons with missing data, consider **Use the
    same eligible observations for all fits**, unless the intersection
    makes the sample unacceptably small. This makes criterion
    differences reflect model structure rather than different rows.

If the common sample is substantially smaller, identify which candidate,
predictor, or time column causes missingness. Information criteria do
not provide a clean comparison of structures when models use different
observations. Check missingness especially carefully for spatial time
variables.

Click **Run fits**. Large plans may run in the background; you can stop
and resume the same plan. Review every fit status:

- `ok` — no explicit fit warning.
- `warning` — can be ranked, but read the warning.
- `singular` — estimates reached a boundary or the structure may be
  redundant.
- `nonconverged` — the optimizer did not confirm convergence.
- `error` — the model did not fit.

Do not automatically include `singular` or `nonconverged` fits in a
justified selection. Review warnings, parameter counts, and estimates;
simplify the structure or change scaling or estimation only for a clear
reason. A failed fit is not evidence against a scientific hypothesis.

## 7. Compare and select: interpret groups and criteria

On **6 Compare and select**, choose an information criterion and click
**Compare**.

- **BIC** penalizes complexity more strongly and is the default.
- **AIC** is more oriented toward predictive adequacy in the asymptotic
  sense.
- **AICc** adjusts AIC for finite samples and can be useful when the
  sample is small relative to the number of estimated parameters.

No criterion checks whether the mean, family, missing-data mechanism, or
clinical importance is appropriate. Prespecify the primary criterion; do
not choose one after seeing results to obtain a preferred answer. Other
criteria can be reported as sensitivity analyses.

Models are ranked separately within groups of comparable fits. Within a
group, family, link, estimation method, fixed-effects part, treatment of
time, analysis rows, and engine must agree (except for permitted pooling
of Gaussian models). If the table shows multiple groups, inspect their
descriptions; criteria across groups are not directly ranked. To compare
different mean formulas meaningfully, fit them with ML and ensure the
sample and other conditions match; this may require a separate analysis
cycle.

Interpret the table as follows:

- **criterion** — selected criterion value; smaller is better only
  within one comparison group.
- **delta** — difference from the minimum in that group. Small
  differences indicate weak discrimination by the data, not proven
  equivalence.
- **weight** — relative support among candidates included in the group;
  it depends on the candidate set and is not the probability that a
  model is true.
- **corridor** — a conditional zone near the minimum (2 units by
  default), not a test. Treat several candidates inside it as similar
  under this criterion.
- **npar_cov** — number of covariance parameters, showing the cost of
  flexibility.
- **recommended** — automatic criterion leader, not a final scientific
  decision.
- **equivalent** — candidates representing the same model according to
  computed characteristics; do not treat them as independent evidence.

The table may also show likelihood-ratio tests for nested structures.
These address the narrow question of added parameters; variance
parameters on a boundary require adjustment, and some comparisons do not
support the test. Do not substitute these p-values for diagnostics or
the prespecified primary criterion.

Choose a model within the relevant group by considering together:
scientific plausibility; fit quality and convergence; the minimum
criterion and `delta`, not rank alone; parsimony and estimate stability
among close candidates; and the analysis goal and usefulness of the
resulting estimates and contrasts.

If several candidates lie in the corridor, prefer the simpler, more
stable structure unless the more complex model improves important
diagnostics or conclusions. Record why the automatic leader was accepted
or rejected and which alternatives were used for sensitivity analysis.

## 8. Diagnose: check questions in order

On **7 Diagnose**, select the group and model you intend to interpret
and click **Diagnose**. Leave-one-subject-out analysis may refit the
model many times and can be costly with many participants.

Review diagnostics in this order:

1.  **Mean and functional form.** Check residuals against fitted values
    and profiles by visit and group. Trends, curvature, or differing
    group trajectories suggest revisiting fixed effects—for example,
    adding an interaction, nonlinearity, or changing the time
    representation.
2.  **Spread.** Check whether residual scale differs by visit, group, or
    fitted-value range. Changing spread may call for heterogeneous
    variance, a transformation, or another family.
3.  **Within-subject dependence.** For Gaussian models, inspect observed
    and model covariance, correlation, autocorrelation, and variograms.
    Systematic differences may indicate a poor R or G structure. Compare
    matrices at the same visits and outcome scale.
4.  **Residual distribution.** Review the QQ plot and distribution of
    decorrelated residuals after checking the mean and covariance;
    interpret extreme points in light of sample size.
5.  **Random effects and influence.** For random-effects models, inspect
    predicted effects and subject deletion separately. A few influential
    participants call for data checks and sensitivity analysis, not
    automatic exclusion.
6.  **Non-Gaussian models.** Use simulation-based residual checks for
    calibration, outliers, and distributional form. For counts,
    interpret conditional Pearson dispersion as a one-sided check for
    overdispersion; a value below one does not establish
    underdispersion.

Diagnostics do not produce a single winner. If a problem is found,
formulate a hypothesis, change the relevant component, rebuild the plan,
and repeat comparisons using comparable observations. Changing the mean
requires reassessing covariance; changing covariance may alter residual
diagnostics. A previously selected model does not validate a revised
specification.

For explanations of individual plots, open **Atlas of diagnostics** or
use [`vignette("diagnostics-atlas")`](../articles/diagnostics-atlas.md).
**Atlas of structures** illustrates consequences of specified
parameters; it does not estimate them from data or select a structure.

## 9. Script and export: document the decision

Open **Script and export** and save:

- the full analysis script, recording roles, formula, candidates, plan,
  and criteria;
- the `.rds` session journal to preserve the analysis workflow;
- a **Decision report (.html)** after diagnosis. Enter the rationale in
  **Reason for choosing this model**, click **Save reason**, then
  download;
- tables and selected diagnostic plots for the report.

Before sharing results, confirm that the script reproduces the selected
model, the journal uses data with the same contents, and the final
report names the primary criterion, comparison group, sample, fit
status, and reasons for the final choice.

## Common pitfalls

- Selecting every structure and accepting the winner without checking
  its assumptions.
- Comparing different fixed-effects formulas using REML, or models
  fitted to different rows.
- Treating the minimum BIC as proof that a model is true or an effect is
  important.
- Mixing marginal repeated-measures and random-effects models without
  explaining the target estimand.
- Ignoring group-by-time interaction when the question concerns
  differences in trajectories.
- Choosing a complex unstructured matrix with few participants or sparse
  visits just because it is flexible.
- Interpreting nonconvergence or lack of engine support as a negative
  scientific result.
- Interpreting coefficients before checking the mean, variance,
  covariance, and influential observations.

## Useful GUI checks

- In **Model**, inspect **Fixed-effects formula** for each model type.
  In **Automatic** mode, switching to random effects may change how time
  is represented in the mean formula.
- In **Structures**, review the assumptions of the **Starter set**.
  After applying the suggestion, you can change selections before
  building the candidate list.
- In **Plan and fit → Design checks**, inspect participant counts in
  cells and visit pairs. The GUI flags zero support and shows losses
  when using a common sample.
- In **Compare and select → Comparison groups**, check why models were
  split by formula, estimation method, analysis rows, or engine.
- Use **Treatment contrasts** to inspect prespecified group comparisons
  after fitting. Interpret contrasts in the context of the selected
  model and time points; they do not replace model selection or
  diagnostics.
