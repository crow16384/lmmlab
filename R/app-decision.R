# Analysis goal and decision report -----------------------------------------------------------

.goal_effects <- c("Treatment contrast at a target visit" = "visit", "Change over time" = "trend",
                   "Prediction or another goal" = "other")
.goal_targets <- c("Population average" = "population", "Conditional on participant effects" = "conditional",
                   "To be decided" = "undecided")
.goal_times <- c("Planned visits" = "planned", "Actual observation times" = "actual", "Both" = "both")

.app_goal_ui <- function(goal) {
  bslib::card(bslib::card_header("Analysis goal"),
    shiny::selectInput("goal_effect", "Primary analysis goal", c("Choose a goal" = "", .goal_effects),
                       selected = goal$effect %||% ""),
    shiny::textAreaInput("goal_hypothesis", "Primary hypothesis or analysis question", goal$hypothesis %||% "",
                         placeholder = "For example, compare treatment groups at week 8"),
    shiny::selectInput("goal_target", "How should the effect be interpreted?",
                       c("Choose an interpretation" = "", .goal_targets), selected = goal$target %||% ""),
    shiny::selectInput("goal_time", "Which time information is available?",
                       c("Choose the available time information" = "", .goal_times), selected = goal$time %||% ""),
    shiny::actionButton("apply_goal", "Save goal and continue", class = "btn-primary"))
}

.app_goal_route <- function(goal) {
  tg <- shiny::tags
  tg$ul(
    tg$li(shiny::actionLink("goal_roles", "Roles"), " ",
      switch(goal$time, planned = "Assign the planned visit factor.",
             actual = "Assign actual observation time as a numeric role.",
             both = "Assign the planned visit factor and the actual numeric time separately.")),
    tg$li(shiny::actionLink("goal_model", "Model"), " ",
      switch(goal$effect, visit = if (goal$time == "actual")
        "Define the target time on the numeric scale and check that the mean model supports that contrast."
        else "Consider a visit factor and Group-by-time to estimate the contrast at the target visit.",
        trend = "Consider a numeric time term and check whether a linear trend fits the question.",
        other = "Check that the fixed-effects formula addresses the stated analysis question.")),
    tg$li(shiny::actionLink("goal_structures", "Structures"), " ",
      switch(goal$target, population = "For a Gaussian response, consider a marginal model. With a nonlinear link, check whether you need predictions averaged over participant effects.",
        conditional = "Consider participant random effects and check which effects the repeated observations support.",
        undecided = "Decide whether an average or a participant-specific effect addresses the question before choosing a design.")))
}

.app_decision <- function(session) {
  st <- session$state
  group <- st$diag_group
  if (is.null(group) || is.null(st$diag)) return(NULL)
  selection <- st$sel$selection[st$sel$selection$group == group, , drop = FALSE]
  if (nrow(selection) != 1L || is.na(selection$chosen)) return(NULL)
  fit <- st$sel$fit[[group]]
  if (is.null(fit) || !identical(st$diag$fit$spec_hash, fit$spec_hash)) return(NULL)
  list(selection = selection, fit = fit, key = list(group = group, job = selection$chosen,
    spec = fit$spec_hash, engine = fit$engine, comparison = .app_journal_args(session, "compare")))
}

.app_decision_rationale <- function(session, decision) {
  saved <- session$app_context$rationale
  if (!is.null(decision) && identical(saved$key, decision$key)) saved$text else ""
}

