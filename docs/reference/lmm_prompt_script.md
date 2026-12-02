# Prompt back ends of the wizard

`lmm_prompt_console()` asks on the console (numbered choices, Enter
takes the default, `b` goes back, `q` quits); it needs an interactive
session. `lmm_prompt_script(answers)` takes a list of answers in the
order the wizard asks, named by question id, and stops with
`lmmlab_prompt_mismatch` if the wizard asks something else,
`lmmlab_prompt_exhausted` if the list ends, `lmmlab_prompt_invalid` for
an answer the question does not accept; the elements may be
[`lmm_back()`](lmm_back.md), [`lmm_quit()`](lmm_back.md) or
[`lmm_default()`](lmm_back.md). `lmm_prompt_preset(answers, defaults)`
answers by question id from a named list and takes the default of any
question not in the list (`defaults = TRUE`), otherwise stops with
`lmmlab_prompt_missing`; it never goes back, which makes it the mode for
reruns and CI. Every back end is a function of one question, so any
function with that signature can be used as `prompt`.

## Usage

``` r
lmm_prompt_script(answers)

lmm_prompt_preset(answers = list(), defaults = TRUE)

lmm_prompt_console(reader = NULL, writer = NULL)
```

## Arguments

- answers:

  A named list (ids as names).

- defaults:

  Take the default of questions that have no entry.

- reader, writer:

  Console input and output functions (for testing).

## Value

A function of class `lmm_prompt`.

## Examples

``` r
trees <- as.data.frame(datasets::Loblolly)
# answers in the order the wizard asks, by question id; lmm_quit() leaves the wizard
p <- lmm_prompt_script(list(data.continue = TRUE, roles.response = lmm_quit()))
s <- lmm_wizard(trees, name = "Loblolly", prompt = p, out = function(x) invisible(NULL))
lmm_session_journal(s)
#>   n action              args
#> 1 1   data name = "Loblolly"
```
