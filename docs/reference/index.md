# Package index

## Package

- [`lmmlab`](lmmlab-package.md) [`lmmlab-package`](lmmlab-package.md) :
  lmmlab: deterministic model selection for longitudinal mixed models

## Application

The Shiny application and its RStudio addins.

- [`lmm_app()`](lmm_app.md) [`lmm_run()`](lmm_app.md)
  [`lmm_addin()`](lmm_app.md) [`lmm_addin_atlas()`](lmm_app.md) :
  Interactive application

## Data and roles

- [`lmm_data()`](lmm_data.md) : Wrap a data frame for longitudinal
  modelling
- [`lmm_propose_roles()`](lmm_propose_roles.md) : Propose roles from
  column names and types
- [`lmm_roles()`](lmm_roles.md) : Assign variable roles
- [`lmm_issues()`](lmm_issues.md) : Issues of a study
- [`lmm_has_errors()`](lmm_has_errors.md) : Does an issue table contain
  errors?
- [`lmm_response_type()`](lmm_response_type.md) : Classify a response
  vector and propose model families
- [`lmm_time_deviation()`](lmm_time_deviation.md) : Prepare the
  difference between actual and planned visit time

## Specification

- [`lmm_spec()`](lmm_spec.md) : Model specification
- [`lmm_spec_engines()`](lmm_spec_engines.md) : Engines that can fit a
  specification
- [`lmm_family_list()`](lmm_family_list.md) : Registered response
  families
- [`lmm_code()`](lmm_code.md) : Generate R code for a specification

## Covariance structures

The registry of residual and random-effect structures, and their
matrices.

- [`lmm_cov()`](lmm_cov.md) : Covariance structure specification

- [`lmm_cov_list()`](lmm_cov_list.md) : List registered covariance
  structures

- [`lmm_ranef_list()`](lmm_ranef_list.md) : Registered random-effect
  (G-side) structures

- [`lmm_cov_npar()`](lmm_cov_npar.md) :

  Number of covariance parameters at `p` time points

- [`lmm_cov_start()`](lmm_cov_start.md) : Deterministic admissible start
  values

- [`lmm_cov_matrix()`](lmm_cov_matrix.md) : Build a covariance matrix

- [`lmm_cov_matrices()`](lmm_cov_matrices.md) : Per-subject covariance
  matrices of a fit

- [`lmm_cov_nested_in()`](lmm_cov_nested_in.md) :

  Structures that contain `id` as a special case

## Candidates and fits

- [`lmm_candidates()`](lmm_candidates.md) : Candidate model grid
- [`lmm_plan()`](lmm_plan.md) : Fitting plan: which fits will run
- [`lmm_fit()`](lmm_fit.md) : Fit a specification with one engine
- [`lmm_fit_ladder()`](lmm_fit_ladder.md) : Fit with a deterministic
  optimizer ladder
- [`lmm_fit_all()`](lmm_fit_all.md) : Fit every job of a plan
- [`lmm_fit_table()`](lmm_fit_table.md)
  [`lmm_get_fit()`](lmm_fit_table.md) : Result table and single fits of
  a fit set

## Comparison and selection

- [`lmm_compare()`](lmm_compare.md) : Compare the fits of a fit set
- [`plot(`*`<lmm_compare>`*`)`](plot.lmm_compare.md) : Dot plot of the
  criterion differences of a comparison
- [`lmm_select()`](lmm_select.md) : Choose a model: the recommendation
  and a manual choice, side by side
- [`lmm_coef()`](lmm_coef.md) : Coefficient table of a fit
- [`lmm_vcov()`](lmm_vcov.md) [`lmm_ranef()`](lmm_vcov.md) :
  Fixed-effect covariance matrix and random-effect predictions of a fit
- [`lmm_visit_contrast()`](lmm_visit_contrast.md) : Treatment contrast
  at one MMRM visit
- [`lmm_treatment_contrast()`](lmm_treatment_contrast.md) : Compare two
  treatment groups in a fitted model
- [`lmm_residuals()`](lmm_residuals.md) : Residuals of a fit

## Diagnostics and plots

- [`lmm_diagnose()`](lmm_diagnose.md) : Diagnostics of a fitted model
- [`lmm_plot()`](lmm_plot.md) [`lmm_plots()`](lmm_plot.md)
  [`plot(`*`<lmm_diagnosis>`*`)`](lmm_plot.md) : Diagnostic plots
- [`theme_lmmlab()`](theme_lmmlab.md) : Plot theme of lmmlab

## Wizard and sessions

- [`lmm_wizard()`](lmm_wizard.md) : Console wizard
- [`lmm_back()`](lmm_back.md) [`lmm_quit()`](lmm_back.md)
  [`lmm_default()`](lmm_back.md) : Navigation answers for scripted
  prompts
- [`lmm_prompt_script()`](lmm_prompt_script.md)
  [`lmm_prompt_preset()`](lmm_prompt_script.md)
  [`lmm_prompt_console()`](lmm_prompt_script.md) : Prompt back ends of
  the wizard
- [`lmm_session()`](lmm_session.md) [`lmm_session_do()`](lmm_session.md)
  [`lmm_session_journal()`](lmm_session.md)
  [`lmm_session_replay()`](lmm_session.md)
  [`lmm_session_save()`](lmm_session.md)
  [`lmm_session_load()`](lmm_session.md)
  [`lmm_session_script()`](lmm_session.md) : Analysis session, journal
  and replay