.app_decision_report <- function(session, decision) {
  tg <- htmltools::tags
  st <- session$state
  sel <- decision$selection
  fit <- decision$fit
  cmp <- st$cmp
  tab <- cmp$table
  chosen <- tab[match(sel$chosen, tab$job), , drop = FALSE]
  alternatives <- tab[tab$group == sel$group & tab$in_corridor %in% TRUE & tab$job != sel$chosen, , drop = FALSE]
  alternatives <- alternatives[order(alternatives$rank), , drop = FALSE]
  columns <- c("job", "structure", "engine", "status", cmp$criterion, "delta", "gr_status", "gr_joint_rank", "gr_min_angle_deg")
  alternatives <- alternatives[, intersect(columns, names(alternatives)), drop = FALSE]
  gr <- cmp[["gr"]]
  if (nrow(alternatives) && !is.null(gr)) {
    alternatives$gr_detail <- gr$detail[match(alternatives$job, gr$job)]
  }
  related_jobs <- c(sel$chosen, alternatives$job)
  plan_notes <- st$plan$jobs$cohort_reason[match(related_jobs, st$plan$jobs$job)]
  fit_notes <- unlist(lapply(related_jobs, function(job) {
    note <- cmp$set$fits[[job]]$reasons
    if (nrow(note)) paste0(job, " (", note$level, "): ", note$text)
  }), use.names = FALSE)
  has_note <- which(!is.na(plan_notes) & nzchar(plan_notes))
  plan_notes <- if (length(has_note)) paste0(related_jobs[has_note], ": ", plan_notes[has_note]) else character()
  goal <- session$app_context$goal
  rationale <- .app_decision_rationale(session, decision)
  htmltools::tagList(
    tg$h2("Model decision report"),
    tg$p(paste(session$data_name, sel$group, sep = " / ")),
    if (!is.null(goal)) htmltools::tagList(
      tg$h3("Analysis goal"),
      tg$p(paste(names(.goal_effects)[match(goal$effect, .goal_effects)],
                 names(.goal_targets)[match(goal$target, .goal_targets)],
                 names(.goal_times)[match(goal$time, .goal_times)], sep = " / ")),
      tg$p(style = "white-space: pre-wrap", goal$hypothesis)),
    tg$h3("Model choice"),
    tg$p(sprintf("Chosen %s (%s). Recommended %s. %s = %s, delta from best = %s. Corridor width = %s.",
      sel$chosen, if (sel$manual) "manual choice" else "automatic recommendation", sel$recommended,
      cmp$criterion, .fmt_cell(sel$value), .fmt_cell(sel$delta_to_best), .fmt_cell(cmp$corridor))),
    tg$p(sprintf("%s / %s / %s / %s. Status %s. %d observations from %d participants.",
      chosen$structure, fit$engine, fit$family, fit$estimation, fit$status, fit$nobs, fit$n_subjects)),
    tg$p(tg$strong("Fixed-effects formula "), tg$code(fit$spec$fixed$formula)),
    tg$h3("Reason for choosing this model"),
    tg$p(style = "white-space: pre-wrap", if (nzchar(rationale)) rationale else "No reason recorded."),
    tg$h3("Alternatives within the corridor"),
    if (nrow(alternatives)) .html_table(alternatives) else tg$p("No other model is within the corridor in this group."),
    tg$h3("Plan and fit notes"),
    if (length(c(plan_notes, fit_notes))) tg$ul(lapply(c(plan_notes, fit_notes), tg$li)) else tg$p("No plan or fit warnings recorded."),
    tg$h3("Diagnostics"),
    tg$pre(.printed(st$diag)))
}

.app_write_decision <- function(report, file) {
  tg <- htmltools::tags
  page <- tg$html(lang = "en",
    tg$head(tg$meta(charset = "utf-8"), tg$title("lmmlab model decision report"),
      tg$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
      tg$style(htmltools::HTML("body{font:1rem/1.5 sans-serif;max-width:70rem;margin:2rem auto;padding:0 1rem;color:#203130} h2,h3{color:#17605c} table{border-collapse:collapse} th,td{padding:.35rem .65rem;border-bottom:1px solid #d5dddd;text-align:left} pre{white-space:pre-wrap} .table-responsive{overflow:auto}"))),
    tg$body(tg$main(report)))
  writeLines(enc2utf8(c("<!doctype html>", as.character(page))), file, useBytes = TRUE)
}
