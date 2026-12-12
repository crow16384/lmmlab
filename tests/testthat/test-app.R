# The app: help texts, atlas, the server logic (shiny::testServer), entry points ---------------------

hlp <- lmmlab:::.app_help_all()
cov_ids <- lmm_cov_list()$id
ranef_ids <- lmm_ranef_list()$id

test_that("the help texts cover the registry, and only it", {
  expect_setequal(names(hlp), c(paste0("cov:", cov_ids), paste0("ranef:", ranef_ids), paste0("space:", c("marginal", "ranef", "mixed"))))
  need <- c("title", "short", "use", "watch", "body")
  for (n in names(hlp)) {
    h <- hlp[[n]]
    expect_true(all(vapply(need, function(k) is.character(h[[k]]) && nzchar(h[[k]]), NA)), info = n)
    expect_match(h$short, "[.]$", info = n)                                     # one full sentence
    expect_gt(nchar(h$body), 80)                                                # an explanation, not a label
  }
  for (n in names(hlp)[grepl("^(cov|ranef):", names(hlp))]) {
    expect_true(nzchar(hlp[[n]]$formula %||% "") || grepl("^ranef:", n), info = n)
    expect_true(nzchar(hlp[[n]]$npar), info = n)
  }
})

test_that("every formula is TeX that the bundled KaTeX renders, and the card carries it", {
  skip_if_not_installed("V8")
  ff <- vapply(hlp, function(h) h$formula %||% NA_character_, "")
  ff <- ff[!is.na(ff)]
  expect_length(ff, 19L)
  expect_false(any(grepl("[\u00b7\u03c3\u03c1\u2212\u00b2]", ff)))            # TeX, not Unicode pseudo-text
  www <- system.file("app", "www", package = "lmmlab")
  ctx <- V8::v8(); ctx$source(file.path(www, "katex", "katex.min.js"))
  ctx$assign("tex", unname(ff))
  bad <- ctx$eval("tex.map(function(t, i){ try { katex.renderToString(t, {throwOnError: true}); return ''; } catch (e) { return i + ': ' + String(e); } }).join('')")
  expect_identical(bad, "")
  expect_error(ctx$eval("katex.renderToString('\\\\sigma_{', {throwOnError: true})"))          # the check can fail
  card <- as.character(lmmlab:::.help_card("cov", "AR1"))
  expect_match(card, 'class="lmm-tex"', fixed = TRUE); expect_match(card, "rho^{", fixed = TRUE)
  for (f in c("katex/katex.min.js", "katex/katex.css", "katex/KaTeX-MIT.txt", "katex/KaTeX-fonts-OFL.txt", "lmmlab-math.js", "katex/fonts/KaTeX_Main-Regular.woff2"))
    expect_true(file.exists(file.path(www, f)), info = f)
  css <- paste(readLines(file.path(www, "katex", "katex.css"), warn = FALSE), collapse = "")
  refs <- regmatches(css, gregexpr("fonts/[A-Za-z_0-9-]+[.]woff2", css))[[1L]]
  expect_true(length(refs) > 10L); expect_true(all(file.exists(file.path(www, "katex", unique(refs)))))
  ui <- as.character(htmltools::renderTags(lmmlab:::.math_head())$head)
  expect_match(ui, "lmmlab-www/katex/katex.min.js", fixed = TRUE); expect_match(ui, "lmmlab-www/lmmlab-math.js", fixed = TRUE)
})

test_that("the number of parameters in the texts equals the registry for several numbers of visits", {
  for (id in cov_ids) for (p in 2:8) {
    if (p < lmm_cov(id)$min_p) next
    expect_equal(lmmlab:::.help_npar(hlp[[paste0("cov:", id)]], p), lmm_cov_npar(id, p), info = paste(id, p))
  }
  rl <- lmm_ranef_list()
  for (id in ranef_ids) expect_equal(lmmlab:::.help_npar(hlp[[paste0("ranef:", id)]], 5), as.numeric(rl$npar[rl$id == id]), info = id)
})

