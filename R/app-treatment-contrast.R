.app_treatment_contrasts <- function(input, output, selected_fit, study) {
  info <- shiny::reactive({
    fit <- selected_fit()
    shiny::req(fit)
    tryCatch(.contrast_info(fit, shiny::isolate(study())), error = identity)
  })
  modes <- c("At selected visits" = "visits", "At selected times" = "times",
             "Difference in slopes" = "slopes")
  output$tc_controls <- shiny::renderUI({
    model <- info()
    if (inherits(model, "error")) return(.alert(conditionMessage(model), "secondary"))
    defaults <- names(model$reasons)[!nzchar(model$reasons)]
    shiny::tagList(
      bslib::layout_columns(col_widths = c(4, 4, 4),
        shiny::selectInput("tc_treatment", "Treatment", model$groups, selected = model$groups[2L]),
        shiny::selectInput("tc_reference", "Reference", model$groups, selected = model$groups[1L]),
        shiny::selectInput("tc_mode", "Comparison", modes, selected = utils::head(c(defaults, "visits"), 1L))),
      shiny::uiOutput("tc_points"))
  })
  output$tc_points <- shiny::renderUI({
    model <- info()
    mode <- input$tc_mode
    shiny::req(!inherits(model, "error"), mode %in% modes)
    if (nzchar(model$reasons[[mode]])) return(.alert(model$reasons[[mode]], "secondary"))
    shiny::tagList(
      switch(mode,
        visits = shiny::selectInput("tc_visits", paste("Visits in", model$visit),
          model$visits, selected = model$visits[1L], multiple = TRUE),
        times = shiny::tagList(
          shiny::textInput("tc_times", paste0("Times in ", model$time, " units (comma-separated)")),
          shiny::helpText("Each result is a model estimate at the specified time.", shiny::textOutput("tc_range"))),
        slopes = shiny::helpText(paste("Slopes are per unit of", model$time))),
      bslib::layout_columns(col_widths = c(4, 8),
        shiny::numericInput("tc_level", "Confidence level (%)", 95, min = 1, max = 99, step = 1),
        shiny::div(class = "align-self-end mb-3",
          shiny::actionButton("tc_run", "Calculate contrasts", class = "btn-outline-primary"))))
  })
  output$tc_range <- shiny::renderText({
    model <- info()
    pair <- c(input$tc_treatment, input$tc_reference)
    shiny::req(!inherits(model, "error"), !nzchar(model$reasons[["times"]]),
               length(pair) == 2L, !anyDuplicated(pair), all(pair %in% model$groups))
    bounds <- .contrast_time_range(model, pair[1L], pair[2L])
    if (bounds[1L] > bounds[2L]) return("The fitted time ranges of the two groups do not overlap.")
    sprintf("Shared observed time range [%s, %s].", bounds[1L], bounds[2L])
  })
  settings <- shiny::reactive({
    list(fit = selected_fit(), mode = input$tc_mode, treatment = input$tc_treatment,
         reference = input$tc_reference, level = input$tc_level,
         points = switch(input$tc_mode %||% "", visits = input$tc_visits, times = input$tc_times))
  })
  result <- shiny::reactiveVal(NULL)
  shiny::observeEvent(settings(), result(NULL), priority = 100)
  shiny::observeEvent(input$tc_run, {
    args <- settings()
    shiny::req(args$fit, args$mode, args$treatment, args$reference)
    times <- if (args$mode == "times") {
      suppressWarnings(as.numeric(strsplit(args$points %||% "", ",", fixed = TRUE)[[1L]]))
    }
    result(tryCatch(lmm_treatment_contrast(args$fit, args$treatment, args$reference,
      mode = args$mode, visits = if (args$mode == "visits") args$points, times = times,
      level = args$level / 100, study = study()), error = identity))
  })
  output$tc_result <- shiny::renderUI({
    x <- result()
    if (is.null(x)) return(NULL)
    if (inherits(x, "error")) return(.alert(conditionMessage(x), "warning"))
    scale <- paste(c(if (x$conditional) "conditional", x$scale, "scale"), collapse = " ")
    if (x$mode == "slopes") scale <- paste0(scale, ", per unit of ", x$time_variable)
    shiny::tagList(
      shiny::tags$p(paste0("Treatment \u2212 Reference on the ", scale, ". ",
        100 * x$level, "% pointwise confidence intervals and two-sided p-values.",
        if (!is.null(x$df_method)) paste0(" Degrees-of-freedom method is ", x$df_method, "."))),
      shiny::tags$p("Numeric covariates use fitted-row means. Other factors use equal weights."),
      .app_contrast_covariates("Numeric covariate means", x$numeric_covariates),
      .app_contrast_covariates("Equally weighted factor levels", x$factor_covariates),
      if ("p.holm" %in% names(x$contrast)) shiny::helpText(
        sprintf("Holm adjustment covers all %d requested comparisons.", nrow(x$contrast))),
      shiny::div(class = "table-responsive", shiny::tableOutput("tc_table")),
      if (!is.null(x$slopes)) shiny::tagList(shiny::tags$h5("Group slopes"),
        shiny::div(class = "table-responsive", shiny::tableOutput("tc_slopes"))))
  })
  output$tc_table <- shiny::renderTable({
    x <- result()
    shiny::req(x, !inherits(x, "error"))
    .app_contrast_table(x$contrast)
  }, digits = 4, na = "")
  output$tc_slopes <- shiny::renderTable({
    x <- result()
    shiny::req(x, !inherits(x, "error"), x$slopes)
    .app_contrast_table(x$slopes)
  }, digits = 4, na = "")
  invisible(result)
}

.app_contrast_covariates <- function(label, values) {
  if (!length(values)) return(NULL)
  entries <- vapply(values, function(x) paste(format(x, trim = TRUE), collapse = ", "), "")
  shiny::tags$p(shiny::tags$strong(paste0(label, ". ")),
                paste(paste(names(entries), entries, sep = " = "), collapse = " \u00b7 "))
}

.app_contrast_table <- function(x) {
  labels <- c(visit = "Visit", time = "Time", treatment = "Treatment", reference = "Reference",
              group = "Group", estimate = "Estimate", se = "SE", df = "df", lower = "Lower CI",
              upper = "Upper CI", p.value = "p-value", p.holm = "Holm p-value", reason = "Availability")
  if ("reason" %in% names(x) && !any(nzchar(x$reason))) x$reason <- NULL
  for (p in intersect(c("p.value", "p.holm"), names(x))) {
    x[[p]] <- ifelse(is.na(x[[p]]), "", format.pval(x[[p]], digits = 4, eps = 1e-16))
  }
  stats::setNames(x, unname(labels[names(x)]))
}
