# Shiny application ----------------------------------------------------------------------------
# The app is a thin layer over lmm_session(): every control collects arguments and calls
# lmm_session_do(), so the analysis it builds is the same journal as the one of the console wizard and
# can be exported as an R script (lmm_session_script()). Nothing is computed here that the API cannot
# compute. shiny and bslib are suggested packages, checked when the app starts.

.app_pkgs <- c("shiny", "bslib")

.app_check <- function(pkgs = .app_pkgs) {
  miss <- pkgs[!vapply(pkgs, requireNamespace, NA, quietly = TRUE)]
  if (length(miss)) {
    .abort(sprintf("The app needs the package%s %s. Install %s with install.packages(%s).",
                   if (length(miss) > 1L) "s" else "", paste(miss, collapse = " and "),
                   if (length(miss) > 1L) "them" else "it", paste0("c(", paste0("\"", miss, "\"", collapse = ", "), ")")),
           "lmmlab_missing_pkg")
  }
  invisible(TRUE)
}

.app_steps <- data.frame(
  id = c("data", "roles", "model", "structures", "plan", "fit", "compare", "select", "diagnose"),
  label = c("Data", "Roles", "Model", "Structures", "Plan", "Fit", "Compare", "Select", "Diagnose"),
  state = c("study0", "study", "spec", "cands", "plan", "set", "cmp", "sel", "diag"),
  stringsAsFactors = FALSE)

# Small HTML helpers --------------------------------------------------------------------------
.fmt_cell <- function(v) {
  if (length(v) != 1L || is.na(v)) return("")
  if (is.numeric(v)) return(if (v != 0 && abs(v) < 1e-3) formatC(v, format = "e", digits = 1L) else format(round(v, 3L), nsmall = 0L))
  as.character(v)
}

.html_table <- function(df, cls = "table table-sm table-striped lmm-table", highlight_zero = NULL) {
  tg <- shiny::tags
  if (is.null(df) || !nrow(df)) return(NULL)
  tg$div(class = "table-responsive", tg$table(class = cls,
    tg$thead(tg$tr(lapply(names(df), tg$th))),
    tg$tbody(lapply(seq_len(nrow(df)), function(i) tg$tr(lapply(names(df), function(column) {
      value <- df[[column]][i]
      tg$td(class = if (column %in% highlight_zero && isTRUE(value == 0)) "table-warning fw-bold",
            .fmt_cell(value))
    }))))))
}

.alert <- function(text, type = "info") shiny::tags$div(class = paste0("alert alert-", type, " py-2"), text)

.printed <- function(x) paste(utils::capture.output(print(x)), collapse = "\n")

.app_design_names <- c(marginal = "Marginal", ranef = "Random effects", mixed = "Random effects with residual correlation")

.app_mean_preview <- function(study, spec, args) {
  designs <- if (spec$family == "gaussian") names(.app_design_names) else "ranef"
  times <- vapply(designs, function(design) .mean_time(study$roles, design, args$time), "")
  formulas <- vapply(times, function(time) {
    .mean_formula(study$roles, names(study$data_obj$data), time, args$fixed,
                  spec$fixed$interaction, spec$fixed$baseline_by_time)$formula
  }, "")
  shiny::tagList(
    if (is.null(args$fixed) && length(unique(times)) > 1L)
      .alert(shiny::tagList(
        "With Automatic, the marginal mean estimates a separate mean at each visit using ",
        shiny::tags$code(study$roles$time_cat),
        ". Models with random effects use a linear trend in ",
        shiny::tags$code(study$roles$time_cont),
        ". To keep visit-specific means across all designs, choose As a visit factor and apply the model.")),
    .html_table(data.frame(Design = unname(.app_design_names[designs]), "Fixed-effects formula" = formulas,
                           check.names = FALSE)))
}

.app_structure_args <- function(space, resid, ranef, component) {
  cl <- lmm_cov_list()
  args <- list(space = space)
  if (any(space %in% c("marginal", "mixed"))) {
    if (length(resid) < nrow(cl)) args$resid <- resid
    args$variance_by <- component$variance_by
    spatial <- intersect(resid, cl$id[cl$requires == "time_coordinate"])
    if (length(spatial) && !is.null(component$correlation_time)) {
      args$correlation_time <- stats::setNames(rep(component$correlation_time, length(spatial)), spatial)
    }
  }
  if (any(space %in% c("ranef", "mixed"))) {
    if (length(ranef) < nrow(lmm_ranef_list())) args$ranef <- ranef
    args$random_time <- component$random_time
  }
  args
}

.app_starter_sets <- function(study, model_args, space, component) {
  data <- study$data_obj$data
  roles <- study$roles
  vf <- .visit_frame(data, roles)
  observed <- !is.na(vf$subj) & !is.na(vf$tkey) & !is.na(data[[roles$response]])
  repeated <- function(values) {
    if (is.null(values)) return(0L)
    by_subject <- split(values[observed], vf$subj[observed])
    sum(vapply(by_subject, function(x) length(unique(x[!is.na(x)])) >= 2L, FALSE))
  }
  visit <- if (!is.na(roles$time_cat)) as.character(data[[roles$time_cat]])
  slope_time <- data[[component$random_time %||% roles$time_cont]]
  spatial_time <- data[[component$correlation_time %||% roles$time_cont]]
  visit_pairs <- repeated(visit)
  slope_pairs <- repeated(slope_time)
  spatial_pairs <- repeated(spatial_time)
  visits <- length(unique(visit[observed]))
  by_visit <- if (!is.null(visit) && !is.null(vf$tcont)) {
    unique(data.frame(visit = visit[observed], time = vf$tcont[observed]))
  }
  level_times <- by_visit$time[match(as.character(.time_levels(study)), by_visit$visit)]
  equal <- isTRUE(study$profile$equal_spacing) && visits >= 3L &&
    nrow(by_visit) == visits && length(level_times) == visits && !anyNA(level_times) && all(diff(level_times) > 0)
  spacing <- if (isTRUE(equal)) "Equal spacing confirmed for the visit grid."
             else if (isFALSE(study$profile$equal_spacing)) "The observed numeric time grid is uneven."
             else "Equal spacing of visits could not be confirmed."
  reasons <- c(
    VC = "Independent residuals provide a simple reference.",
    CS = "Shared correlation across visits gives a simple comparison for repeated visits.",
    AR1 = "Correlation decays by visit lag on a confirmed equally spaced grid.",
    SP_EXP = "Correlation decays with distance on the selected numeric time coordinate.",
    RI = "A random intercept allows participants to differ in their overall level.",
    RI_SLOPE_DIAG = "Multiple participants have distinct numeric times, so a random slope is worth trying.")
  resid <- c("VC", if (visit_pairs > 0L && !"mixed" %in% space) "CS",
             if (visit_pairs > 0L && isTRUE(equal)) "AR1",
             if (!isTRUE(equal) && spatial_pairs > 0L) "SP_EXP")
  ranef <- c("RI", if (slope_pairs >= 2L && (!"mixed" %in% space || !is.null(component$random_time))) "RI_SLOPE_DIAG")
  make_set <- function(designs) {
    args <- .app_structure_args(designs, resid, ranef, component)
    candidates <- do.call(lmm_candidates, c(list(study), model_args, args))
    kept <- candidates$table[candidates$table$status == "kept", , drop = FALSE]
    if (!all(designs %in% kept$design)) return(NULL)
    r <- unique(kept$resid[!is.na(kept$resid)])
    g <- unique(kept$ranef[!is.na(kept$ranef)])
    list(space = designs, resid = r, ranef = g, reasons = reasons[c(r, g)],
         formulas = unique(data.frame(Design = unname(.app_design_names[kept$design]),
           "Fixed-effects formula" = vapply(candidates$specs[kept$cand], function(spec) spec$fixed$formula, ""),
           check.names = FALSE)))
  }
  current <- if (length(space)) make_set(space)
  alternative <- if (any(space %in% c("marginal", "mixed")) && !"ranef" %in% space &&
                     slope_pairs > 0L && (is.null(current) || (identical(space, "marginal") && visit_pairs == 0L))) {
    make_set("ranef")
  }
  list(current = current, alternative = alternative, alternative_reason =
         if (is.null(current)) "No starter set is eligible across the selected designs with the current settings."
         else "The data have no pairs of observations at distinct levels of a visit factor within participants.",
       profile = sprintf("%d observed visit levels. %d participants have repeated visits. %d have distinct numeric times for slopes. %s",
                         visits, visit_pairs, slope_pairs, spacing))
}

.app_plan_preview <- function(plan, study) {
  jobs <- plan$jobs
  planned <- jobs[jobs$status == "planned", , drop = FALSE]
  skipped <- jobs[jobs$status == "skipped", , drop = FALSE]
  common <- identical(plan$cohort, "common")
  eligible <- plan$eligible_rows[planned$job]
  known <- !is.na(planned$n_obs)
  different <- !common && length(unique(lapply(eligible[known], sort, method = "radix"))) > 1L
  preview <- data.frame(Job = planned$job, Candidate = planned$cand, Engine = planned$engine,
                        Observations = ifelse(known, as.character(planned$n_obs), "Unavailable"),
                        Participants = planned$n_subjects)
  preview[["Expected covariance parameters"]] <- vapply(seq_len(nrow(planned)), function(i) {
    count <- .app_expected_covariance(plan$cands$specs[[planned$cand[i]]], study$data_obj$data,
                                      plan$cohort_rows %||% eligible[[i]])
    if (is.na(count)) "Unavailable" else as.character(count)
  }, "")
  if (common) {
    subjects <- study$data_obj$data[[study$roles$subject]]
    names(subjects) <- rownames(study$data_obj$data)
    eligible_subjects <- vapply(eligible, function(rows) length(unique(subjects[rows])), 0L)
    loss <- function(before, after) {
      sprintf("%d (%.1f%%)", before - after, 100 * (before - after) / before)
    }
    preview[["Observations lost to intersection"]] <- loss(planned$n_eligible, planned$n_obs)
    preview[["Participants lost to intersection"]] <- loss(eligible_subjects, planned$n_subjects)
  }
  preview[["Exclusions or preview issues"]] <- planned$cohort_reason
  shiny::tagList(
    shiny::tags$p(sprintf("%d fits, %d skipped. Up to %d optimizer attempts (fit limit %d).",
                          plan$n_fits, nrow(skipped), plan$n_attempts_max, plan$max_fits)),
    if (different) .alert(paste("Some planned fits use different observations. For a comparison on the same rows,",
                                "select 'Use the same eligible observations for all fits' and rebuild the plan."), "warning"),
    if (any(!known)) .alert("The observations could not be previewed for some fits. See the table for details.", "warning"),
    if (common) shiny::tags$p("Common cohort. Losses are relative to the observations and participants eligible for each fit."),
    .html_table(preview),
    if (nrow(skipped)) shiny::tags$details(shiny::tags$summary("Skipped jobs"),
                                          .html_table(skipped[, c("job", "cand", "engine", "reason")])))
}