test_that("the help parser reads blocks, ignores comments and joins the paragraph", {
  x <- c("# comment", "# another", "", "## cov:X", "title: A title", "short: One line.", "npar: 2", "", "First part", "# a comment inside a block", "second part.", "", "## cov:Y", "title: Next")
  h <- lmmlab:::.parse_help(x)
  expect_equal(names(h), c("cov:X", "cov:Y"))
  expect_equal(h[["cov:X"]]$title, "A title"); expect_equal(h[["cov:X"]]$body, "First part second part."); expect_equal(h[["cov:Y"]]$body, "")
  expect_equal(lmmlab:::.parse_help(character()), list())
  expect_error(lmmlab:::.app_help("cov", "NOPE"), class = "lmmlab_bad_arg")
})

test_that("the atlas builds the matrices of the registry", {
  am <- lmmlab:::.atlas_matrices
  # layout: standard deviations + other parameters = number of parameters
  for (id in cov_ids) for (p in c(4L, 6L)) {
    ly <- lmmlab:::.atlas_layout(id, p)
    expect_equal(ly$n_sd + ly$k, lmm_cov_npar(id, p), info = paste(id, p))
    expect_length(ly$labels, ly$k)
  }
  # every structure gives a valid pair of matrices at its start values
  for (id in cov_ids) {
    t <- if (lmm_cov(id)$requires == "time_coordinate") c(0, 1, 2, 4, 7) else 1:5
    a <- am(id, length(t), t)
    expect_true(a$ok, info = id); expect_equal(a$cov, t(a$cov)); expect_equal(unname(diag(a$cor)), rep(1, 5)); expect_equal(dimnames(a$cov)[[1L]], format(t))
  }
  # by hand: AR1, sd 2, rho 0.5
  a <- am("AR1", 4, 1:4, 2, 0, 0.5)
  expect_equal(unname(a$cov[1, ]), 4 * 0.5^(0:3)); expect_equal(unname(a$cor[1, 3]), 0.25)
  # compound symmetry
  a <- am("CS", 3, 1:3, 3, 0, 0.4); expect_equal(unname(a$cov[2, 3]), 9 * 0.4); expect_equal(unname(diag(a$cov)), rep(9, 3))
  # heterogeneous: the standard deviation moves by the step per visit
  a <- am("CSH", 4, 1:4, 1, 0.5, 0.3); expect_equal(unname(diag(a$cov)), (1 + 0.5 * 0:3)^2); expect_equal(unname(a$cor[1, 4]), 0.3)
  a <- am("DIAG_HET", 3, 1:3, 2, 1); expect_equal(unname(diag(a$cov)), (2 + 0:2)^2); expect_equal(unname(a$cov[1, 2]), 0)
  # spatial: the correlation depends on the time distance, not on the index
  t <- c(0, 1, 3, 7); a <- am("SP_EXP", 4, t, 1, 0, 2)
  expect_equal(unname(a$cor[1, ]), exp(-t / 2)); expect_equal(unname(a$cor[2, 3]), exp(-2 / 2))
  a <- am("SP_LIN", 4, t, 1, 0, 4); expect_equal(unname(a$cor[1, ]), pmax(0, 1 - t / 4))
  # ARMA(1,1): r(1) and the geometric decay
  phi <- 0.6; th <- 0.3; a <- am("ARMA11", 4, 1:4, 1, 0, c(phi, th)); r1 <- (1 + phi * th) * (phi + th) / (1 + 2 * phi * th + th^2)
  expect_equal(unname(a$cor[1, 2:4]), r1 * phi^(0:2))
  # an invalid value is reported, with the registry's message, and not raised
  bad <- am("AR1", 4, 1:4, 1, 0, 1.2); expect_false(bad$ok); expect_match(bad$message, "|rho| < 1", fixed = TRUE)
  # the start values of the sliders lie in the slider ranges
  for (id in setdiff(cov_ids, c("VC", "DIAG_HET", "UN"))) {
    t <- if (lmm_cov(id)$requires == "time_coordinate") c(0, 1, 2, 4, 7) else 1:5
    rg <- lmmlab:::.atlas_range(id, 5, t); expect_true(all(rg$start >= rg$lo & rg$start <= rg$hi), info = id)
  }
  expect_null(lmmlab:::.atlas_range("VC", 4, 1:4))
})

