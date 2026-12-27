#!/usr/bin/env node
// Renders the style frames to renders/styleframes/, in French and in English:
//
//   node tools/styleframes.js          every frame, at twice the film's size
//   node tools/styleframes.js 1        at the film's own 886 x 1920
//
// Needs Playwright and its Chromium. The pages are plain HTML: open one in a
// browser to look at it (add ?locale=en for the English).
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..");
const out = path.join(root, "renders", "styleframes");
const scale = Number(process.argv[2] || 2);

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 886, height: 1920 }, deviceScaleFactor: scale });
  page.on("pageerror", (error) => console.error("page error:", error.message));
  for (const frame of ["home", "map", "recap", "story"]) {
    for (const locale of ["fr", "en"]) {
      await page.goto("file://" + path.join(root, "styleframes", frame + ".html") + "?locale=" + locale);
      await page.evaluate(() => document.fonts.ready);
      await page.waitForTimeout(400);
      const file = path.join(out, `${frame}-${locale}.png`);
      await page.screenshot({ path: file });
      console.log(file);
    }
  }
  await browser.close();
})();
