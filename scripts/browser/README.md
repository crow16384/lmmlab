# Shiny browser smoke test

GitHub Actions runs this check on pushes and pull requests. To reproduce it
locally, install lmmlab from the checkout (`R CMD INSTALL .`) with its imports
and the suggested packages `shiny`, `bslib`, `htmltools`, and `emmeans`. Start
the installed app in one terminal:

```sh
Rscript -e 'shiny::runApp(lmmlab::lmm_app(), host="127.0.0.1", port=7386, launch.browser=FALSE)'
```

In another terminal, with Node.js 22 and npm installed:

```sh
cd scripts/browser
npm ci
npx playwright install chromium   # on Linux CI, add --with-deps
npm test
```

Pass another local URL with `npm test -- http://127.0.0.1:PORT`. Browser tooling
is not needed to install or use the R package.

Both desktop (1440 px) and phone (390 px) sessions exercise gated navigation,
required goal fields, duplicate-header recovery, assigning a response with
a space in its name. The phone session opens and checks explanations for all
three model-component settings. The desktop session uploads a balanced trial with a syntactically named
response: `nlme::gls` can fail to parse a response name
containing a space even when the import and role assignment succeed.

Using the app controls, the test fits VC and CS models with `nlme`, compares
them, selects the recommended fit, and checks its treatment-minus-control
estimate at V1 against the fixture's known difference of 3. It downloads the
analysis script and checks for fit, comparison and selection calls. Contrasts
are not recorded in the session script, so the estimate is checked in the UI.
On failure, CI retains the Shiny log and, for browser assertion failures, a
screenshot. Set `PLAYWRIGHT_ARTIFACTS` to a directory for local screenshots.