test_that("the atlas plots are ggplots of the matrices", {
  a <- lmmlab:::.atlas_matrices("AR1", 4, 1:4, 2, 0, 0.5)
  p <- lmmlab:::.atlas_plot_matrix(a); expect_s3_class(p, "ggplot"); expect_equal(nrow(p$data), 2 * 16)
  expect_equal(sort(unique(p$data$value[p$data$what == "Correlation"])), sort(unique(as.vector(round(a$cor, 12)))), tolerance = 1e-10)
  d <- lmmlab:::.atlas_plot_decay(a); expect_s3_class(d, "ggplot"); expect_equal(d$data$correlation, unname(a$cor[1, ])); expect_equal(d$data$distance, 0:3)
  a <- lmmlab:::.atlas_matrices("SP_EXP", 4, c(0, 1, 3, 7), 1, 0, 2)                  # distance is the time, not the index
  d <- lmmlab:::.atlas_plot_decay(a); expect_equal(d$data$distance, c(0, 1, 3, 7)); expect_equal(d$data$correlation, exp(-c(0, 1, 3, 7) / 2))
})

test_that("the diagnostic plot notes cover the registry of plots", {
  expect_setequal(names(lmmlab:::.plot_notes), names(lmmlab:::.diag_plots()))
  expect_true(all(nchar(lmmlab:::.plot_notes) > 80))
})

test_that("data sources: files and examples", {
  d <- data.frame(id = 1:3, y = c(1.5, 2, 3))
  f <- tempfile(fileext = ".csv"); utils::write.csv(d, f, row.names = FALSE)
  expect_equal(lmmlab:::.read_upload(f, "x.csv"), d)
  g <- tempfile(fileext = ".rds"); saveRDS(d, g); expect_equal(lmmlab:::.read_upload(g, "x.RDS"), d)
  h <- tempfile(fileext = ".tsv"); utils::write.table(d, h, sep = "\t", row.names = FALSE); expect_equal(lmmlab:::.read_upload(h, "x.tsv"), d)
  expect_error(lmmlab:::.read_upload(f, "x.xlsx"), class = "lmmlab_bad_data")
  saveRDS(1:3, g); expect_error(lmmlab:::.read_upload(g, "x.rds"), "does not contain a data frame")
  ex <- lmmlab:::.examples(); expect_true("Loblolly" %in% ex)
  lb <- lmmlab:::.example_data("Loblolly"); expect_equal(lb$name, "Loblolly"); expect_type(lb$data$Seed, "character"); expect_equal(nrow(lb$data), 84L)
})

test_that("delimited uploads preserve headers and reject ambiguous columns", {
  f <- tempfile()
  on.exit(unlink(f))
  for (ext in c("csv", "tsv", "txt")) {
    sep <- if (ext == "csv") "," else "\t"
    writeLines(c(paste("visit day", "visit.day", sep = sep), paste(1, 2, sep = sep)), f)
    name <- paste0("data.", ext)
    expect_identical(names(lmmlab:::.read_upload(f, name)), c("visit day", "visit.day"))
    writeLines(c(paste("visit", "visit", sep = sep), paste(1, 2, sep = sep)), f)
    expect_error(lmmlab:::.read_upload(f, name), class = "lmmlab_bad_data")
    writeLines(c(paste("visit", "", sep = sep), paste(1, 2, sep = sep)), f)
    expect_error(lmmlab:::.read_upload(f, name), "missing or empty", class = "lmmlab_bad_data")
  }
})

