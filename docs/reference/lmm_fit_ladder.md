# Fit with a deterministic optimizer ladder

Fits one specification with one engine, then, only while the result is
\`nonconverged\` or \`error\`, repeats the fit with the next optimizer
setting of the engine's ladder (\`inst/registry/ladder.csv\`). The
sequence is fixed, there are no random starts and no automatic
simplification of the model. The first attempt that ends \`ok\`,
\`warning\` or \`singular\` is returned; if none does, the attempt with
the best status (ties: the earliest) is returned. The record lists every
attempt (\`attempts\`) and which one was used (\`rung\`).

## Usage

``` r
lmm_fit_ladder(spec, study, engine = NULL)
```

## Arguments

- spec:

  An \`lmm_spec\`.

- study:

  The \`lmm_study\` the spec was built from.

- engine:

  One of the engines supported by the spec. Default: the first supported
  engine with an implemented adapter (\`mmrm\`, \`nlme\`, \`lme4\`,
  \`glmmTMB\`); the choice is recorded and printed.

## Value

An \`lmm_fit\` with the extra fields \`rung\`, \`attempts\` (data frame:
rung, label, control, status, logLik, reason) and \`ladder_note\`.

## Details

When all attempts fail but the finite log-likelihoods of the attempts
agree (relative 1e-6), the note says that the flag does not depend on
the optimizer.