.app_comparison_groups <- function(cmp) {
  groups <- cmp$groups
  first_jobs <- cmp$table$job[match(groups$group, cmp$table$group)]
  fields <- .comparison_group_fields(cmp$set, cmp$pool_engines, first_jobs)
  keys <- lapply(names(fields[[1L]]), function(name) lapply(fields, "[[", name))
  names(keys) <- names(fields[[1L]])
  different <- vapply(keys, function(values) length(unique(values)) > 1L, FALSE)
  samples <- unlist(keys$sample, use.names = FALSE)
  known <- !startsWith(samples, "unknown:")
  if (nrow(groups) == 1L && all(known)) return(NULL)

  labels <- c(family = "Family", link = "Link", estimation = "Estimation", nagq = "Quadrature",
              time = "Mean model time term", formula = "Fixed formula", engine = "Engine grouping",
              sample = "Observation set", compressed = "Compressed visit grid")
  shown <- different
  shown["sample"] <- different[["sample"]] || any(!known)
  preview <- data.frame(Group = groups$group, Observations = groups$nobs)
  for (field in names(keys)[shown]) {
    preview[[labels[[field]]]] <- vapply(keys[[field]], .fmt_cell, "")
  }
  if (shown[["sample"]]) {
    preview[["Observation set"]] <- ifelse(known, paste("Set", match(samples, unique(samples[known]))), "Unknown")
  }
  if (shown[["engine"]]) {
    preview[["Engine grouping"]] <- ifelse(preview[["Engine grouping"]] == "pooled",
                                           paste0(groups$engine, " (pooled)"), preview[["Engine grouping"]])
  }
  if (shown[["compressed"]]) {
    preview[["Compressed visit grid"]] <- ifelse(groups$compressed_visit_grid, "Yes", "No")
  }
  shiny::tagList(
    shiny::tags$h4(class = "h6", "Comparison groups"),
    if (nrow(groups) > 1L) shiny::tags$p("Information criteria rank models within each group. The table shows which grouping conditions differ."),
    .html_table(preview),
    if (any(!known)) shiny::tags$p("Observation rows are unavailable for some fits. Their sample match cannot be verified."),
    if (length(unique(samples[known])) > 1L)
      shiny::tags$p("The fitted observation sets differ. Review exclusions in Plan and fit and consider rebuilding and running the plan on a common cohort."),
    if (different[["formula"]] || different[["time"]] || different[["estimation"]])
      shiny::tags$p("To compare covariance structures within a group, use the same mean model and estimation method."),
    if (different[["engine"]])
      shiny::tags$p("To compare across engines, pooling is available for Gaussian fits with uncompressed visit grids. You can also plan fits with the same supporting engine."),
    if (different[["compressed"]])
      shiny::tags$p("Fits with compressed visit grids stay separate from fits with uncompressed grids. Check which planned visits are represented in the fitted rows."))
}

.severity_badge <- function(s) {
  cls <- c(error = "danger", warning = "warning", note = "secondary")[s]
  shiny::tags$span(class = paste0("badge bg-", cls), s)
}

.issues_ui <- function(iss) {
  tg <- shiny::tags
  if (is.null(iss) || !nrow(iss)) return(.alert("No issues found in the data and the roles.", "success"))
  iss <- iss[order(match(iss$severity, c("error", "warning", "note"))), , drop = FALSE]
  tg$ul(class = "list-unstyled lmm-issues", lapply(seq_len(nrow(iss)), function(i)
    tg$li(.severity_badge(iss$severity[i]), " ", tg$code(iss$code[i]), " ", iss$message[i])))
}

# A formula as TeX: rendered in the browser by the bundled KaTeX (www/lmmlab-math.js); the TeX is the fallback text
.tex_block <- function(tex, display = TRUE) {
  shiny::tags$div(class = "lmm-tex", `data-tex` = tex, `data-display` = if (display) "true" else "false", tex)
}

# KaTeX and its hook, from the resource path registered in lmm_app()
.math_head <- function() {
  tg <- shiny::tags
  shiny::tags$head(tg$link(rel = "stylesheet", href = "lmmlab-www/katex/katex.css"),
                   tg$script(src = "lmmlab-www/katex/katex.min.js"), tg$script(src = "lmmlab-www/lmmlab-math.js"))
}

# Help card of a structure: the short line, formula and parameters, and drop-down texts
.help_card <- function(kind, id, open = c("use")) {
  tg <- shiny::tags
  h <- .app_help(kind, id)
  body <- list(
    if (!is.null(h$formula)) .tex_block(h$formula),
    if (!is.null(h$params)) tg$p(class = "text-muted small", h$params))
  panels <- list(
    if (!is.null(h$use)) bslib::accordion_panel("When to use it", h$use, value = "use"),
    if (!is.null(h$watch)) bslib::accordion_panel("What to watch for", h$watch, value = "watch"),
    if (nzchar(h$body)) bslib::accordion_panel("What it means", h$body, value = "body"))
  acc <- do.call(bslib::accordion, c(Filter(Negate(is.null), panels), list(open = open, multiple = TRUE)))
  bslib::card(class = "lmm-help", bslib::card_header(tg$strong(h$title)),
              bslib::card_body(tg$p(class = "lead fs-6", h$short), body, acc))
}

.struct_row <- function(kind, id, name, note, checked = TRUE) {
  tg <- shiny::tags
  tg$div(class = "d-flex align-items-start lmm-struct",
         shiny::checkboxInput(paste0("use_", kind, "_", id), NULL, value = checked, width = "28px"),
         tg$div(shiny::actionLink(paste0("info_", kind, "_", id), tg$strong(id)), tg$span(class = "text-muted small", paste0(" ", name)),
                if (nzchar(note)) tg$div(class = "small text-muted", note)))
}

.cov_note <- function(id) {
  cv <- lmm_cov(id)
  paste(c(if (cv$requires == "visit_index") "needs a visit factor" else if (cv$requires == "time_coordinate") "needs a numeric time",
          if (isTRUE(cv$equal_spacing)) "assumes equal spacing", if (isTRUE(cv$hetero)) "variance per visit"), collapse = "; ")
}

