# Atlas of diagnostics (tab of the app) ---------------------------------------------------------------------
# For every diagnostic plot: what it checks, how to read it, what it cannot tell, and several patterns, each drawn
# from a simulated study with a known flaw next to the healthy reference. All plots are drawn by lmm_plot().

.datlas_groups <- list(
  "Residuals" = c("resid_fitted", "qq", "hist", "resid_visit", "obs_pred"),
  "Covariance and correlation" = c("variogram", "acf", "cov_heatmap", "cor_heatmap", "cov_diff", "matrices"),
  "Subjects and random effects" = c("profiles", "blup_qq", "blup_pairs", "G_matrix", "influence"),
  "Count and binary models" = c("q_qq", "q_hist", "q_fitted", "q_visit", "calibration", "binned", "dispersion", "zeros"))

# Choices for the selector: the plots that have a text, in groups, named by their titles
.datlas_choices <- function(texts = .atlas_diag_all()) {
  reg <- .diag_plots()
  g <- lapply(.datlas_groups, function(ids) {
    ids <- ids[ids %in% names(texts)]
    stats::setNames(ids, vapply(ids, function(i) if (is.null(texts[[i]]$title)) reg[[i]]$title else texts[[i]]$title, ""))
  })
  g[lengths(g) > 0L]
}

.datlas_ui <- function() {
  tg <- shiny::tags
  bslib::layout_sidebar(
    sidebar = bslib::sidebar(width = 330, open = TRUE,
      tg$p(class = "small text-muted", "Choose a plot. The page explains what it checks and how to read it, and shows it for a healthy study and for studies with a known flaw, all simulated with fixed seeds and drawn by the same functions as your own plots."),
      shiny::selectInput("da_plot", "Plot", .datlas_choices()),
      shiny::uiOutput("da_patterns"),
      tg$p(class = "small text-muted", "The examples are simulated; none of your data is used.")),
    shiny::uiOutput("da_head"),
    shiny::uiOutput("da_examples"),
    shiny::uiOutput("da_text"))
}

.datlas_server <- function(input, output, session) {
  texts <- .atlas_diag_all()
  cur <- shiny::reactive({ shiny::req(input$da_plot); texts[[input$da_plot]] })
  pat <- shiny::reactive({
    p <- cur()$patterns; shiny::req(length(p) > 0L)
    sel <- input$da_pattern
    if (is.null(sel) || !sel %in% names(p)) names(p)[min(2L, length(p))] else sel
  })
  ex <- function(plot, pattern) {
    shiny::withProgress(message = "Simulating and fitting the example", value = 0.5,
      tryCatch(.atlas_example(plot, pattern), error = function(e) list(error = conditionMessage(e))))
  }

  output$da_patterns <- shiny::renderUI({
    p <- cur()$patterns
    ch <- stats::setNames(names(p), vapply(p, function(z) if (is.null(z$title)) z$id else z$title, ""))
    shiny::radioButtons("da_pattern", "Pattern", ch, selected = names(p)[min(2L, length(p))])
  })

  output$da_head <- shiny::renderUI({
    h <- cur(); tg <- shiny::tags
    bslib::card(class = "lmm-help", bslib::card_header(tg$strong(h$title)),
      bslib::card_body(
        bslib::accordion(open = c("checks", "reading"), multiple = TRUE,
          bslib::accordion_panel("What it checks", h$checks, value = "checks"),
          bslib::accordion_panel("How to read it", h$reading, value = "reading"),
          bslib::accordion_panel("What it cannot tell you", h$cannot, value = "cannot"))))
  })

  # Plots with labels in the cells are drawn at a higher resolution, so that the labels are about 11 pixels high
  ref_plot <- function() { e <- ex(input$da_plot, "healthy"); shiny::req(is.null(e$error)); e$plot }
  sel_plot <- function() { e <- ex(input$da_plot, pat()); shiny::req(is.null(e$error)); e$plot }
  output$da_ref <- shiny::renderPlot(ref_plot())
  output$da_sel <- shiny::renderPlot(sel_plot())
  output$da_ref_w <- shiny::renderPlot(ref_plot(), res = 110)
  output$da_sel_w <- shiny::renderPlot(sel_plot(), res = 110)

  output$da_examples <- shiny::renderUI({
    p <- pat(); tg <- shiny::tags
    wide <- identical(cur()$wide, "yes")                                                  # plots with labels in the cells need the full width
    h <- if (wide) "430px" else "380px"
    id <- function(x) if (wide) paste0(x, "_w") else x
    if (identical(p, "healthy"))
      bslib::card(bslib::card_header("A healthy study"), shiny::plotOutput(id("da_sel"), height = if (wide) h else "400px"))
    else
      bslib::layout_columns(col_widths = if (wide) c(12, 12) else c(6, 6),
        bslib::card(bslib::card_header(tg$span("Healthy ", tg$span(class = "badge bg-success", "reference"))), shiny::plotOutput(id("da_ref"), height = h)),
        bslib::card(bslib::card_header(tg$span(cur()$patterns[[p]]$title, " ", tg$span(class = "badge bg-warning text-dark", "pattern"))), shiny::plotOutput(id("da_sel"), height = h)))
  })

  output$da_text <- shiny::renderUI({
    p <- pat(); t <- cur()$patterns[[p]]; tg <- shiny::tags
    e <- ex(input$da_plot, p)
    if (!is.null(e$error)) return(.alert(paste0("The example could not be built: ", e$error), "warning"))
    para <- function(h, x) if (is.null(x)) NULL else tg$div(tg$h6(class = "mb-1", h), tg$p(x))
    bslib::card(bslib::card_header(t$title),
      bslib::card_body(
        para("What you see", t$see), para("Likely cause", t$cause), para("What to try", t$try),
        if (length(e$numbers)) tg$div(class = "alert alert-light small", tg$strong("In this example. "), tg$ul(class = "mb-1", lapply(e$numbers, tg$li))),
        tg$p(class = "small text-muted mb-0", tg$strong("Simulated study: "), e$scenario)))
  })
}