test_that("entry points and the addin file", {
  skip_if_not_installed("shiny"); skip_if_not_installed("bslib")
  app <- lmm_app(); expect_s3_class(app, "shiny.appobj")
  app2 <- lmm_app(datasets::Loblolly, "L"); expect_s3_class(app2, "shiny.appobj")
  expect_error(lmmlab:::.app_check(c("shiny", "nopkgone", "nopkgtwo")), class = "lmmlab_missing_pkg")
  msg <- tryCatch(lmmlab:::.app_check(c("nopkgone", "nopkgtwo")), error = conditionMessage)
  expect_match(msg, "install.packages(c(\"nopkgone\", \"nopkgtwo\"))", fixed = TRUE)
  expect_true(lmmlab:::.app_check(c("shiny", "bslib")))
  dcf <- read.dcf(system.file("rstudio", "addins.dcf", package = "lmmlab"))
  expect_equal(dcf[, "Binding"], c("lmm_addin", "lmm_addin_atlas"))
  expect_true(all(dcf[, "Binding"] %in% getNamespaceExports("lmmlab")))
  expect_true(all(dcf[, "Interactive"] == "true"))
  expect_true(all(nzchar(system.file("app", "www", c("icon.png", "icon-small.png"), package = "lmmlab"))))
  expect_error(lmm_run(viewer = "tab"))
})

