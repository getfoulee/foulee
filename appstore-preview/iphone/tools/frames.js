#!/usr/bin/env node
// Looks at the film (index.html) without rendering it: seeks its timeline,
// named as it registers itself in window.__timelines, and saves stills.
//
//   node tools/frames.js bouge 0,1.2,2.5,4 [fr|en] [out dir]
//
// The times are the film's own, from 0 to 30: the tool adds the film's place
// on the three films' timeline.
//
// Each time is a PNG in renders/frames/ (886 x 1920), and all of them a
// contact sheet. Needs Playwright and its Chromium, and GSAP in cache/.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..");
const [film, times = "0", locale = "fr", outArg] = process.argv.slice(2);
const out = outArg || path.join(root, "renders", "frames");

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 886, height: 1920 } });
  page.on("pageerror", (error) => console.error("page error:", error.message));
  page.on("console", (message) => {
    if (message.type() === "error") console.error("console:", message.text());
  });
  // The browser here may have no way out: GSAP is served from cache/, where
  // `curl -o cache/gsap.min.js <the URL in the film's head>` puts it.
  await page.route("**/gsap.min.js", (request) => request.fulfill({ path: path.join(root, "cache", "gsap.min.js") }));
  await page.goto("file://" + path.join(root, "index.html") + "?locale=" + locale);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(800);
  const files = [];
  for (const time of times.split(",").map(Number)) {
    await page.evaluate(([id, at]) => {
      window.__timelines.foulee.seek(window.FouleeFilms.offsets[id] + at); // nothing returned: the timeline does not travel
    }, [film, time]);
    await page.waitForTimeout(150);
    const file = path.join(out, `${film}-${locale}-${time.toFixed(2).padStart(5, "0")}.png`);
    await page.screenshot({ path: file });
    files.push(file);
  }
  // The contact sheet: every still, a quarter of its size, six to a row.
  const sheet = await browser.newPage({ viewport: { width: 6 * 232 + 10, height: Math.ceil(files.length / 6) * 500 + 10 } });
  const html = path.join(out, `${film}-${locale}-sheet.html`);
  fs.writeFileSync(
    html,
    `<body style="margin:5px;background:#fff;display:flex;flex-wrap:wrap;gap:10px;font:12px sans-serif">` +
      files.map((file) => `<div><img src="${path.basename(file)}" width="222" height="481"><br>${path.basename(file)}</div>`).join("") +
      `</body>`,
  );
  await sheet.goto("file://" + html);
  await sheet.waitForTimeout(600);
  await sheet.screenshot({ path: path.join(out, `${film}-${locale}-sheet.png`) });
  await browser.close();
  console.log(path.join(out, `${film}-${locale}-sheet.png`));
})();
