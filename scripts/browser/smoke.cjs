// Run against a local lmmlab app. See README.md in this directory.
const assert = require('node:assert/strict');
const { mkdir, readFile } = require('node:fs/promises');
const { join } = require('node:path');
const { chromium } = require('playwright');

// Within each subject pair, the treated response is exactly three units higher.
// Between-subject and within-subject variation let both covariance models fit.
function studyCsv() {
  const rows = ['id,visit,arm,score'];
  for (let pair = 1; pair <= 12; pair++) {
    for (const treated of [0, 1]) {
      for (let visit = 1; visit <= 3; visit++) {
        const score = 20 + pair / 2 + visit + Math.sin(pair * visit) + 3 * treated;
        rows.push([2 * pair + treated, `V${visit}`, treated ? 'Treatment' : 'Control', score.toFixed(5)]);
      }
    }
  }
  return rows.join('\n') + '\n';
}

async function checkAnalysis(page) {
  const tab = value => page.locator(`#nav a[data-value='${value}']`).click();
  await tab('data');
  await page.locator('#df_file').setInputFiles({ name: 'trial.csv', mimeType: 'text/csv', buffer: Buffer.from(studyCsv()) });
  await page.locator('#data_preview').getByText(/Selected source: trial.csv/).waitFor();
  await page.locator('#use_data').click();
  await page.locator('#r_response + .selectize-control').getByText('score [numeric]').waitFor();
  await page.locator('#apply_roles').click();
  await page.locator('#roles_issues pre').filter({ hasText: 'score' }).waitFor();
  await tab('model');
  await page.locator('#m_est').waitFor();
  await page.locator('#apply_model').click();
  await page.locator('#model_out table').waitFor();
  await tab('structures');
  await page.locator('#s_space input[value="ranef"]').uncheck();
  await page.locator('#rs_none').click();
  await page.locator('#use_cov_VC:not(:checked)').waitFor();
  for (const structure of ['VC', 'CS']) await page.locator(`#use_cov_${structure}`).check();
  await page.locator('#apply_struct').click();
  await page.getByText('Candidates kept: 2 of 2').waitFor();
  await tab('fit');
  await page.getByLabel('Choose the engines').check();
  const engines = page.locator('#p_engines input');
  await engines.first().waitFor();
  for (const engine of await engines.all()) await engine.setChecked(await engine.inputValue() === 'nlme');
  await page.locator('#apply_plan').click();
  await page.getByRole('button', { name: 'Run 2 fits', exact: true }).click();
  await page.locator('#apply_compare').click();
  await page.locator('#cmp_table tbody tr').filter({ hasText: 'nlme' }).nth(1).waitFor();
  assert.equal(await page.locator('#cmp_table tbody tr').filter({ hasText: /status error/ }).count(), 0, await page.locator('#cmp_table').innerText());
  await page.locator('#apply_select').click();
  await page.locator('#apply_diag').waitFor(); // selection succeeded
  await tab('treatment_contrasts');
  await page.locator('#tc_run').click();
  const row = page.locator('#tc_table tbody tr').filter({ hasText: 'Treatment' });
  await row.waitFor();
  const headers = await page.locator('#tc_table th').allTextContents();
  const cells = (await row.locator('td').allTextContents()).map(x => x.trim());
  const column = label => cells[headers.findIndex(h => h.trim() === label)];
  assert.equal(column('Visit'), 'V1');
  assert.equal(column('Reference'), 'Control');
  assert.equal(Number(column('Estimate')), 3);

  await tab('export');
  const [download] = await Promise.all([page.waitForEvent('download'), page.locator('#dl_script').click()]);
  assert.equal(download.suggestedFilename(), 'lmmlab-analysis.R');
  const script = await readFile(await download.path(), 'utf8');
  for (const fn of ['lmm_fit_all', 'lmm_compare', 'lmm_select']) assert.ok(script.includes(`${fn}(`), fn);
  console.log('PASS: two nlme fits, comparison, selected-model contrast and downloaded script');
}

async function check(browser, width) {
  const page = await browser.newPage({ viewport: { width, height: 900 } });
  const errors = [];
  page.on('pageerror', (err) => errors.push(err.message));
  const choose = async (id, label) => {
    await page.locator(`#${id} + .selectize-control .selectize-input`).click();
    await page.locator(`#${id} + .selectize-control .option`).filter({ hasText: label }).click();
  };
  try {
    await page.goto(process.argv[2] || 'http://127.0.0.1:7386');
    await page.locator('#apply_goal').click();
    await page.getByText('Complete all four fields to continue.').waitFor();
    const rolesTab = page.locator("#nav a[data-value='roles']");
    if (!await rolesTab.isVisible()) await page.getByRole('button', { name: 'Toggle navigation' }).click();
    await rolesTab.click();
    await page.getByText('Save an analysis goal before starting this step.').waitFor();
    await choose('goal_effect', 'Treatment contrast at a target visit');
    await page.locator('#goal_hypothesis').fill('What is the treatment difference at V1?');
    await choose('goal_target', 'Population average');
    await choose('goal_time', 'Planned visits');
    await page.locator('#apply_goal').click();
    await page.getByLabel('A file', { exact: true }).check();
    const upload = (csv) => page.locator('#df_file').setInputFiles({
      name: 'study.csv', mimeType: 'text/csv', buffer: Buffer.from(csv)
    });
    await upload('id,day,day\n1,0,1\n');
    await page.getByText('`data` has duplicated column names.').waitFor();
    await upload('id,day,score raw\n1,0,2.1\n1,1,3.2\n2,0,4.1\n2,1,6.7\n');
    await page.locator('#data_preview th').getByText('score raw', { exact: true }).waitFor();
    await page.locator('#use_data').click();
    await page.waitForFunction(() => {
      const tab = document.querySelector("#nav a[data-value='roles'][aria-selected='true']");
      return tab && getComputedStyle(tab).borderTopColor === 'rgb(23, 96, 92)';
    });
    await choose('r_response', 'score raw [numeric]');
    await page.locator('#apply_roles').click();
    await page.getByText('Roles applied.', { exact: true }).waitFor();
    await page.locator('#roles_issues pre').filter({ hasText: 'score raw' }).waitFor();
    if (width === 390) {
      await page.locator("#nav a[data-value='model']").click();
      await page.locator('#apply_model').click();
      await page.locator('#model_out table').waitFor();
      await page.locator("#nav a[data-value='structures']").click();
      const structurePanel = page.locator('#tab-' + (await page.locator("#nav a[data-value='structures']").getAttribute('href')).slice(5));
      await structurePanel.locator('.accordion-item[data-value="s_time_components"] button').click();
      for (const label of ['Random slope time', 'Spatial correlation time', 'Residual variance by (nlme or glmmTMB with VC)']) {
        await page.getByText(`About ${label}`, { exact: true }).waitFor();
      }
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true);
    } else {
      await checkAnalysis(page);
    }
    assert.deepEqual(errors, []);
    console.log(`PASS: goal, upload validation, roles, structure help at ${width}px`);
  } catch (error) {
    if (process.env.PLAYWRIGHT_ARTIFACTS) {
      await mkdir(process.env.PLAYWRIGHT_ARTIFACTS, { recursive: true });
      await page.screenshot({ path: join(process.env.PLAYWRIGHT_ARTIFACTS, `failure-${width}.png`) });
    }
    throw error;
  } finally { await page.close(); }
}

(async () => {
  const browser = await chromium.launch();
  try { for (const width of [1440, 390]) await check(browser, width); }
  finally { await browser.close(); }
})().catch(err => { console.error(err); process.exitCode = 1; });
