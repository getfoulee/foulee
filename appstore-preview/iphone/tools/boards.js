#!/usr/bin/env node
// Writes the App Store boards, in French and in English:
//
//   node tools/boards.js              the 6.9" iPhone's, both languages
//   node tools/boards.js en           English only
//   node tools/boards.js duo          the iPhone Duo's (its inner screen)
//   node tools/boards.js ipad fr      the 13" iPad's, French only
//
//   iphone   1320 x 2868   renders/boards/<locale>/
//   duo      2007 x 2853   renders/boards-duo/<locale>/
//   ipad     2064 x 2752   renders/boards-ipad/<locale>/
//
// A board is a still of one of the three films (index.html) at a moment
// where the picture has settled, under a caption of its own: the films and
// the boards show the same screens, drawn once. The numbers in the file
// names are the store's order; the first three show without scrolling.
// Needs Playwright and its Chromium, and GSAP in cache/ (see tools/frames.js).
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");
const DEVICES = require("./devices.js");

const root = path.resolve(__dirname, "..");

// name, film, the film's second, what the picture is (a device, or the map
// from edge to edge), then the caption: eyebrow, first line, second line.
const DEVICE = "device";
const MAP = "map";
const BOARDS = [
  ["01_home", "progresse", 5.3, DEVICE, { fr: ["Jours d'affilée", "Tes jours d'affilée,", "d'un coup d'œil."], en: ["Streak", "Your streak,", "at a glance."] }],
  ["02_live", "bouge", 18.7, MAP, { fr: ["En direct", "Ton parcours,", "ta sortie en direct."], en: ["Live", "Your route,", "your outing live."] }],
  ["03_watch", "bouge", 12.9, MAP, { fr: ["Apple Watch", "Tu cours ?", "Ta montre suit."], en: ["Apple Watch", "Start running?", "Your watch follows."] }],
  ["04_outing", "bouge", 26.2, DEVICE, { fr: ["Résumé", "Marche et course,", "chacune comptée."], en: ["Summary", "Walk and run,", "each one counted."] }],
  ["05_summary", "progresse", 7.8, DEVICE, { fr: ["Bilan", "Ta semaine,", "en un bilan."], en: ["Recap", "Your week,", "in one recap."] }],
  ["06_sports", "commence", 21.0, DEVICE, { fr: ["Tous tes sports", "18 sports,", "un seul geste."], en: ["Every sport", "18 sports,", "one tap."] }],
  ["07_story", "progresse", 18.2, DEVICE, { fr: ["Partage", "Ta semaine,", "en story."], en: ["Share", "Your week,", "as a story."] }],
  ["08_widgets", "progresse", 3.3, DEVICE, { fr: ["Widgets et Apple Watch", "Toujours", "sous les yeux."], en: ["Widgets and Apple Watch", "Always", "in sight."] }],
  ["09_goal", "commence", 7.75, DEVICE, { fr: ["Objectif", "Un objectif", "à ta mesure."], en: ["Goal", "A goal", "that fits you."] }],
];

(async () => {
  const asked = process.argv.slice(2);
  const device = asked.find((word) => DEVICES[word]) || "iphone";
  const locales = asked.filter((word) => word === "fr" || word === "en");
  if (!locales.length) locales.push("fr", "en");
  const board = DEVICES[device].board;
  const browser = await chromium.launch();
  for (const locale of locales) {
    const out = path.join(root, "renders", device === "iphone" ? "boards" : "boards-" + device, locale);
    fs.mkdirSync(out, { recursive: true });
    // A board with a device shows the stage's top, down to the device's
    // foot; one with the map shows the whole stage. The page lays itself
    // out for one or the other when it loads.
    for (const kind of [DEVICE, MAP]) {
      const shown = kind === MAP ? board.shownMap : board.shown;
      const page = await browser.newPage({ viewport: board.view, deviceScaleFactor: board.width / board.view.width });
      page.on("pageerror", (error) => console.error("page error:", error.message));
      await page.route("**/gsap.min.js", (request) => request.fulfill({ path: path.join(root, "cache", "gsap.min.js") }));
      await page.goto(
        "file://" + path.join(root, "index.html") + `?locale=${locale}&device=${device}&frame=${board.view.width}x${board.view.height}&shown=${shown}`,
      );
      await page.evaluate(() => document.fonts.ready);
      // The board's own caption in place of the films', no finger.
      await page.addStyleTag({
        content: `.film .captions, .tap { display: none !important; }
          #board-caption { opacity: 1; z-index: 60; }`,
      });
      await page.evaluate(() => {
        const caption = document.createElement("div");
        caption.className = "caption";
        caption.id = "board-caption";
        caption.innerHTML = '<span class="eyebrow"></span><h1><span class="line"></span><span class="line"><em></em></span></h1>';
        document.getElementById("stage").appendChild(caption);
      });
      await page.waitForTimeout(800);
      for (const [name, film, second, picture, captions] of BOARDS) {
        if (picture !== kind) continue;
        await page.evaluate(
          ([id, at, words]) => {
            window.__timelines.foulee.seek(window.FouleeFilms.offsets[id] + at);
            const caption = document.getElementById("board-caption");
            caption.querySelector(".eyebrow").textContent = words[0];
            caption.querySelector(".line").textContent = words[1];
            caption.querySelector("em").textContent = words[2];
          },
          [film, second, captions[locale]],
        );
        await page.waitForTimeout(400);
        const file = path.join(out, name + ".png");
        await page.screenshot({ path: file, clip: { x: 0, y: 0, width: board.view.width, height: board.view.height } });
        console.log(file);
      }
      await page.close();
    }
  }
  await browser.close();
})();
