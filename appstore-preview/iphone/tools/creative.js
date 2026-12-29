#!/usr/bin/env node
// Writes the App Store's two creative assets, in French and in English, into
// renders/creative/<locale>/:
//
//   search-results.png   3840 x 2560 (3:2), the search results' asset
//   header.png           3840 x 1646 (21:9), the product page's header
//
//   node tools/creative.js          both languages
//   node tools/creative.js en       English only
//
// They are the two blocks of creative.html, photographed at twice their
// size, as PNG without transparency. Needs Playwright and its Chromium.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..");
const ARTS = { search: "search-results", header: "header" };

(async () => {
  const locales = process.argv.length > 2 ? process.argv.slice(2) : ["fr", "en"];
  const browser = await chromium.launch();
  for (const locale of locales) {
    const out = path.join(root, "renders", "creative", locale);
    fs.mkdirSync(out, { recursive: true });
    const page = await browser.newPage({ viewport: { width: 1920, height: 1280 }, deviceScaleFactor: 2 });
    page.on("pageerror", (error) => console.error("page error:", error.message));
    await page.goto("file://" + path.join(root, "creative.html") + "?locale=" + locale);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(600);
    for (const [id, name] of Object.entries(ARTS)) {
      const file = path.join(out, name + ".png");
      await page.locator("#" + id).screenshot({ path: file });
      console.log(file);
    }
    await page.close();
  }
  await browser.close();
})();
