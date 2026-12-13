# Console wizard

Guides through the analysis: data, roles, family and mean model,
covariance structures, engines and plan, fit, comparison, selection,
diagnostics, export. Every step calls the same functions as the
scripting API (through [`lmm_session_do()`](lmm_session.md)), so the
wizard adds questions and nothing else. The transition table is data
(back-navigation at every step); every question goes through the
function `prompt`, so the wizard can be driven by the console
([`lmm_prompt_console()`](lmm_prompt_script.md)), by a script of answers
in order ([`lmm_prompt_script()`](lmm_prompt_script.md)) or by a preset
by question id for reruns and CI
([`lmm_prompt_preset()`](lmm_prompt_script.md)). The result is the
session: [`lmm_session_script()`](lmm_session.md) turns it into an R
script, [`lmm_session_save()`](lmm_session.md) stores it for replay.

## Usage

``` r
lmm_wizard(
  data = NULL,
  name = NULL,
  prompt = lmm_prompt_console(),
  session = NULL,
  start = NULL,
  stop_after = NULL,
  show_plots = interactive(),
  out = NULL,
  advanced_times = FALSE
)
```

## Arguments

- data:

  A data frame (ignored when `session` is given).

- name:

  Name recorded for the data.

- prompt:

  A function of one question; see
  [`lmm_prompt_script()`](lmm_prompt_script.md).

- session:

  A session to resume (for example from
  [`lmm_session_load()`](lmm_session.md)); the wizard continues at the
  first step whose action is not in its journal.

- start:

  Step to start at (default: the first unfinished step).

- stop_after:

  Step after which the wizard returns.

- show_plots:

  Draw the plots chosen in the diagnostics (default: in interactive
  sessions).

- out:

  Function that receives lines of text to display (default:
  [`cli::cat_line`](https://cli.r-lib.org/reference/cat_line.html)).

- advanced_times:

  Ask for separate random slope time, spatial correlation time, and
  residual variance groups in the covariance structures step.

## Value

The `lmm_session`, invisibly.

## Details

Questions are identified by ids of the form `step.question` (for example
`roles.response`, `compare.criterion`); the session's `events` hold
every answer and navigation in order.

## Examples

``` r
# \donttest{
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
dir <- tempfile("lmmlab")
answers <- lmm_prompt_preset(list(
  roles.response = "height", roles.subject = "Seed", roles.time_kind = "continuous", roles.time_cont = "age",
  structures.restrict = TRUE, structures.resid = c("VC", "SP_EXP"), structures.ranef = "RI",
  plan.engines = "choose", plan.engine_list = "nlme", diagnose.influence = "no",
  export.dir = dir, export.what = c("script", "tables")))
session <- lmm_wizard(trees, name = "Loblolly", prompt = answers, out = function(x) invisible(NULL))
lmm_session_journal(session)
#>     n     action
#> 1   1       data
#> 2   2      roles
#> 3   3      model
#> 4   4 structures
#> 5   5       plan
#> 6   6        fit
#> 7   7    compare
#> 8   8     select
#> 9   9   diagnose
#> 10 10      plots
#> 11 11     export
#>                                                                                                                     args
#> 1                                                                                                      name = "Loblolly"
#> 2                                                               response = "height", subject = "Seed", time_cont = "age"
#> 3                                                                                                    family = "gaussian"
#> 4                                                space = c("marginal", "ranef"), resid = c("VC", "SP_EXP"), ranef = "RI"
#> 5                                                                                                       engines = "nlme"
#> 6                                                                                                                       
#> 7                                                                                                      criterion = "BIC"
#> 8                                                                                                                       
#> 9                                                                                                       influence = "no"
#> 10                                                                                                                      
#> 11 dir = "/var/folders/rn/3s0h46m118j426j_fmjr1z8m0000gn/T//RtmpVNFMtG/lmmlab6a6334ac62a0", what = c("script", "tables")
list.files(dir, recursive = TRUE)
#> [1] "analysis.R"                              
#> [2] "tables/candidates.csv"                   
#> [3] "tables/comparison.csv"                   
#> [4] "tables/diagnosis-variance-components.csv"
#> [5] "tables/fit-table.csv"                    
#> [6] "tables/selection.csv"                    
# }
```
