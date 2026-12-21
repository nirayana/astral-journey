// Use an empty Chrome profile for every check. No visitor's birth details are involved.
import {createRequire} from "node:module";
import assert from "node:assert/strict";
const {chromium} = createRequire(import.meta.url)(process.env.ASTRAL_PLAYWRIGHT);
const url = process.argv[2];
const browser = await chromium.launch({channel:"chrome", headless:true});
try {
  const context = await browser.newContext({viewport:{width:390,height:844}, colorScheme:"dark"});
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", e => errors.push(e.message));
  page.setDefaultTimeout(45000);
  await page.goto(url, {waitUntil:"domcontentloaded"});
  const dialog = page.getByRole("dialog", {name:"Birth details"});
  await dialog.getByLabel("Birth date").waitFor();
  await dialog.getByRole("button", {name:/Load sample chart/}).click();
  await dialog.waitFor({state:"hidden"});
  await page.locator("#container-chart-home").getByText(/Princess Diana/i).first().waitFor();
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true);
  await page.setViewportSize({width:1280,height:840});
  await page.emulateMedia({colorScheme:"light"});
  await page.locator('.rail-link[href="#dashas"]').click();
  await page.getByRole("heading", {name:"Pratyantardasha",exact:true}).waitFor();
  const reopened = await context.newPage();
  await reopened.goto(url, {waitUntil:"domcontentloaded"});
  await reopened.getByRole("heading", {name:"Pratyantardasha",exact:true}).waitFor();
  assert.equal(new URL(reopened.url()).hash, "#dashas");
  assert.match(await reopened.locator("#rail-person-btn").textContent(), /Princess Diana/);
  assert.deepEqual(errors, []);
  console.log("First visit, sample, Dashas and saved-screen restore passed.");
} finally {
  await browser.close();
}