# User interface -------------------------------------------------------------------------------
.app_ui <- function() {
  tg <- shiny::tags
  theme <- bslib::bs_theme(version = 5, primary = "#17605C", secondary = "#6c757d", warning = "#C99A3B")
  css <- tg$style(shiny::HTML("
    .lmm-table td, .lmm-table th { font-size: 0.82rem; white-space: nowrap; }
    .lmm-issues li { margin-bottom: 0.25rem; }
    .lmm-struct .form-group { margin-bottom: 0; }
    .lmm-struct { padding: 2px 0; }
    .lmm-step { display:inline-block; padding: 2px 10px; margin: 2px 3px 2px 0; border-radius: 12px; font-size: 0.8rem;
                background:#e9ecef; color:#495057; }
    .lmm-step.done { background:#17605C; color:white; }
    .lmm-code { font-size: 0.8rem; max-height: 420px; overflow:auto; }
    .navbar-brand img { margin-right: 8px; }
    .navbar .navbar-nav > li > a {
      margin: .22rem .16rem;
      padding: .55rem .82rem;
      border-radius: .55rem;
      border: 1px solid #a7c7c1;
      background: #fbfdfc;
      transition: background-color .15s ease, color .15s ease;
    }
    .navbar .navbar-nav > li > a[aria-selected='true'] {
      color: #124f4a;
      background: #e4efed;
      border: 1px solid #17605c !important;
      border-bottom: 1px solid #17605c !important;
      box-shadow: none !important;
      font-weight: 650;
    }
    .navbar .navbar-nav > li.dropdown > a {
      border-color: #9c8b58;
      background: #fffdf6;
      color: #65572f;
      font-weight: 600;
    }
    .navbar .navbar-nav > li > a[data-value='treatment_contrasts'] {
      border-color: #c58a56;
      background: #fffaf5;
    }
    .navbar .navbar-nav > li > a[aria-selected='true'][data-value='treatment_contrasts'] {
      border-color: #a75e24 !important;
      border-bottom-color: #a75e24 !important;
      background: #f9eadb;
      color: #763d13;
    }
    .navbar .navbar-nav > li > a[data-value='export'] {
      border-color: #8ca77c;
      background: #f9fcf6;
    }
    .navbar .navbar-nav > li > a[aria-selected='true'][data-value='export'] {
      border-color: #577946 !important;
      border-bottom-color: #577946 !important;
      background: #eaf1e4;
      color: #3e5b30;
    }
    .navbar .navbar-nav > li > a:hover,
    .navbar .navbar-nav > li.dropdown > a:hover {
      background: #f0f5f3;
    }
    .navbar .navbar-nav > li > a:focus-visible {
      outline: 2px solid #17605c;
      outline-offset: 2px;
    }
    .treatment-contrast-layout { --_sidebar-width: min(52vw, 720px) !important; }
    @media (max-width: 767.98px) {
      .treatment-contrast-layout { --_sidebar-width: min(90vw, 420px) !important; }
    }"))
  gate <- function(id) shiny::uiOutput(id)
  bslib::page_navbar(
    title = tg$span(tg$img(src = "lmmlab-www/icon-small.png", height = 30), "lmmlab"),
    id = "nav", theme = theme, fillable = FALSE, lang = "en",
    header = shiny::tagList(css, .math_head(), tg$head(tg$script(src = "lmmlab-www/lmmlab-plot-nav.js")),
                            tg$div(class = "container-fluid pt-2", shiny::uiOutput("stepper"))),
    bslib::nav_panel("Analysis goal", value = "goal",
      bslib::layout_columns(col_widths = c(7, 5), gate("goal_form"),
        bslib::card(bslib::card_header("Open an existing analysis"),
          shiny::fileInput("goal_restore_file", "Session journal with data (.rds)", accept = ".rds"),
          shiny::actionButton("goal_restore", "Restore session", class = "btn-outline-primary")))),
    bslib::nav_panel("1 Data", value = "data",
      shiny::conditionalPanel("output.goal_complete === 'yes'", bslib::layout_columns(col_widths = c(4, 8),
      shiny::tagList(
        bslib::card(bslib::card_header("Source"),
          shiny::radioButtons("src", NULL, c("A data frame in the R session" = "session", "A file" = "file", "An example" = "example")),
          shiny::uiOutput("data_pick"),
          shiny::actionButton("use_data", "Use these data", class = "btn-primary")),
        bslib::card(bslib::card_header("Restore a session"),
          shiny::fileInput("restore_file", "Session journal (.rds)", accept = ".rds"),
          shiny::radioButtons("restore_source", "Data for replay", c(
            "Data included in the journal" = "embedded", "Data currently in use" = "active",
            "Data selected under Source" = "source")),
          shiny::helpText("For a journal without data, choose the original data under Source or use the data already in use. Open trusted journals only."),
          shiny::actionButton("restore_session", "Restore session", class = "btn-primary"))),
      shiny::tagList(bslib::card(bslib::card_header("Preview"), shiny::uiOutput("data_preview")),
        bslib::card(bslib::card_header("Suggested analysis route"), gate("goal_route")))))),
    bslib::nav_panel("2 Roles", value = "roles", gate("roles_gate")),
    bslib::nav_panel("3 Model", value = "model", gate("model_gate")),
    bslib::nav_panel("4 Structures", value = "structures",
      bslib::accordion(open = FALSE, class = "mb-3 lmm-component-walkthrough",
        bslib::accordion_panel("Step-by-step examples: visit and time",
          htmltools::includeHTML(system.file("app", "component-times-guide.html", package = "lmmlab")))),
      gate("structures_gate")),
    bslib::nav_panel("5 Plan and fit", value = "fit", gate("fit_gate")),
    bslib::nav_panel("6 Compare and select", value = "compare", gate("compare_gate")),
    bslib::nav_panel("7 Diagnose", value = "diagnose", gate("diagnose_gate")),
    bslib::nav_spacer(),
    bslib::nav_panel("Treatment contrasts", value = "treatment_contrasts",
      gate("treatment_contrasts_gate")),
    bslib::nav_menu("Atlases",
      bslib::nav_panel("Structures", value = "atlas", .atlas_ui()),
      bslib::nav_panel("Diagnostics", value = "datlas", .datlas_ui())),
    bslib::nav_panel("Script and export", value = "export", gate("export_gate")),
    bslib::nav_item(tg$span(class = "navbar-text small", "same journal as lmm_wizard()")))
}

.atlas_ui <- function() {
  tg <- shiny::tags
  cl <- lmm_cov_list()
  ch <- stats::setNames(cl$id, paste0(cl$id, " - ", cl$name))
  bslib::layout_sidebar(
    sidebar = bslib::sidebar(width = 330, open = TRUE,
      tg$p(class = "small text-muted", "Choose a structure and move the parameters: the matrix and the correlation curve follow. Values that do not give a valid covariance matrix are reported, not hidden."),
      shiny::selectInput("a_id", "Structure", ch, selected = "AR1"),
      shiny::uiOutput("a_time"),
      shiny::sliderInput("a_sd", "Standard deviation (first visit)", 0.5, 5, 2, step = 0.1),
      shiny::uiOutput("a_sd_step"),
      shiny::uiOutput("a_pars")),
    shiny::uiOutput("a_message"),
    bslib::layout_columns(col_widths = c(7, 5),
      bslib::card(bslib::card_header("Implied matrices"), shiny::plotOutput("a_matrix", height = "360px")),
      bslib::card(bslib::card_header("Decay of the correlation"), shiny::plotOutput("a_decay", height = "360px"))),
    shiny::uiOutput("a_help"))
}

# Server ---------------------------------------------------------------------------------------
.session_frames <- function() {
  n <- ls(globalenv())
  n[vapply(n, function(x) is.data.frame(get(x, envir = globalenv())), NA)]
}

.examples <- function() {
  ex <- c("Loblolly (datasets): growth of pine trees, numeric time" = "Loblolly",
          "Visit and time (lmmlab): scheduled and actual assessments" = "component_times")
  if (requireNamespace("mmrm", quietly = TRUE)) ex <- c("fev_data (mmrm): clinical trial with visits" = "fev_data", ex)
  if (requireNamespace("MASS", quietly = TRUE)) ex <- c(ex, "epil (MASS): seizure counts" = "epil")
  ex
}

.example_data <- function(id) {
  switch(id,
    component_times = .with_seed(184, {
      example <- new.env(parent = baseenv())
      sys.source(system.file("app", "component-times-data.R", package = "lmmlab"), envir = example)
      list(data = lmm_time_deviation(example$trial, "ADY", "PLANNED_DAY", "VISIT")$data,
           name = "component_times")
    }),
    fev_data = list(data = as.data.frame(mmrm::fev_data), name = "fev_data"),
    Loblolly = { d <- as.data.frame(datasets::Loblolly); d$Seed <- as.character(d$Seed); list(data = d, name = "Loblolly") },
    epil = { d <- MASS::epil; d$visit <- as.numeric(d$period); list(data = as.data.frame(d), name = "epil") })
}

.read_upload <- function(path, name) {
  ext <- tolower(tools::file_ext(name))
  d <- switch(ext,
    csv = utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE),
    tsv = , txt = utils::read.delim(path, stringsAsFactors = FALSE, check.names = FALSE),
    rds = readRDS(path),
    xpt = if (requireNamespace("haven", quietly = TRUE)) haven::read_xpt(path) else foreign::read.xport(path),
    .abort(paste0("Files of type '.", ext, "' are not supported; use csv, tsv, txt, rds or xpt."), "lmmlab_bad_data"))
  if (!is.data.frame(d)) .abort("The file does not contain a data frame.", "lmmlab_bad_data")
  .check_column_names(d)
  as.data.frame(d)
}

.plot_choices <- function(d) {
  reg <- .diag_plots()
  ok <- vapply(reg, function(p) d$kind %in% p$kinds && is.null(p$need(d)), NA)
  stats::setNames(names(reg)[ok], vapply(reg[ok], function(p) p$title, ""))
}

.app_journal_args <- function(session, action) {
  for (entry in session$journal) if (identical(entry$action, action)) return(entry$args)
  NULL
}

.app_resume_tab <- function(state) {
  if (length(state$sel$fit)) return("diagnose")
  if (!is.null(state$set)) return("compare")
  if (!is.null(state$cands)) return("fit")
  if (!is.null(state$spec)) return("structures")
  if (!is.null(state[["study"]]) && !lmm_has_errors(state$study$issues)) return("model")
  "roles"
}

.app_server <- function(initial = NULL, start = "data") {
  force(initial)
  function(input, output, session) {
    S <- shiny::reactiveVal(initial)
    goal <- shiny::reactiveVal(initial$app_context$goal)
    resume_after_goal <- shiny::reactiveVal("data")
    fit_task <- shiny::reactiveVal(NULL)
    fit_count <- shiny::reactiveVal(0L)
    checkpoint <- tempfile("lmmlab-shiny-")
    session$onSessionEnded(function() {
      task <- shiny::isolate(fit_task())
      if (!is.null(task) && task$process$is_alive()) task$process$kill()
      unlink(checkpoint, recursive = TRUE)
    })
    focus <- shiny::reactiveVal(c("cov", "UN"))
    last_struct <- shiny::reactiveVal(NULL)
    st <- function() { s <- S(); if (is.null(s)) list() else s$state }
    have <- function(x) !is.null(st()[[x]])
    toast <- function(e) shiny::showNotification(conditionMessage(e), type = "error", duration = 15)
    do <- function(action, ...) {
      shiny::req(goal())
      s <- S()
      if (is.null(s)) return(FALSE)
      r <- tryCatch(lmm_session_do(s, action, ...), error = function(e) { toast(e); NULL })
      if (is.null(r)) return(FALSE)
      S(r); TRUE
    }
    need <- function(state, msg) if (!have(state)) .alert(msg, "secondary") else NULL
    if (identical(start, "atlas")) session$onFlushed(function() bslib::nav_select("nav", "atlas", session = session), once = TRUE)

    output$goal_complete <- shiny::renderText(if (is.null(goal())) "no" else "yes")
    shiny::outputOptions(output, "goal_complete", suspendWhenHidden = FALSE)
    output$goal_form <- shiny::renderUI(.app_goal_ui(goal()))
    output$goal_route <- shiny::renderUI({ shiny::req(goal()); .app_goal_route(goal()) })
    shiny::observeEvent(input$nav, {
      if (is.null(goal()) && !input$nav %in% c("goal", "atlas", "datlas", "treatment_contrasts")) {
        shiny::showNotification("Save an analysis goal before starting this step.", type = "message")
        bslib::nav_select("nav", "goal", session = session)
      }
    })
    shiny::observeEvent(input$apply_goal, {
      answer <- list(effect = input$goal_effect, hypothesis = trimws(input$goal_hypothesis %||% ""),
                     target = input$goal_target, time = input$goal_time)
      if (!isTRUE(answer$effect %in% .goal_effects) || !nzchar(answer$hypothesis) ||
          !isTRUE(answer$target %in% .goal_targets) || !isTRUE(answer$time %in% .goal_times)) {
        return(shiny::showNotification("Complete all four fields to continue.", type = "warning"))
      }
      goal(answer)
      s <- S()
      if (!is.null(s)) {
        s$app_context$goal <- answer
        S(s)
      }
      bslib::nav_select("nav", resume_after_goal(), session = session)
      resume_after_goal("data")
    })
    for (tab in c("roles", "model", "structures")) local({
      target <- tab
      shiny::observeEvent(input[[paste0("goal_", target)]], {
        shiny::req(goal())
        bslib::nav_select("nav", target, session = session)
      })
    })

    # Progress strip
    output$stepper <- shiny::renderUI({
      shiny::tags$div(lapply(seq_len(nrow(.app_steps)), function(i)
        shiny::tags$span(class = paste("lmm-step", if (have(.app_steps$state[i])) "done"), .app_steps$label[i])))
    })

    # 1 Data -----------------------------------------------------------------------------------
    output$data_pick <- shiny::renderUI({
      switch(input$src,
        session = { fr <- .session_frames()
          if (length(fr)) shiny::selectInput("df_name", "Data frame", fr)
          else .alert("The R session has no data frame yet. Load one, or use a file or an example.", "secondary") },
        file = shiny::fileInput("df_file", "csv, tsv, txt, rds or xpt", accept = c(".csv", ".tsv", ".txt", ".rds", ".xpt")),
        example = shiny::selectInput("df_example", "Example", .examples()))
    })
    picked <- shiny::reactive({
      source <- input$src
      if (is.null(source) || is.null(switch(source, session = input$df_name, file = input$df_file, example = input$df_example))) return(NULL)
      tryCatch(switch(input$src,
        session = list(data = as.data.frame(get(input$df_name, envir = globalenv())), name = input$df_name),
        file = list(data = .read_upload(input$df_file$datapath, input$df_file$name), name = input$df_file$name),
        example = .example_data(input$df_example)),
        error = function(e) { toast(e); NULL })
    })
    output$data_preview <- shiny::renderUI({
      p <- picked(); s <- S()
      preview <- if (is.null(p)) s$data else p$data
      shiny::tagList(
        if (!is.null(s)) shiny::tags$p(sprintf("In use: %s (%d rows, %d columns)", s$data_name, nrow(s$data), ncol(s$data))),
        if (!is.null(p)) shiny::tags$p(sprintf("Selected source: %s (%d rows, %d columns)", p$name, nrow(p$data), ncol(p$data))),
        if (!is.null(preview)) .html_table(utils::head(preview, 8L)))
    })
    shiny::observeEvent(input$use_data, {
      shiny::req(goal())
      p <- picked(); shiny::req(p)
      r <- tryCatch(lmm_session(p$data, p$name), error = function(e) { toast(e); NULL })
      if (!is.null(r)) {
        r$app_context$goal <- goal()
        last_struct(NULL); S(r); bslib::nav_select("nav", "roles")
      }
    })
    restore <- function(file, source) {
      if (is.null(file)) return(shiny::showNotification("Choose a session journal first.", type = "warning"))
      data <- switch(source, embedded = NULL, active = S()$data, source = picked()$data)
      if (source != "embedded" && is.null(data)) {
        return(shiny::showNotification("Choose the original data under Source or select another replay option.", type = "warning"))
      }

      restored <- shiny::withProgress(message = "Replaying the session journal", value = 0.5, {
        tryCatch(withCallingHandlers(
          lmm_session_load(file, data = data, export = FALSE, .checkpoint = checkpoint),
          lmmlab_version_drift = function(w) {
            shiny::showNotification(conditionMessage(w), type = "warning", duration = NULL)
            invokeRestart("muffleWarning")
          }), lmmlab_session_needs_data = function(e) {
            shiny::showNotification("This journal has no data. Select the original data under Source and choose Data selected under Source.", type = "warning", duration = 15)
            NULL
          }, error = function(e) { toast(e); NULL })
      })
      if (is.null(restored)) return()

      args <- .app_journal_args(restored, "structures")
      prefs <- NULL
      if (!is.null(args)) {
        component <- args[intersect(c("random_time", "correlation_time", "variance_by"), names(args))]
        column <- unique(unname(component$correlation_time))
        component$correlation_time <- if (length(column) == 1L) column
        prefs <- list(space = args$space, resid = args$resid, ranef = args$ranef, args = args, component = component)
      }
      last_struct(prefs)
      S(restored)
      goal(restored$app_context$goal)
      target <- .app_resume_tab(restored$state)
      resume_after_goal(if (is.null(goal())) target else "data")
      bslib::nav_select("nav", if (is.null(goal())) "goal" else target, session = session)
      shiny::showNotification(paste("Session restored:", restored$data_name), type = "message")
    }
    shiny::observeEvent(input$goal_restore, restore(input$goal_restore_file$datapath, "embedded"))
    shiny::observeEvent(input$restore_session, {
      restore(input$restore_file$datapath, input$restore_source %||% "embedded")
    })

    # 2 Roles ----------------------------------------------------------------------------------
    output$roles_gate <- shiny::renderUI({
      if (!have("study0")) return(.alert("Choose the data first.", "secondary"))
      bslib::layout_columns(col_widths = c(5, 7),
        bslib::card(bslib::card_header("Which variable plays which role?"), shiny::uiOutput("roles_ui"),
                    shiny::actionButton("apply_roles", "Apply roles", class = "btn-primary")),
        shiny::tagList(bslib::card(bslib::card_header("Findings"), shiny::uiOutput("roles_issues")),
                       bslib::card(bslib::card_header("What the roles mean"), shiny::uiOutput("roles_help"))))
    })
    output$roles_ui <- shiny::renderUI({
      s <- S(); shiny::req(s)
      d <- s$data; nm <- names(d)
      prev <- .roles_prev(s)
      lab <- stats::setNames(c("", nm), c("(none)", paste0(nm, " [", vapply(d, function(x) class(x)[1L], ""), "]")))
      one <- function(id, text, slot, none = FALSE) shiny::selectInput(id, text, if (none) lab else c("(choose)" = "", lab[-1L]), selected = .rv(prev, slot))
      kind0 <- if (nzchar(.rv(prev, "time_cat")) && nzchar(.rv(prev, "time_cont"))) "both" else if (nzchar(.rv(prev, "time_cont"))) "continuous" else "visit"
      shiny::tagList(
        one("r_response", "Response", "response"), one("r_subject", "Subject", "subject"),
        shiny::radioButtons("r_kind", "How is time recorded?", c("A visit factor" = "visit", "A numeric time" = "continuous", "Both" = "both"), selected = kind0, inline = TRUE),
        shiny::conditionalPanel("input.r_kind != 'continuous'", one("r_time_cat", "Visit factor", "time_cat")),
        shiny::conditionalPanel("input.r_kind != 'visit'", one("r_time_cont", "Numeric time", "time_cont")),
        one("r_group", "Group (treatment, exposure)", "group", TRUE), one("r_baseline", "Baseline value of the response", "baseline", TRUE),
        shiny::selectInput("r_covariates", "Covariates", nm, selected = prev$covariates, multiple = TRUE),
        bslib::accordion(open = FALSE, bslib::accordion_panel("Advanced roles", one("r_cluster", "Outer cluster", "cluster_outer", TRUE),
                         one("r_weights", "Observation weights", "weights", TRUE),
                         shiny::selectInput("r_ignore", "Ignored variables", nm, selected = prev$ignore, multiple = TRUE))))
    })
    shiny::observeEvent(input$apply_roles, {
      kind <- input$r_kind
      a <- list(response = input$r_response, subject = input$r_subject,
                time_cat = if (kind != "continuous") input$r_time_cat, time_cont = if (kind != "visit") input$r_time_cont,
                group = input$r_group, baseline = input$r_baseline, covariates = input$r_covariates,
                cluster_outer = input$r_cluster, weights = input$r_weights, ignore = input$r_ignore)
      a <- a[vapply(a, function(v) length(v) && any(nzchar(v)), NA)]
      if (do.call(do, c(list("roles"), a))) { shiny::showNotification("Roles applied.", type = "message", duration = 3) }
    })
    output$roles_issues <- shiny::renderUI({
      shiny::req(have("study"))
      s <- st()$study
      shiny::tagList(.issues_ui(s$issues),
        shiny::tags$pre(class = "lmm-code", .printed(s)),
        if (lmm_has_errors(s$issues)) .alert("Blocking errors: assign the roles again before the next step.", "danger"))
    })
    output$roles_help <- shiny::renderUI({
      shiny::tags$dl(class = "small",
        shiny::tags$dt("Response"), shiny::tags$dd("The measured outcome. Its type decides which families are offered."),
        shiny::tags$dt("Subject"), shiny::tags$dd("Identifies the unit that is measured repeatedly. Correlation is modelled within a subject."),
        shiny::tags$dt("Visit factor and numeric time"), shiny::tags$dd("A visit factor allows a free mean at each visit and structures of the covariance matrix across visits (marginal models). A numeric time gives slopes, random slopes and spatial structures. Give both when you want to choose between them in the next step."),
        shiny::tags$dt("Group and baseline"), shiny::tags$dd("Used to build the mean model: group by time, and baseline by time when asked."),
        shiny::tags$dt("Covariates"), shiny::tags$dd("Added to the mean model as main effects."))
    })

    # 3 Model ----------------------------------------------------------------------------------
    output$model_gate <- shiny::renderUI({
      if (!have("study")) return(.alert("Assign the roles first.", "secondary"))
      study <- st()$study; rt <- study$response_type; ft <- lmm_family_list(); r <- study$roles
      prev <- st()$model_args
      fixed <- prev$fixed %||% ""
      if (inherits(fixed, "formula")) fixed <- .dep1(fixed)
      fam0 <- if (!is.null(prev$family)) prev$family else if (length(rt$family_candidates)) rt$family_candidates[1L] else "gaussian"
      bslib::layout_columns(col_widths = c(5, 7),
        bslib::card(bslib::card_header("Response family and mean model"),
          shiny::tags$p(class = "small text-muted", paste0("Response type: ", rt$type, " - ", rt$detail)),
          shiny::selectInput("m_family", "Family", stats::setNames(ft$family, paste0(ft$family, " - ", ft$note)), selected = fam0),
          shiny::uiOutput("m_link"),
          if (!is.na(r$time_cat) && !is.na(r$time_cont)) shiny::tagList(
            shiny::selectInput("m_time", "How does time enter the mean?", c("Automatic (varies by design)" = "", "As a visit factor" = "cat", "As a numeric time" = "cont"), selected = if (is.null(prev$time)) "" else prev$time),
            shiny::helpText("A visit factor gives a separate mean at each visit. Numeric time gives a linear trend. Automatic uses the visit factor for marginal models and numeric time for models with random effects.")),
          if (!is.na(r$group)) shiny::tagList(
            shiny::checkboxInput("m_inter", "Group-by-time interaction", if (is.null(prev$interaction)) TRUE else prev$interaction),
            shiny::helpText("With the interaction, the group difference can vary across visits or change linearly with numeric time.")),
          if (!is.na(r$baseline)) shiny::tagList(
            shiny::checkboxInput("m_bbt", "Baseline-by-time interaction", isTRUE(prev$baseline_by_time)),
            shiny::helpText("The automatic formula adjusts for baseline. Select the interaction to allow its association with the response to change over time.")),
          shiny::textInput("m_fixed", "Fixed-effects formula (empty: built from the roles)", fixed,
                           placeholder = "e.g. FEV1 ~ ARMCD * AVISIT + FEV1_BL"),
          shiny::helpText("A manual formula replaces all automatic terms. For example, Y ~ Group * Visit + Baseline keeps baseline adjustment. Choose random effects in Structures."),
          shiny::actionButton("apply_model", "Apply model", class = "btn-primary")),
        bslib::card(bslib::card_header("Specification"), shiny::uiOutput("model_out"), shiny::uiOutput("model_help")))
    })
    output$m_link <- shiny::renderUI({
      shiny::req(input$m_family)
      fr <- lmm_family_list(); fr <- fr[fr$family == input$m_family, ]
      links <- strsplit(fr$links, ";", fixed = TRUE)[[1L]]
      prev <- st()$model_args$link
      shiny::tagList(
        if (length(links) > 1L) shiny::selectInput("m_linkv", "Link function", links, selected = if (!is.null(prev) && prev %in% links) prev else fr$default_link),
        if (input$m_family == "gaussian") shiny::radioButtons("m_est", "Estimation", c("REML" = "REML", "ML" = "ML"), inline = TRUE, selected = if (is.null(st()$model_args$estimation)) "REML" else st()$model_args$estimation),
        if (input$m_family == "gaussian") shiny::helpText("REML is the default for comparing covariance structures. ML is needed to compare models that differ in their fixed part."))
    })
    shiny::observeEvent(input$apply_model, {
      fr <- lmm_family_list(); fr <- fr[fr$family == input$m_family, ]
      a <- list(family = input$m_family)
      if (!is.null(input$m_linkv) && !identical(input$m_linkv, fr$default_link)) a$link <- input$m_linkv
      if (identical(input$m_family, "gaussian") && !identical(input$m_est, "REML")) a$estimation <- input$m_est
      if (!is.null(input$m_time) && nzchar(input$m_time)) a$time <- input$m_time
      if (!is.null(input$m_inter) && !isTRUE(input$m_inter)) a$interaction <- FALSE
      if (isTRUE(input$m_bbt)) a$baseline_by_time <- TRUE
      if (nzchar(trimws(input$m_fixed %||% ""))) a$fixed <- trimws(input$m_fixed)
      do.call(do, c(list("model"), a))
    })
    output$model_out <- shiny::renderUI({
      if (!have("spec")) return(.alert("Apply the model to see its specification.", "secondary"))
      shiny::tagList(
        shiny::tags$p("Mean formulas before component-specific time choices in Structures."),
        .app_mean_preview(st()$study, st()$spec, st()$model_args),
        shiny::tags$details(shiny::tags$summary("Specification details"),
                            shiny::tags$pre(class = "lmm-code", .printed(st()$spec))))
    })
    output$model_help <- shiny::renderUI({
      shiny::tags$div(class = "small text-muted",
        shiny::tags$p("A Gaussian response allows marginal models, in which the covariance of the visits is modelled directly. Other families use random effects only, and their coefficients describe a typical subject rather than the population average."),
        shiny::tags$p("The model is fitted by several engines; the choice of engine is made in the plan."))
    })

    # 4 Structures -----------------------------------------------------------------------------
    output$structures_gate <- shiny::renderUI({
      if (!have("spec")) return(.alert("Apply the model first.", "secondary"))
      gauss <- st()$spec$family == "gaussian"
      cl <- lmm_cov_list(); gl <- lmm_ranef_list()
      prev <- last_struct()
      sp0 <- if (!is.null(prev$space)) prev$space else c("marginal", "ranef")
      has <- function(kind, id) { v <- prev[[if (kind == "cov") "resid" else "ranef"]]; is.null(v) || id %in% v }
      spaces <- if (gauss) shiny::checkboxGroupInput("s_space", "Model spaces to search", c("Marginal (residual structures across visits)" = "marginal", "Random effects" = "ranef", "Random effects with a residual structure" = "mixed"), selected = sp0)
                else .alert("Non-Gaussian models use random effects only.", "secondary")
      cols <- .time_component_columns(st()$study$data_obj$data)
      time_input <- function(id, arg, label, default, explanation) {
        shiny::tagList(
          shiny::selectInput(id, label, c(stats::setNames("", default), cols[[arg]]),
                             selected = prev$component[[arg]] %||% ""),
          shiny::tags$details(class = "small mt-1 mb-2",
            shiny::tags$summary(paste("About", label)),
            shiny::tags$p(explanation)))
      }
      bslib::layout_columns(col_widths = c(5, 7),
        bslib::card(bslib::card_header("Which structures should be tried?"), spaces,
          bslib::accordion(open = c("gs", "rs"), multiple = TRUE,
            bslib::accordion_panel("Random-effects structures (G side)", value = "gs",
              shiny::div(class = "mb-2", shiny::actionLink("gs_none", "none")),
              lapply(seq_len(nrow(gl)), function(i) .struct_row("ranef", gl$id[i], gl$name[i], gl$note[i], has("ranef", gl$id[i])))),
            bslib::accordion_panel("Residual structures (R side)", value = "rs",
              shiny::div(class = "mb-2", shiny::actionLink("rs_all", "all"), " / ", shiny::actionLink("rs_none", "none")),
              lapply(seq_len(nrow(cl)), function(i) .struct_row("cov", cl$id[i], cl$name[i], .cov_note(cl$id[i]), has("cov", cl$id[i]))))),
          bslib::accordion(open = FALSE,
            bslib::accordion_panel("Time and variance by model component", value = "s_time_components",
              time_input("s_random_time", "random_time", "Random slope time", "Use continuous time role",
                         "The numeric time used for participant-specific random slopes. Choose the scale on which individual trends should vary; leaving it blank uses the continuous time role."),
              if (gauss) shiny::tagList(
                time_input("s_correlation_time", "correlation_time", "Spatial correlation time", "Use continuous time role",
                           "The numeric coordinate used to measure distances for spatial residual correlations. Use actual time when visit gaps differ; AR1 uses visit order instead. Leaving it blank uses the continuous time role."),
                time_input("s_variance_by", "variance_by", "Residual variance by (nlme or glmmTMB with VC)", "Use residual structure default",
                           "Allows the residual standard deviation to differ between levels of this grouping variable; it does not change the mean. Supported for nlme and for glmmTMB with VC. Leaving it blank uses the residual structure's default.")),
              shiny::tags$p(class = "small text-muted",
                "Spatial correlation time applies to spatial candidates. AR1 uses the visit index. The candidate list shows which engines can fit each model."))),
          shiny::uiOutput("mixed_combinations"),
          shiny::actionButton("apply_struct", "Build the candidate list", class = "btn-primary")),
        shiny::tagList(bslib::card(bslib::card_header("Starter set"), shiny::uiOutput("structure_starter")),
                       shiny::uiOutput("struct_detail"),
                       bslib::card(bslib::card_header("Candidates"), shiny::uiOutput("cands_out"))))
    })
    all_ids <- list(cov = lmm_cov_list()$id, ranef = lmm_ranef_list()$id)
    for (kind in names(all_ids)) for (id in all_ids[[kind]]) local({
      k <- kind; i <- id
      shiny::observeEvent(input[[paste0("info_", k, "_", i)]], focus(c(k, i)), ignoreInit = TRUE)
    })
    set_all <- function(kind, value) {
      for (id in all_ids[[kind]]) shiny::updateCheckboxInput(session, paste0("use_", kind, "_", id), value = value)
    }
    shiny::observeEvent(input$rs_all, set_all("cov", TRUE))
    shiny::observeEvent(input$rs_none, set_all("cov", FALSE))
    shiny::observeEvent(input$gs_none, set_all("ranef", FALSE))
    output$struct_detail <- shiny::renderUI({
      f <- focus()
      shiny::tagList(.help_card(f[1L], f[2L]),
        if (f[1L] == "cov") shiny::actionButton("to_atlas", "Open in the atlas", class = "btn-sm btn-outline-primary mb-2"))
    })
    shiny::observeEvent(input$to_atlas, { f <- focus(); shiny::updateSelectInput(session, "a_id", selected = f[2L]); bslib::nav_select("nav", "atlas") })
    picked_ids <- function(kind) {
      ids <- all_ids[[kind]]
      ids[vapply(ids, function(i) isTRUE(input[[paste0("use_", kind, "_", i)]]), NA)]
    }
    output$mixed_combinations <- shiny::renderUI({
      if (identical(st()$spec$family, "gaussian") && "mixed" %in% input$s_space) {
        n <- length(picked_ids("ranef")) * length(picked_ids("cov"))
        shiny::helpText(sprintf("Mixed combinations requested by the current selections: %d.", n))
      }
    })
    component_inputs <- function(space) {
      args <- c(if (any(space %in% c("ranef", "mixed"))) "random_time",
                if (any(space %in% c("marginal", "mixed"))) c("correlation_time", "variance_by"))
      component <- lapply(stats::setNames(args, args), function(arg) input[[paste0("s_", arg)]] %||% "")
      Filter(nzchar, component)
    }
    starter <- shiny::reactive({
      shiny::req(have("spec"))
      space <- if (st()$spec$family == "gaussian") input$s_space else "ranef"
      tryCatch(.app_starter_sets(st()$study, st()$model_args, space, component_inputs(names(.app_design_names))),
               lmmlab_error = function(e) e)
    })
    output$structure_starter <- shiny::renderUI({
      offers <- starter()
      if (inherits(offers, "error")) return(.alert(conditionMessage(offers), "warning"))
      offer_ui <- function(offer, action, label) {
        shiny::tagList(
          .html_table(offer$formulas),
          shiny::tags$ul(lapply(names(offer$reasons), function(id) {
            shiny::tags$li(shiny::tags$strong(id), " ", offer$reasons[[id]])
          })),
          if ("mixed" %in% offer$space) shiny::tags$p(sprintf("This starter set requests %d mixed combinations.",
                                                              length(offer$ranef) * length(offer$resid))),
          shiny::actionButton(action, label, class = "btn-sm btn-outline-primary"))
      }
      shiny::tagList(
        shiny::tags$p(offers$profile),
        if (is.null(offers$current)) shiny::tags$p("Choose model spaces with eligible structures to see a starter set.")
        else offer_ui(offers$current, "apply_starter", "Use starter set"),
        if (!is.null(offers$alternative)) shiny::tagList(
          shiny::tags$hr(),
          shiny::tags$h4(class = "h6", "Alternative with random effects"),
          shiny::tags$p(offers$alternative_reason),
          shiny::tags$p("Random effects represent participant-specific deviations. Check whether this design and its mean formula address the effect you want to estimate."),
          offer_ui(offers$alternative, "apply_starter_alternative", "Switch to random effects and use this set")),
        shiny::helpText("Applying a set fills in editable choices. Use Build the candidate list to check eligibility before fitting."))
    })
    for (choice in c("current", "alternative")) local({
      option <- choice
      action <- if (option == "current") "apply_starter" else "apply_starter_alternative"
      shiny::observeEvent(input[[action]], {
        offer <- starter()[[option]]
        shiny::req(offer)
        if (option == "alternative") shiny::updateCheckboxGroupInput(session, "s_space", selected = offer$space)
        for (id in all_ids$cov) shiny::updateCheckboxInput(session, paste0("use_cov_", id), value = id %in% offer$resid)
        for (id in all_ids$ranef) shiny::updateCheckboxInput(session, paste0("use_ranef_", id), value = id %in% offer$ranef)
      })
    })
    shiny::observeEvent(input$apply_struct, {
      gauss <- st()$spec$family == "gaussian"
      space <- if (gauss) input$s_space else "ranef"
      if (!length(space)) return(shiny::showNotification("Choose at least one model space.", type = "warning"))
      r <- picked_ids("cov")
      g <- picked_ids("ranef")
      if (any(space %in% c("marginal", "mixed")) && !length(r)) return(shiny::showNotification("Choose at least one residual structure.", type = "warning"))
      if (any(space %in% c("ranef", "mixed")) && !length(g)) return(shiny::showNotification("Choose at least one random-effects structure.", type = "warning"))
      component <- component_inputs(space)
      a <- .app_structure_args(space, r, g, component)
      if (do.call(do, c(list("structures"), a))) {
        last_struct(list(space = space, resid = a$resid, ranef = a$ranef, args = a, component = component))
      }
    })
    output$cands_out <- shiny::renderUI({
      if (!have("cands")) return(.alert("The candidate list appears here.", "secondary"))
      tb <- st()$cands$table
      specs <- st()$cands$specs
      tb[["Fixed-effects formula"]] <- vapply(tb$cand, function(id) specs[[id]]$fixed$formula %||% NA_character_, "")
      eq <- tb[grepl("equally spaced", ifelse(is.na(tb$reason), "", tb$reason), fixed = TRUE), , drop = FALSE]
      sp <- unique(stats::na.omit(c(eq$resid, eq$ranef)))
      args <- last_struct()$component
      kept <- sum(tb$status == "kept")
      shiny::tagList(
        shiny::tags$p(sprintf("Candidates kept: %d of %d", kept, nrow(tb))),
        if (length(args)) shiny::tags$p(class = "small text-muted",
          paste(paste(names(args), unlist(args), sep = " = "), collapse = " \u00b7 ")),
        .html_table(tb[, c("cand", "design", "resid", "ranef", "Fixed-effects formula", "status", "reason", "engines")]),
        if (length(sp)) shiny::tagList(.alert("These structures assume equally spaced visits, but the times are not equally spaced, so they were left out. Keep any of them if you accept that assumption.", "warning"),
          shiny::checkboxGroupInput("s_include", NULL, sp, inline = TRUE), shiny::actionButton("apply_include", "Keep the selected", class = "btn-sm btn-outline-primary")),
        if (kept == 0L) .alert("No candidate is eligible. Read the reason column, correct the inputs, and click Build the candidate list again.", "danger"))
    })
    shiny::observeEvent(input$apply_include, {
      shiny::req(last_struct(), length(input$s_include) > 0L)
      prefs <- last_struct()
      prefs$args$include <- union(prefs$args$include, input$s_include)
      if (do.call(do, c(list("structures"), prefs$args))) last_struct(prefs)
    })

    # 5 Plan and fit ---------------------------------------------------------------------------
    output$fit_gate <- shiny::renderUI({
      if (!have("cands")) return(.alert("Build the candidate list first.", "secondary"))
      tb <- st()$cands$table
      if (!any(tb$status == "kept")) return(.alert("Go to Structures and check the reason column in Candidates before making a plan.", "secondary"))
      avail <- intersect(.implemented_engines, unlist(strsplit(tb$engines[tb$status == "kept"], ",", fixed = TRUE)))
      prev <- .app_journal_args(S(), "plan")
      bslib::layout_columns(col_widths = c(4, 8),
        bslib::card(bslib::card_header("Engines"),
          shiny::radioButtons("p_mode", NULL, stats::setNames(c("first", "all", "choose"),
            c("The first engine that supports each candidate (fewest fits)", paste0("Every supporting engine (", paste(avail, collapse = ", "), ")"), "Choose the engines")),
            selected = if (is.null(prev$engines)) "first" else "choose"),
          shiny::conditionalPanel("input.p_mode == 'choose'", shiny::checkboxGroupInput("p_engines", NULL, avail, selected = prev$engines %||% avail)),
          shiny::numericInput("p_max", "Largest number of fits allowed", prev$max_fits %||% 200, min = 1),
          shiny::checkboxInput("p_common_cohort", "Use the same eligible observations for all fits",
                               identical(prev$cohort, "common")),
          shiny::actionButton("apply_plan", "Make the plan", class = "btn-primary"),
          shiny::uiOutput("fit_button")),
        shiny::tagList(bslib::card(bslib::card_header("Plan"), shiny::uiOutput("plan_out")),
                       shiny::uiOutput("plan_design_gate"),
                       bslib::card(bslib::card_header("Fits"), shiny::uiOutput("fit_out"))))
    })
    shiny::observeEvent(input$apply_plan, {
      a <- list()
      if (input$p_mode == "all") a$engines <- intersect(.implemented_engines, unlist(strsplit(st()$cands$table$engines[st()$cands$table$status == "kept"], ",", fixed = TRUE)))
      if (input$p_mode == "choose") { shiny::req(length(input$p_engines) > 0L); a$engines <- input$p_engines }
      if (!is.na(input$p_max) && input$p_max != 200) a$max_fits <- input$p_max
      if (isTRUE(input$p_common_cohort)) a$cohort <- "common"
      do.call(do, c(list("plan"), a))
    })
    output$plan_out <- shiny::renderUI({
      if (!have("plan")) return(.alert("The plan appears here.", "secondary"))
      plan <- st()$plan
      if (is.null(plan$cohort)) return(.alert("Observation preview unavailable. Rebuild the plan to see the eligible rows.", "warning"))
      .app_plan_preview(plan, st()$study)
    })
    output$plan_design_gate <- shiny::renderUI({
      if (!have("plan") || is.null(st()$plan$cohort)) return(NULL)
      jobs <- st()$plan$jobs
      jobs <- jobs[jobs$status == "planned", , drop = FALSE]
      if (!nrow(jobs)) return(NULL)
      id <- shiny::isolate(input$design_job)
      visits <- .time_levels(st()$study)
      reference <- shiny::isolate(input$design_reference_visit)
      bslib::card(bslib::card_header("Design checks"),
        shiny::selectInput("design_job", "Planned fit",
          stats::setNames(jobs$job, paste(jobs$job, jobs$cand, jobs$engine, sep = " / ")),
          selected = if (isTRUE(id %in% jobs$job)) id else jobs$job[1L]),
        if (length(visits) > 1L) shiny::selectInput("design_reference_visit", "Reference visit for pair counts",
          visits, selected = if (isTRUE(reference %in% visits)) reference else visits[1L]),
        shiny::uiOutput("plan_design"))
    })
    output$plan_design <- shiny::renderUI({
      shiny::req(have("plan"), input$design_job)
      plan <- st()$plan
      shiny::req(input$design_job %in% plan$jobs$job[plan$jobs$status == "planned"])
      .app_plan_design(plan, st()$study, input$design_job, input$design_reference_visit)
    })
    output$fit_button <- shiny::renderUI({
      if (!have("plan")) return(NULL)
      pl <- st()$plan
      task <- fit_task()
      if (!is.null(task)) {
        return(shiny::tagList(shiny::tags$p(sprintf("Background fitting: %d / %d jobs completed",
                                                   fit_count(), task$total)),
                              shiny::actionButton("cancel_fit", "Stop fitting", class = "btn-secondary")))
      }
      shiny::tags$div(class = "mt-3", shiny::actionButton("run_fit", sprintf("Run %d fits", pl$n_fits), class = "btn-warning"),
                      shiny::tags$div(class = "small text-muted mt-1", sprintf("Up to %d optimizer attempts; progress updates after each completed fit.", pl$n_attempts_max)))
    })
    shiny::observeEvent(input$run_fit, {
      shiny::req(goal())
      if (!is.null(fit_task())) return()
      s <- S()
      shiny::req(s$state$plan)
      if (s$state$plan$n_fits >= 10L && requireNamespace("callr", quietly = TRUE)) {
        task <- tryCatch(.app_start_fitting(s, checkpoint), error = function(e) { toast(e); NULL })
        if (!is.null(task)) {
          fit_count(0L)
          fit_task(task)
        }
        return()
      }
      shiny::withProgress(message = "Fitting the candidates", value = 0, {
        ok <- do("fit", .checkpoint = checkpoint, .progress = function(job, fit, completed, total) {
          shiny::setProgress(value = completed / total,
            detail = sprintf("%d/%d: %s (%s, %s)", completed, total, job$job, job$engine, fit$status))
        })
      })
      if (ok) bslib::nav_select("nav", "compare")
    })
    shiny::observeEvent(input$cancel_fit, {
      task <- fit_task()
      if (is.null(task)) return()
      if (task$process$is_alive()) task$process$kill()
      fit_task(NULL)
      shiny::showNotification("Fitting stopped. Run the same plan to resume.", type = "message")
    })
    shiny::observe({
      task <- fit_task()
      if (is.null(task)) return()
      fit_count(length(list.files(task$cache, pattern = "[.]rds$")))
      if (task$process$is_alive()) {
        shiny::invalidateLater(400L, session)
        return()
      }
      result <- tryCatch(task$process$get_result(), error = function(e) { toast(e); NULL })
      fit_task(NULL)
      if (is.null(result)) return()
      current <- S()
      context <- current$app_context
      baseline <- task$session
      current$app_context <- baseline$app_context <- NULL
      if (!identical(current, baseline)) {
        shiny::showNotification("The analysis changed during fitting. Completed jobs are available when you rerun that plan.", type = "message")
        return()
      }
      result$app_context <- context
      if (!is.null(context$rationale)) result$app_context$rationale <- NULL
      S(result)
      bslib::nav_select("nav", "compare", session = session)
    })
    output$fit_out <- shiny::renderUI({
      if (!have("set")) return(.alert("The fits appear here.", "secondary"))
      shiny::tags$pre(class = "lmm-code", .printed(st()$set))
    })

    # 6 Compare and select ---------------------------------------------------------------------
    output$compare_gate <- shiny::renderUI({
      if (!have("set")) return(.alert("Run the fits first.", "secondary"))
      tab <- lmm_fit_table(st()$set); multi <- length(unique(tab$engine[tab$family == "gaussian"])) > 1L
      prev <- st()$cmp
      bslib::layout_columns(col_widths = c(4, 8),
        shiny::tagList(bslib::card(bslib::card_header("Comparison"),
          shiny::radioButtons("c_crit", "Information criterion", c("BIC (favours parsimony)" = "BIC", "AICc" = "AICc", "AIC" = "AIC"), selected = if (is.null(prev)) "BIC" else prev$criterion),
          shiny::numericInput("c_corr", "Corridor (criterion units within which models are called comparable)", if (is.null(prev)) 2 else prev$corridor, min = 0),
          if (multi) shiny::checkboxInput("c_pool", "Pool engines for Gaussian models (identical models have the same likelihood)", isTRUE(prev$pool_engines)),
          if (any(tab$design == "mixed" & tab$family == "gaussian")) {
            shiny::checkboxInput("c_gr", "Check G/R sensitivity for mixed models within the corridor",
                                 "gr_status" %in% names(prev$table))
          },
          shiny::actionButton("apply_compare", "Compare", class = "btn-primary")),
          bslib::card(bslib::card_header("Selection"), shiny::uiOutput("select_ui"))),
        shiny::tagList(bslib::card(bslib::card_header("Candidates by criterion"), shiny::plotOutput("cmp_plot", height = "420px")),
                       bslib::card(bslib::card_header("Table"), shiny::uiOutput("cmp_table")),
                       bslib::card(bslib::card_header("Chosen model"), shiny::uiOutput("sel_out"))))
    })
    shiny::observeEvent(input$apply_compare, {
      a <- list()
      if (!identical(input$c_crit, "BIC")) a$criterion <- input$c_crit
      if (!is.na(input$c_corr) && input$c_corr != 2) a$corridor <- input$c_corr
      if (isTRUE(input$c_pool)) a$pool_engines <- TRUE
      if (isTRUE(input$c_gr)) a$gr_diagnostics <- TRUE
      do.call(do, c(list("compare"), a))
    })
    output$cmp_plot <- shiny::renderPlot({ shiny::req(have("cmp")); plot(st()$cmp) })
    output$cmp_table <- shiny::renderUI({
      if (!have("cmp")) return(.alert("Press Compare to see the table.", "secondary"))
      t <- st()$cmp$table
      if (any(!is.na(t$equivalence_unverified_with))) {
        t$reason <- ifelse(is.na(t$equivalence_unverified_with), t$reason,
                           paste("Equivalence unverified with", t$equivalence_unverified_with))
      }
      cols <- intersect(c("job", "group", "engine", "structure", "npar_cov", "logLik", "AIC", "AICc", "BIC", "delta", "rank", "in_corridor", "recommended",
                          "gr_status", "gr_joint_rank", "gr_min_angle_deg", "reason"), names(t))
      shiny::tagList(.app_comparison_groups(st()$cmp), .html_table(t[order(t$group, t$rank), cols, drop = FALSE]))
    })
    output$select_ui <- shiny::renderUI({
      if (!have("cmp")) return(.alert("Compare first.", "secondary"))
      cmp <- st()$cmp; t <- cmp$table; grp <- cmp$groups$group
      selected <- .app_journal_args(S(), "select")$id
      shiny::tagList(
        if (length(grp) > 1L) shiny::selectInput("sel_group", "Group of comparable models", stats::setNames(grp, paste0(grp, ": ", cmp$groups$mean_model, " [", cmp$groups$engine, "]")),
          selected = if (length(selected)) t$group[match(selected, t$job)] else grp[1L]),
        shiny::uiOutput("sel_choice"))
    })
    output$sel_choice <- shiny::renderUI({
      cmp <- st()$cmp; t <- cmp$table; g <- input$sel_group %||% cmp$groups$group[1L]
      tg <- t[t$group == g & t$eligible %in% TRUE, , drop = FALSE]; tg <- tg[order(tg$rank), , drop = FALSE]
      best <- t$job[t$group == g & t$recommended %in% TRUE]
      if (!length(best)) return(.alert("No model of this group can be recommended; see the comparison.", "warning"))
      lab <- sprintf("%s  %s [%s]  %s = %.2f%s", tg$job, tg$structure, tg$engine, cmp$criterion, tg[[cmp$criterion]], ifelse(tg$job == best, "  (recommended)", ""))
      chosen <- st()$sel$selection$chosen[st()$sel$selection$group == g]
      shiny::tagList(shiny::radioButtons("sel_job", "Model", stats::setNames(tg$job, lab),
                     selected = if (length(chosen) && chosen %in% tg$job) chosen else best),
                     shiny::actionButton("apply_select", "Choose this model", class = "btn-primary"))
    })
    shiny::observeEvent(input$apply_select, {
      cmp <- st()$cmp; t <- cmp$table; g <- input$sel_group %||% cmp$groups$group[1L]
      best <- t$job[t$group == g & t$recommended %in% TRUE]
      a <- if (identical(input$sel_job, best)) list() else list(id = input$sel_job)
      if (do.call(do, c(list("select"), a))) bslib::nav_select("nav", "diagnose")
    })
    output$sel_out <- shiny::renderUI({
      if (!have("sel")) return(.alert("The chosen model appears here.", "secondary"))
      if (!length(st()$sel$fit)) return(shiny::tags$pre(class = "lmm-code", .printed(st()$sel)))
      f <- st()$sel$fit[[1L]]
      shiny::tagList(shiny::tags$pre(class = "lmm-code", .printed(st()$sel)),
                     shiny::tags$p(class = "small text-muted", "Standalone code of the chosen model:"),
                     shiny::tags$pre(class = "lmm-code", paste(f$code, collapse = "\n")))
    })

    # 7 Diagnose -------------------------------------------------------------------------------
    output$diagnose_gate <- shiny::renderUI({
      if (!length(st()$sel$fit)) return(.alert("Choose an eligible model first.", "secondary"))
      gr <- names(st()$sel$fit); f <- st()$sel$fit[[1L]]
      prev <- .app_journal_args(S(), "diagnose")
      # same group labels as the selection panel ("g1: mean [engine]")
      cg <- st()$cmp$groups; glab <- stats::setNames(gr, ifelse(gr %in% cg$group,
        paste0(gr, ": ", cg$mean_model[match(gr, cg$group)], " [", cg$engine[match(gr, cg$group)], "]"), gr))
      bslib::layout_columns(col_widths = c(3, 9),
        bslib::card(bslib::card_header("Run the diagnostics"),
          if (length(gr) > 1L) shiny::selectInput("d_group", "Model of group", glab, selected = st()$diag_group),
          shiny::radioButtons("d_inf", "Leave-one-subject-out influence (refits once per subject)",
                              c("Automatic" = "auto", "Yes" = "yes", "No" = "no"), selected = prev$influence %||% "auto"),
          if (!identical(f$family, "gaussian")) shiny::numericInput("d_nsim", "Simulated data sets for the residual checks", prev$nsim %||% 250, min = 50),
          shiny::actionButton("apply_diag", "Diagnose", class = "btn-primary")),
        shiny::uiOutput("diag_out"))
    })
    output$treatment_contrasts_gate <- shiny::renderUI({
      fits <- st()$sel$fit
      if (!length(fits)) return(.alert("Choose an eligible model first.", "secondary"))
      labels <- names(fits)
      htmltools::tagAppendAttributes(bslib::layout_sidebar(
        sidebar = bslib::sidebar(width = "52vw",
          shiny::selectInput("tc_model", "Fitted model", labels,
            selected = {
              current <- shiny::isolate(input$tc_model)
              if (!is.null(current) && current %in% labels) current else labels[1L]
            }),
          shiny::uiOutput("tc_controls")),
        bslib::card(bslib::card_header("Treatment contrasts"),
          shiny::uiOutput("tc_result"))), class = "treatment-contrast-layout")
    })
    contrast_fit <- shiny::reactive({
      fits <- st()$sel$fit
      model <- input$tc_model
      if (!length(fits)) return(NULL)
      if (is.null(model) || !model %in% names(fits)) model <- names(fits)[1L]
      fits[[model]]
    })
    tc_result <- .app_treatment_contrasts(input, output, contrast_fit, function() st()$study)
    shiny::observeEvent(input$apply_diag, {
      a <- list()
      if (!is.null(input$d_group)) a$group <- input$d_group
      if (!identical(input$d_inf, "auto")) a$influence <- input$d_inf
      if (!is.null(input$d_nsim) && !is.na(input$d_nsim) && input$d_nsim != 250) a$nsim <- input$d_nsim
      shiny::withProgress(message = "Running the diagnostics", value = 0.5, { do.call(do, c(list("diagnose"), a)) })
    })
    output$diag_out <- shiny::renderUI({
      if (!have("diag")) return(.alert("The diagnostics appear here.", "secondary"))
      d <- st()$diag; ch <- .plot_choices(d)
      tg <- shiny::tags
      picker <- shiny::selectInput("d_plot", tg$span(class = "visually-hidden", "Diagnostic plot"), ch, width = "100%")
      shiny::tagList(
        bslib::card(bslib::card_header("Plots"),
          tg$div(class = "d-flex flex-wrap gap-2 align-items-start",
            tg$div(class = "flex-grow-1", picker),
            if (length(ch) > 1L) tg$div(class = "btn-group", role = "group", `aria-label` = "Browse diagnostic plots",
              tg$button(type = "button", class = "btn btn-outline-secondary", `data-plot-step` = "-1",
                        `aria-keyshortcuts` = "ArrowLeft", title = "Previous plot (Left arrow)", "\u2190 Prev"),
              tg$button(type = "button", class = "btn btn-outline-secondary", `data-plot-step` = "1",
                        `aria-keyshortcuts` = "ArrowRight", title = "Next plot (Right arrow)", "Next \u2192"))),
          shiny::plotOutput("diag_plot", height = "460px"), shiny::uiOutput("diag_note")),
        bslib::card(bslib::card_header("Summary"), shiny::tags$pre(class = "lmm-code", .printed(d))))
    })
    output$diag_plot <- shiny::renderPlot({
      shiny::req(have("diag"), input$d_plot)
      tryCatch(lmm_plot(st()$diag, input$d_plot), error = function(e) { toast(e); NULL })
    })
    output$diag_note <- shiny::renderUI({
      shiny::req(input$d_plot)
      n <- .plot_notes[input$d_plot]
      if (is.na(n)) NULL else shiny::tags$div(class = "alert alert-light small", shiny::tags$strong("How to read it. "), n,
        if (input$d_plot %in% names(.atlas_diag_all()))
          shiny::tags$div(class = "mt-1", shiny::actionLink("to_datlas", "Patterns and examples for this plot in the atlas of diagnostics")))
    })

    shiny::observeEvent(input$to_datlas, { shiny::updateSelectInput(session, "da_plot", selected = input$d_plot); bslib::nav_select("nav", "datlas") })
    .datlas_server(input, output, session)

    # Atlas ------------------------------------------------------------------------------------
    atlas_times <- shiny::reactive({
      id <- input$a_id; shiny::req(id)
      cv <- lmm_cov(id)
      if (cv$requires == "time_coordinate") {
        tx <- input$a_times %||% "0, 1, 2, 4, 8"
        t <- suppressWarnings(as.numeric(strsplit(gsub("[;[:space:]]+", ",", trimws(tx)), ",")[[1L]]))
        t <- t[!is.na(t)]
        if (length(t) < 2L || anyDuplicated(t)) return(NULL)
        sort(t)
      } else seq_len(input$a_p %||% 4L)
    })
    output$a_time <- shiny::renderUI({
      shiny::req(input$a_id)
      if (lmm_cov(input$a_id)$requires == "time_coordinate")
        shiny::textInput("a_times", "Visit times (numbers, separated by commas)", "0, 1, 2, 4, 8")
      else shiny::sliderInput("a_p", "Number of visits", max(2L, lmm_cov(input$a_id)$min_p), 12, 4, step = 1)
    })
    output$a_sd_step <- shiny::renderUI({
      shiny::req(input$a_id)
      if (isTRUE(lmm_cov(input$a_id)$hetero) && !identical(lmm_cov(input$a_id)$kind, "un"))
        shiny::sliderInput("a_step", "Change of the standard deviation per visit", -0.5, 1, 0.25, step = 0.05)
    })
    output$a_pars <- shiny::renderUI({
      tm <- atlas_times(); id <- input$a_id; shiny::req(tm, id)
      ly <- .atlas_layout(id, length(tm))
      if (ly$un) return(shiny::tags$p(class = "small text-muted", "The unstructured matrix has no shape parameter: every entry is free. The matrix shown is the start value that the fitting routines use."))
      if (!ly$k) return(shiny::tags$p(class = "small text-muted", "This structure has no parameter besides the standard deviation(s)."))
      rg <- .atlas_range(id, length(tm), tm)
      lapply(seq_len(ly$k), function(i) shiny::sliderInput(paste0("a_par_", id, "_", i), ly$labels[i], rg$lo[i], rg$hi[i], round(rg$start[i], 2), step = 0.01))
    })
    atlas <- shiny::reactive({
      tm <- atlas_times(); id <- input$a_id
      shiny::validate(shiny::need(!is.null(tm), "Enter at least two different visit times."))
      p <- length(tm); ly <- .atlas_layout(id, p)
      pars <- if (ly$k && !ly$un) vapply(seq_len(ly$k), function(i) { v <- input[[paste0("a_par_", id, "_", i)]]; if (is.null(v)) NA_real_ else v }, 0) else NULL
      shiny::req(is.null(pars) || !anyNA(pars), input$a_sd)
      .atlas_matrices(id, p, tm, input$a_sd, input$a_step %||% 0, pars)
    })
    output$a_message <- shiny::renderUI({
      a <- atlas()
      if (!a$ok) .alert(paste0("This combination of values does not give a valid covariance matrix: ", a$message), "warning") else NULL
    })
    output$a_matrix <- shiny::renderPlot({ a <- atlas(); shiny::req(a$ok); .atlas_plot_matrix(a) })
    output$a_decay <- shiny::renderPlot({ a <- atlas(); shiny::req(a$ok); .atlas_plot_decay(a) })
    output$a_help <- shiny::renderUI({ shiny::req(input$a_id); .help_card("cov", input$a_id, open = c("use", "body")) })

    # Script and export ------------------------------------------------------------------------
    output$export_gate <- shiny::renderUI({
      shiny::req(goal())
      if (is.null(S())) return(.alert("Choose the data first.", "secondary"))
      bslib::layout_columns(col_widths = c(8, 4),
        shiny::tagList(bslib::card(bslib::card_header("The analysis as an R script"), shiny::uiOutput("script_out")),
                       bslib::card(bslib::card_header("Decision report"), shiny::uiOutput("decision_out"))),
        shiny::tagList(bslib::card(bslib::card_header("Download"),
          shiny::downloadButton("dl_script", "Script (.R)", class = "btn-sm mb-2"), shiny::tags$br(),
          shiny::checkboxInput("x_session_data", "Include the analysis data in the journal"),
          shiny::downloadButton("dl_session", "Session journal (.rds)", class = "btn-sm mb-2"),
          shiny::helpText("Use Restore a session on the Data tab to reopen the journal.")),
          bslib::card(bslib::card_header("Write all results to a folder"),
            shiny::textInput("x_dir", "Folder", file.path(getwd(), "lmmlab-results")),
            shiny::checkboxGroupInput("x_what", NULL, c("script", "session", "tables", "plots"), selected = c("script", "session", "tables")),
            shiny::actionButton("apply_export", "Write", class = "btn-outline-primary"), shiny::uiOutput("x_done"))))
    })
    script_text <- shiny::reactive({ s <- S(); shiny::req(s, goal()); paste(lmm_session_script(s), collapse = "\n") })
    output$script_out <- shiny::renderUI(shiny::tags$pre(class = "lmm-code", script_text()))
    decision <- shiny::reactive(.app_decision(S()))
    rationale_id <- function(d) paste0("decision_rationale_", .hash_object(d$key))
    decision_report <- shiny::reactive({
      shiny::req(goal(), decision())
      .app_decision_report(S(), decision())
    })
    output$decision_out <- shiny::renderUI({
      shiny::req(goal())
      d <- decision()
      if (is.null(d)) return(.alert("Run diagnostics for a chosen model to create the report.", "secondary"))
      shiny::tagList(
        shiny::textAreaInput(rationale_id(d), "Reason for choosing this model", .app_decision_rationale(S(), d)),
        shiny::actionButton("save_rationale", "Save reason", class = "btn-outline-primary"),
        shiny::downloadButton("dl_decision", "Decision report (.html)"),
        shiny::tags$details(shiny::tags$summary("Preview report"), decision_report()))
    })
    shiny::observeEvent(input$save_rationale, {
      shiny::req(goal(), decision())
      d <- decision()
      value <- input[[rationale_id(d)]]
      shiny::req(!is.null(value))
      s <- S()
      s$app_context$rationale <- list(key = d$key, text = trimws(value))
      S(s)
    })
    output$dl_decision <- shiny::downloadHandler("lmmlab-decision.html", function(file) {
      .app_write_decision(decision_report(), file)
    })
    output$dl_script <- shiny::downloadHandler("lmmlab-analysis.R", function(file) writeLines(script_text(), file))
    output$dl_session <- shiny::downloadHandler("lmmlab-session.rds", function(file) {
      shiny::req(goal())
      lmm_session_save(S(), file, include_data = isTRUE(input$x_session_data))
    })
    shiny::observeEvent(input$apply_export, {
      dir <- input$x_dir
      if (dir.exists(dir) && length(list.files(dir))) return(shiny::showNotification(paste0("The folder '", dir, "' is not empty; choose another one."), type = "warning", duration = 10))
      do("export", dir = dir, what = input$x_what)
    })
    output$x_done <- shiny::renderUI({
      files <- st()$exported
      if (length(files)) shiny::tags$div(class = "small mt-2", paste0("Written: ", paste(files, collapse = ", ")))
    })
  }
}

.app_start_fitting <- function(session, checkpoint) {
  process <- callr::r_bg(function(session, checkpoint) {
    lmmlab::lmm_session_do(session, "fit", .checkpoint = checkpoint)
  }, args = list(session = session, checkpoint = checkpoint), supervise = TRUE, stdout = NULL, stderr = NULL)
  list(process = process, session = session, total = session$state$plan$n_fits,
       cache = .fit_checkpoint_dir(session$state$plan, checkpoint))
}

`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a

# Roles applied, or proposed from the data when none were applied yet; .rv() gives one slot as a string, "" for none
.roles_prev <- function(s) {
  # exact names: `$` would match `study0` for `study` while the roles are not applied
  study <- s$state[["study"]]
  if (!is.null(study)) study$roles else lmm_propose_roles(s$state[["study0"]])$roles
}
.rv <- function(roles, slot) { v <- roles[[slot]]; if (is.null(v) || !length(v) || all(is.na(v))) "" else v[1L] }

# Entry points ---------------------------------------------------------------------------------
#' Interactive application
#'
#' A Shiny application for the whole analysis: data, roles, model, covariance structures, plan and
#' fit, comparison and selection, diagnostics, and the script of the analysis. It calls the same
#' functions as the scripting API through [lmm_session_do()], so the analysis built in the app is a
#' session journal: the last tab shows it as an R script and offers it for download, with
#' optional data. The analysis starts with the required Analysis goal. After diagnostics, the
#' Script and export tab offers an HTML decision report. Restore a saved journal with data from
#' Analysis goal or restore it from Data. Journals without data need
#' the original data source. Restoration replays the analysis through the saved step. Every
#' covariance structure has an explanation (formula, number of parameters, when to use it, what to
#' watch for), and the atlas tab draws the matrix a structure implies for parameters you choose.
#'
#' The packages shiny and bslib are needed; they are suggested, not required.
#'
#' @param data Optional data frame to start with. Without it the Data tab offers the data frames
#'   of the R session, a file or an example.
#' @param name Name recorded for `data`.
#' @param start Open the analysis at Analysis goal (`"data"`, the default) or open the atlas (`"atlas"`).
#' @return `lmm_app()` returns a Shiny app object. `lmm_run()` runs it. `lmm_addin()` and
#'   `lmm_addin_atlas()` are the RStudio addins (menu Addins).
#' @examples
#' if (interactive()) lmm_run()
#' @export
lmm_app <- function(data = NULL, name = NULL, start = c("data", "atlas")) {
  .app_check()
  start <- match.arg(start)
  shiny::addResourcePath("lmmlab-www", system.file("app", "www", package = "lmmlab"))
  initial <- if (!is.null(data)) lmm_session(as.data.frame(data), if (is.null(name)) deparse(substitute(data))[1L] else name)
  shiny::shinyApp(.app_ui(), .app_server(initial, start))
}

#' @rdname lmm_app
#' @param viewer `"pane"` (the
#'   Viewer pane of RStudio) or `"window"` (default; the RStudio viewer window or the browser).
#' @param ... Passed to [lmm_app()].
#' @export
lmm_run <- function(..., viewer = c("pane", "window")) {
  viewer <- match.arg(viewer)
  app <- lmm_app(...)
  lb <- if (viewer == "pane" && requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) shiny::paneViewer(minHeight = 600) else TRUE
  shiny::runApp(app, launch.browser = lb)
}

#' @rdname lmm_app
#' @export
lmm_addin <- function() lmm_run()

#' @rdname lmm_app
#' @export
lmm_addin_atlas <- function() lmm_run(start = "atlas")
