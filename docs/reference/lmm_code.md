# Generate R code for a specification

Renders one \`lmm_spec\` as plain, self-contained R code for an engine
(or for every engine that supports it). The code expects the study data
in a data frame called \`data\`, uses fully qualified calls and creates
the helper columns it needs. Nothing is executed.

## Usage

``` r
lmm_code(spec, engine = NULL, control = NULL)
```

## Arguments

- spec:

  An \`lmm_spec\`.

- engine:

  \`"mmrm"\`, \`"nlme"\`, \`"lme4"\`, \`"glmmTMB"\`, or \`NULL\` for all
  supported ones.

- control:

  Optional optimizer-control argument for one engine, a single string of
  the form \`"control = \<call\>"\` (for example \`"control =
  nlme::lmeControl(opt = \\"optim\\")"\`). It is written into the
  generated call, so the code stays reproducible on its own. The
  optimizer ladder of \`lmm_fit_ladder()\` supplies it; it is not part
  of the specification hash.

## Value

An \`lmm_code\` (character vector, one engine) or a named list of them.

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
trees$Seed <- as.character(trees$Seed)
study <- lmm_roles(lmm_data(trees, name = "Loblolly"), response = "height", subject = "Seed", time_cont = "age")
spec <- lmm_spec(study, resid = "SP_EXP")
lmm_code(spec, "nlme")
#> # lmmlab spec facad54e | marginal | gaussian (identity link) | engine: nlme
#> # expects a long-format data frame called `data`
#> data[["Seed"]] <- factor(data[["Seed"]])
#> data <- data[order(data[["Seed"]], data[["age"]]), , drop = FALSE]
#> # df method: not controlled by lmmlab for nlme (spec df_method applies to mmrm)
#> fit <- nlme::gls(
#>   model = height ~ age,
#>   data = data,
#>   correlation = nlme::corExp(form = ~ age | Seed),
#>   method = "REML",
#>   na.action = stats::na.omit
#> )
```
