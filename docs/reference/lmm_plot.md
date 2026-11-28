# Diagnostic plots

\`lmm_plot()\` returns one ggplot2 plot of a diagnosis; \`lmm_plots()\`
returns every plot that applies to the model as a named list; \`plot()\`
draws them. Nothing is drawn as a side effect of building. Available
names: \`resid_fitted\`, \`qq\`, \`hist\`, \`resid_visit\`,
\`variogram\`, \`acf\`, \`blup_qq\`, \`blup_pairs\`, \`obs_pred\`,
\`profiles\`, \`cov_heatmap\`, \`cor_heatmap\`, \`cov_diff\`,
\`matrices\`, \`G_matrix\`, \`influence\` for Gaussian models; \`q_qq\`,
\`q_hist\`, \`q_fitted\`, \`q_visit\`, \`calibration\`, \`binned\`,
\`dispersion\`, \`zeros\` for non-Gaussian models, which share
\`profiles\`, \`blup_qq\`, \`blup_pairs\`, \`G_matrix\` and
\`influence\`. A plot that does not apply (for example \`blup_qq\` for a
marginal model) is refused with the reason.

## Usage

``` r
lmm_plot(x, which, ...)

lmm_plots(x)

# S3 method for class 'lmm_diagnosis'
plot(x, which = NULL, ...)
```

## Arguments

- x:

  An \`lmm_diagnosis\`.

- which:

  Plot name(s).

- ...:

  Further arguments of the plot (\`matrices\`: \`subject\`).

## Value

A ggplot object; a named list of them for \`lmm_plots()\`.