test_that("the server builds the same session as the API, step by step", {
  skip_if_not_installed("shiny"); skip_if_not_installed("bslib"); skip_if_not_installed("mmrm")
  skip_on_cran()
  d <- as.data.frame(mmrm::fev_data)
  roles <- list(response = "FEV1", subject = "USUBJID", time_cat = "AVISIT", group = "ARMCD", baseline = "FEV1_BL", covariates = c("RACE", "SEX"))
  keep <- c("CS", "AR1", "UN")
  api <- lmm_session(d, "fev_data")
  api <- do.call(lmm_session_do, c(list(api, "roles"), roles))
  api <- lmm_session_do(api, "model", family = "gaussian")
  api <- lmm_session_do(api, "structures", space = "marginal", resid = keep)
  api <- lmm_session_do(api, "plan"); api <- lmm_session_do(api, "fit"); api <- lmm_session_do(api, "compare")
  api <- lmm_session_do(api, "select"); api <- lmm_session_do(api, "diagnose", influence = "no")
  shiny::testServer(lmmlab:::.app_server(NULL), {
    .complete_test_goal(session)
    session$setInputs(src = "example", df_example = "fev_data"); session$setInputs(use_data = 1)
    expect_false(have("study"))                                                    # the roles are not applied yet
    steps <- function() lengths(regmatches(as.character(output$stepper$html), gregexpr("lmm-step done", as.character(output$stepper$html))))
    expect_equal(steps(), 1L)                                                      # only the data step is done
    expect_equal(lmmlab:::.rv(lmmlab:::.roles_prev(S()), "subject"), "USUBJID")   # the proposal fills the controls
    # a wrong choice is reported and changes nothing
    before <- S()$journal
    session$setInputs(r_response = "", r_subject = "USUBJID", r_kind = "visit", r_time_cat = "AVISIT", r_group = "", r_baseline = "", r_covariates = NULL, r_cluster = "", r_weights = "", r_ignore = NULL, apply_roles = 1)
    expect_true(have("study")); expect_true(lmm_has_errors(st()$study$issues)); expect_false(have("spec"))
    session$setInputs(r_response = "FEV1", r_group = "ARMCD", r_baseline = "FEV1_BL", r_covariates = c("RACE", "SEX"), apply_roles = 2)
    expect_false(lmm_has_errors(st()$study$issues)); expect_equal(steps(), 2L)
    session$setInputs(m_family = "gaussian", m_est = "REML", m_fixed = "", apply_model = 1); expect_true(have("spec"))
    structure_html <- as.character(output$structures_gate$html)
    expect_match(structure_html, "About Random slope time", fixed = TRUE)
    expect_match(structure_html, "About Spatial correlation time", fixed = TRUE)
    expect_match(structure_html, "About Residual variance by", fixed = TRUE)
    expect_match(structure_html, "Allows the residual standard deviation to differ", fixed = TRUE)
    for (i in cov_ids) do.call(session$setInputs, stats::setNames(list(i %in% keep), paste0("use_cov_", i)))
    for (i in ranef_ids) do.call(session$setInputs, stats::setNames(list(TRUE), paste0("use_ranef_", i)))
    session$setInputs(s_space = "marginal", apply_struct = 1)
    expect_equal(st()$cands$table$resid, keep)
    session$setInputs(p_mode = "first", p_max = 200, apply_plan = 1); expect_equal(st()$plan$n_fits, 3L)
    session$setInputs(run_fit = 1); expect_true(have("set"))
    session$setInputs(c_crit = "BIC", c_corr = 2, apply_compare = 1); expect_true(have("cmp"))
    best <- st()$cmp$table$job[st()$cmp$table$recommended %in% TRUE]
    session$setInputs(sel_job = best, apply_select = 1); expect_true(have("sel"))
    session$setInputs(d_inf = "no", apply_diag = 1); expect_true(have("diag"))
    # the same journal, hence the same script and the same numbers
    expect_equal(script_text(), paste(lmm_session_script(api), collapse = "\n"))
    expect_equal(st()$cmp$table$BIC, api$state$cmp$table$BIC); expect_equal(st()$sel$job, api$state$sel$job)
    # the plot menu offers the plots defined for this model
    ch <- lmmlab:::.plot_choices(st()$diag)
    expect_true(all(c("resid_fitted", "qq", "cov_heatmap") %in% ch)); expect_false(any(c("q_qq", "zeros", "dispersion") %in% ch))
    # outputs render
    session$setInputs(d_plot = "qq")
    expect_match(as.character(output$diag_note$html), "atlas of diagnostics", fixed = TRUE)         # the note links to the page of the plot
    nopage <- setdiff(names(lmmlab:::.diag_plots()), names(lmmlab:::.atlas_diag_all()))                                           # plots whose page is pending
    if (length(nopage)) { session$setInputs(d_plot = nopage[1L]); expect_false(grepl("atlas of diagnostics", as.character(output$diag_note$html), fixed = TRUE)) }
    session$setInputs(d_plot = "qq")
    expect_no_error(output$cands_out); expect_no_error(output$cmp_table); expect_no_error(output$diag_out); expect_no_error(output$script_out)
    expect_match(output$cmp_table$html, "recommended")
    # changing an earlier step drops what depends on it
    session$setInputs(m_family = "gaussian", m_est = "ML", apply_model = 2)
    expect_true(have("spec")); expect_false(have("cands")); expect_false(have("diag"))
    expect_equal(S()$data_name, "fev_data")
  })
})

test_that("the atlas server follows the controls and reports invalid values", {
  skip_if_not_installed("shiny"); skip_if_not_installed("bslib")
  shiny::testServer(lmmlab:::.app_server(NULL), {
    .complete_test_goal(session)
    session$setInputs(a_id = "AR1", a_p = 4L, a_sd = 2, a_par_AR1_1 = 0.5)
    a <- atlas(); expect_true(a$ok); expect_equal(unname(a$cov[1, 2]), 2)
    session$setInputs(a_par_AR1_1 = 0.8); expect_equal(unname(atlas()$cor[1, 2]), 0.8)
    session$setInputs(a_id = "SP_EXP", a_times = "0, 1, 3", a_sd = 1, a_par_SP_EXP_1 = 2)
    expect_equal(atlas_times(), c(0, 1, 3)); expect_equal(unname(atlas()$cor[1, 3]), exp(-3 / 2))
    session$setInputs(a_times = "5, 5"); expect_null(atlas_times())
    session$setInputs(a_id = "UN", a_p = 3L, a_sd = 1.5); expect_true(atlas()$ok)
  })
})

