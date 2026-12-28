#!/usr/bin/env node
// Writes the App Store boards of the Apple Watch tab, 416 x 496 (a 46 mm
// watch: Series 10 to 12), in French and in English, into
// renders/boards-watch/<locale>/:
//
//   node tools/watch_boards.js          both languages
//   node tools/watch_boards.js en       English only
//
// The boards are the blocks of watch-boards.html, photographed one by one.
// App Store Connect takes no preview video for the Apple Watch: boards only.
// Needs Playwright and its Chromium.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..");

(async () => {
  const locales = process.argv.length > 2 ? process.argv.slice(2) : ["fr", "en"];
  const browser = await chromium.launch();
  for (const locale of locales) {
    const out = path.join(root, "renders", "boards-watch", locale);
    fs.mkdirSync(out, { recursive: true });
    const page = await browser.newPage({ viewport: { width: 416, height: 496 }, deviceScaleFactor: 1 });
    page.on("pageerror", (error) => console.error("page error:", error.message));
    await page.goto("file://" + path.join(root, "watch-boards.html") + "?locale=" + locale);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(800);
    for (const board of await page.locator(".wboard").all()) {
      const file = path.join(out, (await board.getAttribute("id")) + ".png");
      await board.screenshot({ path: file });
      console.log(file);
    }
    await page.close();
  }
  await browser.close();
})();
