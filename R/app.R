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

.html_table <- function(df, cls = "table table-sm table-striped lmm-table") {
  tg <- shiny::tags
  if (is.null(df) || !nrow(df)) return(NULL)
  tg$div(class = "table-responsive", tg$table(class = cls,
    tg$thead(tg$tr(lapply(names(df), tg$th))),
    tg$tbody(lapply(seq_len(nrow(df)), function(i) tg$tr(lapply(df[i, , drop = FALSE], function(v) tg$td(.fmt_cell(v))))))))
}

.alert <- function(text, type = "info") shiny::tags$div(class = paste0("alert alert-", type, " py-2"), text)

.printed <- function(x) paste(utils::capture.output(print(x)), collapse = "\n")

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
    .navbar-brand img { margin-right: 8px; }"))
  gate <- function(id) shiny::uiOutput(id)
  bslib::page_navbar(
    title = tg$span(tg$img(src = "lmmlab-www/icon-small.png", height = 30), "lmmlab"),
    id = "nav", theme = theme, fillable = FALSE, lang = "en",
    header = shiny::tagList(css, .math_head(), tg$head(tg$script(src = "lmmlab-www/lmmlab-plot-nav.js")),
                            tg$div(class = "container-fluid pt-2", shiny::uiOutput("stepper"))),
    bslib::nav_panel("1 Data", value = "data", bslib::layout_columns(col_widths = c(4, 8),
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
      bslib::card(bslib::card_header("Preview"), shiny::uiOutput("data_preview")))),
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
    bslib::nav_panel("Atlas of structures", value = "atlas", .atlas_ui()),
    bslib::nav_panel("Atlas of diagnostics", value = "datlas", .datlas_ui()),
    bslib::nav_panel("Script and export", value = "export", gate("export_gate")),
    bslib::nav_spacer(),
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
    csv = utils::read.csv(path, stringsAsFactors = FALSE),
    tsv = , txt = utils::read.delim(path, stringsAsFactors = FALSE),
    rds = readRDS(path),
    xpt = if (requireNamespace("haven", quietly = TRUE)) haven::read_xpt(path) else foreign::read.xport(path),
    .abort(paste0("Files of type '.", ext, "' are not supported; use csv, tsv, txt, rds or xpt."), "lmmlab_bad_data"))
  if (!is.data.frame(d)) .abort("The file does not contain a data frame.", "lmmlab_bad_data")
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
      s <- S()
      if (is.null(s)) return(FALSE)
      r <- tryCatch(lmm_session_do(s, action, ...), error = function(e) { toast(e); NULL })
      if (is.null(r)) return(FALSE)
      S(r); TRUE
    }
    need <- function(state, msg) if (!have(state)) .alert(msg, "secondary") else NULL
    if (!identical(start, "data")) session$onFlushed(function() bslib::nav_select("nav", start, session = session), once = TRUE)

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
      p <- picked(); shiny::req(p)
      r <- tryCatch(lmm_session(p$data, p$name), error = function(e) { toast(e); NULL })
      if (!is.null(r)) { last_struct(NULL); S(r); bslib::nav_select("nav", "roles") }
    })
    shiny::observeEvent(input$restore_session, {
      file <- input$restore_file$datapath
      if (is.null(file)) return(shiny::showNotification("Choose a session journal first.", type = "warning"))
      source <- input$restore_source %||% "embedded"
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
      bslib::nav_select("nav", .app_resume_tab(restored$state), session = session)
      shiny::showNotification(paste("Session restored:", restored$data_name), type = "message")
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
          if (!is.na(r$time_cat) && !is.na(r$time_cont))
            shiny::selectInput("m_time", "How does time enter the mean?", c("Automatic" = "", "As a visit factor" = "cat", "As a numeric time" = "cont"), selected = if (is.null(prev$time)) "" else prev$time),
          if (!is.na(r$group)) shiny::checkboxInput("m_inter", "Group-by-time interaction", if (is.null(prev$interaction)) TRUE else prev$interaction),
          if (!is.na(r$baseline)) shiny::checkboxInput("m_bbt", "Baseline-by-time interaction", isTRUE(prev$baseline_by_time)),
          shiny::textInput("m_fixed", "Fixed-effects formula (empty: built from the roles)", fixed,
                           placeholder = "e.g. FEV1 ~ ARMCD * AVISIT + FEV1_BL"),
          shiny::helpText("No random-effect terms here; the structures are chosen in the next step."),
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
      shiny::tags$pre(class = "lmm-code", .printed(st()$spec))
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
      time_input <- function(id, arg, label, default) {
        shiny::selectInput(id, label, c(stats::setNames("", default), cols[[arg]]),
                           selected = prev$component[[arg]] %||% "")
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
              time_input("s_random_time", "random_time", "Random slope time", "Use continuous time role"),
              if (gauss) shiny::tagList(
                time_input("s_correlation_time", "correlation_time", "Spatial correlation time", "Use continuous time role"),
                time_input("s_variance_by", "variance_by", "Residual variance by (nlme or glmmTMB with VC)", "Use residual structure default")),
              shiny::tags$p(class = "small text-muted",
                "Spatial correlation time applies to spatial candidates. AR1 uses the visit index. The candidate list shows which engines can fit each model."))),
          shiny::actionButton("apply_struct", "Build the candidate list", class = "btn-primary")),
        shiny::tagList(shiny::uiOutput("struct_detail"),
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
    shiny::observeEvent(input$apply_struct, {
      gauss <- st()$spec$family == "gaussian"
      space <- if (gauss) input$s_space else "ranef"
      if (!length(space)) return(shiny::showNotification("Choose at least one model space.", type = "warning"))
      a <- list(space = space)
      if (any(space %in% c("marginal", "mixed"))) { r <- picked_ids("cov"); if (!length(r)) return(shiny::showNotification("Choose at least one residual structure.", type = "warning")); if (length(r) < length(all_ids$cov)) a$resid <- r }
      if (any(space %in% c("ranef", "mixed"))) { g <- picked_ids("ranef"); if (!length(g)) return(shiny::showNotification("Choose at least one random-effects structure.", type = "warning")); if (length(g) < length(all_ids$ranef)) a$ranef <- g }
      args <- c(if (any(space %in% c("ranef", "mixed"))) "random_time",
                if (any(space %in% c("marginal", "mixed"))) c("correlation_time", "variance_by"))
      component <- list()
      for (arg in args) {
        value <- input[[paste0("s_", arg)]] %||% ""
        if (nzchar(value)) component[[arg]] <- value
      }
      a <- c(a, component)
      if (!is.null(component$correlation_time)) {
        cl <- lmm_cov_list()
        spatial <- intersect(r, cl$id[cl$requires == "time_coordinate"])
        a$correlation_time <- if (length(spatial)) {
          stats::setNames(rep(component$correlation_time, length(spatial)), spatial)
        }
      }
      if (do.call(do, c(list("structures"), a))) {
        last_struct(list(space = space, resid = a$resid, ranef = a$ranef, args = a, component = component))
      }
    })
    output$cands_out <- shiny::renderUI({
      if (!have("cands")) return(.alert("The candidate list appears here.", "secondary"))
      tb <- st()$cands$table
      eq <- tb[grepl("equally spaced", ifelse(is.na(tb$reason), "", tb$reason), fixed = TRUE), , drop = FALSE]
      sp <- unique(stats::na.omit(c(eq$resid, eq$ranef)))
      args <- last_struct()$component
      kept <- sum(tb$status == "kept")
      shiny::tagList(
        shiny::tags$p(sprintf("Candidates kept: %d of %d", kept, nrow(tb))),
        if (length(args)) shiny::tags$p(class = "small text-muted",
          paste(paste(names(args), unlist(args), sep = " = "), collapse = " \u00b7 ")),
        .html_table(tb[, c("cand", "design", "resid", "ranef", "status", "reason", "engines")]),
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
    output$plan_out <- shiny::renderUI({ if (!have("plan")) .alert("The plan appears here.", "secondary") else shiny::tags$pre(class = "lmm-code", .printed(st()$plan)) })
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
      if (!identical(S(), task$session)) {
        shiny::showNotification("The analysis changed during fitting. Completed jobs are available when you rerun that plan.", type = "message")
        return()
      }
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
      .html_table(t[order(t$group, t$rank), cols, drop = FALSE])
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
      if (is.null(S())) return(.alert("Choose the data first.", "secondary"))
      bslib::layout_columns(col_widths = c(8, 4),
        bslib::card(bslib::card_header("The analysis as an R script"), shiny::uiOutput("script_out")),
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
    script_text <- shiny::reactive({ s <- S(); shiny::req(s); paste(lmm_session_script(s), collapse = "\n") })
    output$script_out <- shiny::renderUI(shiny::tags$pre(class = "lmm-code", script_text()))
    output$dl_script <- shiny::downloadHandler("lmmlab-analysis.R", function(file) writeLines(script_text(), file))
    output$dl_session <- shiny::downloadHandler("lmmlab-session.rds", function(file) {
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
#' optional data. Restore a saved journal from the Data tab. Journals without data need
#' the original data source. Restoration replays the analysis through the saved step. Every
#' covariance structure has an explanation (formula, number of parameters, when to use it, what to
#' watch for), and the atlas tab draws the matrix a structure implies for parameters you choose.
#'
#' The packages shiny and bslib are needed; they are suggested, not required.
#'
#' @param data Optional data frame to start with. Without it the first tab offers the data frames
#'   of the R session, a file or an example.
#' @param name Name recorded for `data`.
#' @param start The tab to open: `"data"` (default) or `"atlas"`.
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