test_that("the app downloads and restores sessions with or without embedded data", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  d <- as.data.frame(datasets::Loblolly)
  saved <- lmm_session(d, "Saved growth data")
  saved <- lmm_session_do(saved, "roles", response = "height", subject = "Seed", time_cont = "age")
  saved <- lmm_session_do(saved, "model", family = "gaussian", fixed = "height ~ age")
  saved <- lmm_session_do(saved, "structures", space = "ranef", ranef = "RI")
  saved <- lmm_session_do(saved, "plan", engines = "nlme", max_fits = 10L)
  saved <- lmm_session_do(saved, "fit")
  saved <- lmm_session_do(saved, "compare", criterion = "AIC")
  saved <- lmm_session_do(saved, "select")
  saved <- lmm_session_do(saved, "diagnose", influence = "no")

  files <- tempfile("lmmlab-restore-")
  dir.create(files)
  on.exit(unlink(files, recursive = TRUE), add = TRUE)
  original <- file.path(files, "data.rds")
  invalid <- file.path(files, "invalid.rds")
  export <- file.path(files, "export")
  saved <- lmm_session_do(saved, "export", dir = export, what = "script")
  unlink(export, recursive = TRUE)
  saveRDS(d, original)
  saveRDS(d, invalid)
  upload <- function(path) list(datapath = path, name = basename(path))
  bare <- file.path(files, "bare.rds")
  embedded <- file.path(files, "embedded.rds")
  legacy <- file.path(files, "legacy.rds")
  lmm_session_save(saved, legacy, include_data = TRUE)

  shiny::testServer(lmmlab:::.app_server(saved), {
    .complete_test_goal(session)
    expect_true(file.copy(output$dl_session, bare))
    expect_null(readRDS(bare)$data)
    session$setInputs(x_session_data = TRUE)
    expect_true(file.copy(output$dl_session, embedded))
    expect_identical(readRDS(embedded)$data, d)
  })

  shiny::testServer(lmmlab:::.app_server(), {
    .complete_test_goal(session)
    session$setInputs(restore_file = upload(embedded), restore_source = "embedded", restore_session = 1L)
    expect_identical(S()$data_name, saved$data_name)
    expect_identical(S()$journal, Filter(function(e) e$action != "export", saved$journal))
    expect_identical(output$goal_complete, "yes")
    expect_equal(st()$cmp$table$AIC, saved$state$cmp$table$AIC)
    expect_match(as.character(output$diag_out$html), "&lt;lmm_diagnosis&gt;", fixed = TRUE)
    expect_match(as.character(output$fit_gate$html), 'value="10"', fixed = TRUE)
    expect_match(as.character(output$data_preview$html), "In use: Saved growth data", fixed = TRUE)
    expect_identical(last_struct()$ranef, "RI")
    expect_false(dir.exists(export))

    before <- S()
    session$setInputs(restore_file = upload(invalid), restore_session = 2L)
    expect_identical(S(), before)
    session$setInputs(restore_file = upload(bare), restore_session = 3L)
    expect_identical(S(), before)
    session$setInputs(restore_source = "active", restore_session = 4L)
    expect_identical(S()$journal, before$journal)

    session$setInputs(goal_restore_file = upload(legacy), goal_restore = 1L)
    expect_identical(output$goal_complete, "no")
    expect_true(have("diag"))
    session$setInputs(goal_effect = "trend", goal_hypothesis = "Estimate mean growth", goal_target = "population",
                      goal_time = "planned", apply_goal = 2L)
    expect_identical(output$goal_complete, "yes")
    expect_equal(st()$cmp$table$AIC, saved$state$cmp$table$AIC)
  })

  wrong <- lmm_session(transform(d, height = height + 1), "Wrong data")
  shiny::testServer(lmmlab:::.app_server(wrong), {
    .complete_test_goal(session)
    session$setInputs(restore_file = upload(bare), restore_source = "active", restore_session = 1L)
    expect_identical(S()$journal, wrong$journal)
    expect_identical(S()$data_hash, wrong$data_hash)
    session$setInputs(src = "file", df_file = upload(original), restore_source = "source", restore_session = 2L)
    expect_identical(S()$data_name, saved$data_name)
    expect_identical(S()$data_hash, saved$data_hash)
    expect_true(have("diag"))
  })
})
test_that("the GUI requires an analysis goal and restores it with a decision report", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  skip_if_not_installed("nlme")
  shiny::testServer(lmmlab:::.app_server(), {
    session$setInputs(src = "example", df_example = "component_times", use_data = 1L,
                      goal_effect = "visit", apply_goal = 1L)
    expect_null(S())
    expect_identical(output$goal_complete, "no")
    session$setInputs(goal_hypothesis = "Treatment at <week 8>", goal_target = "population",
                      goal_time = "planned", apply_goal = 2L)
    expect_identical(output$goal_complete, "yes")
    expect_match(output$goal_route$html, "target visit", fixed = TRUE)
    session$setInputs(use_data = 2L)
    expect_identical(S()$app_context$goal$hypothesis, "Treatment at <week 8>")
  })

  d <- as.data.frame(datasets::Loblolly)
  s <- lmm_session_do(lmm_session(d), "roles", response = "height", subject = "Seed", time_cont = "age")
  s <- lmm_session_do(s, "model", family = "gaussian")
  s <- lmm_session_do(s, "structures", space = "ranef", ranef = c("RI", "RI_SLOPE_DIAG"))
  s <- lmm_session_do(s, "plan", engines = "nlme")
  s <- lmm_session_do(s, "fit")
  s <- lmm_session_do(s, "compare", corridor = 1e4)
  ranked <- s$state$cmp$table
  manual_job <- ranked$job[ranked$rank %in% 2L]
  expect_length(manual_job, 1L)
  s <- lmm_session_do(s, "select", id = manual_job)
  s <- lmm_session_do(s, "diagnose", influence = "no")
  file <- tempfile(fileext = ".rds")
  shiny::testServer(lmmlab:::.app_server(s), {
    .complete_test_goal(session, "Treatment at <week 8>")
    expect_match(output$decision_out$html, paste0("Chosen ", manual_job, " (manual choice)"), fixed = TRUE)
    expect_match(output$decision_out$html, "Alternatives within the corridor", fixed = TRUE)
    do.call(session$setInputs, stats::setNames(list("Prefer the <simpler> structure"), rationale_id(decision())))
    session$setInputs(save_rationale = 1L)
    html <- paste(readLines(output$dl_decision, warn = FALSE), collapse = "\n")
    expect_match(html, "Prefer the &lt;simpler&gt; structure", fixed = TRUE)
    lmm_session_save(S(), file, include_data = TRUE)
    restored <- lmm_session_load(file)
    expect_identical(restored$app_context, S()$app_context)
    expect_match(as.character(lmmlab:::.app_decision_report(restored, lmmlab:::.app_decision(restored))),
                 "Treatment at &lt;week 8&gt;", fixed = TRUE)
    do("select")
    do("diagnose", influence = "no")
    session$flushReact()
    expect_null(S()$app_context$rationale)
    expect_match(output$decision_out$html, "automatic recommendation", fixed = TRUE)
    expect_false(grepl("Prefer the", output$decision_out$html, fixed = TRUE))
  })
  shiny::testServer(lmmlab:::.app_server(), {
    session$setInputs(goal_restore_file = list(datapath = file), goal_restore = 1L)
    expect_identical(output$goal_complete, "yes")
    expect_match(output$goal_form$html, "Treatment at &lt;week 8&gt;", fixed = TRUE)
    expect_match(output$decision_out$html, "Prefer the &lt;simpler&gt; structure", fixed = TRUE)
  })
})
