#!/usr/bin/env node
// Writes the App Store boards for the 6.9" iPhone, 1320 x 2868, in French
// and in English, into renders/boards/<locale>/:
//
//   node tools/boards.js            both languages
//   node tools/boards.js en         English only
//
// A board is a still of one of the three films (index.html) at a moment
// where the picture has settled, under a caption of its own: the films and
// the boards show the same screens, drawn once. The numbers in the file
// names are the store's order; the first three show without scrolling.
// Needs Playwright and its Chromium, and GSAP in cache/ (see tools/frames.js).
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..");
// The film's frame is 886 x 1920; the store's board is a hair taller.
const FRAME = { width: 886, height: 1925 };
const BOARD = { width: 1320, height: 2868 };

// name, film, the film's second, then the caption: eyebrow, first line, second line.
const BOARDS = [
  ["01_home", "progresse", 5.3, { fr: ["Jours d'affilée", "Tes jours d'affilée,", "d'un coup d'œil."], en: ["Streak", "Your streak,", "at a glance."] }],
  ["02_live", "bouge", 18.7, { fr: ["En direct", "Ton parcours,", "ta sortie en direct."], en: ["Live", "Your route,", "your outing live."] }],
  ["03_watch", "bouge", 12.9, { fr: ["Apple Watch", "Tu cours ?", "Ta montre suit."], en: ["Apple Watch", "Start running?", "Your watch follows."] }],
  ["04_outing", "bouge", 26.2, { fr: ["Résumé", "Marche et course,", "chacune comptée."], en: ["Summary", "Walk and run,", "each one counted."] }],
  ["05_summary", "progresse", 7.8, { fr: ["Bilan", "Ta semaine,", "en un bilan."], en: ["Recap", "Your week,", "in one recap."] }],
  ["06_sports", "commence", 21.0, { fr: ["Tous tes sports", "18 sports,", "un seul geste."], en: ["Every sport", "18 sports,", "one tap."] }],
  ["07_story", "progresse", 18.2, { fr: ["Partage", "Ta semaine,", "en story."], en: ["Share", "Your week,", "as a story."] }],
  ["08_widgets", "progresse", 3.3, { fr: ["Widgets et Apple Watch", "Toujours", "sous les yeux."], en: ["Widgets and Apple Watch", "Always", "in sight."] }],
  ["09_goal", "commence", 7.75, { fr: ["Objectif", "Un objectif", "à ta mesure."], en: ["Goal", "A goal", "that fits you."] }],
];

(async () => {
  const locales = process.argv.length > 2 ? process.argv.slice(2) : ["fr", "en"];
  const browser = await chromium.launch();
  for (const locale of locales) {
    const out = path.join(root, "renders", "boards", locale);
    fs.mkdirSync(out, { recursive: true });
    const page = await browser.newPage({ viewport: FRAME, deviceScaleFactor: BOARD.width / FRAME.width });
    page.on("pageerror", (error) => console.error("page error:", error.message));
    await page.route("**/gsap.min.js", (request) => request.fulfill({ path: path.join(root, "cache", "gsap.min.js") }));
    await page.goto("file://" + path.join(root, "index.html") + "?locale=" + locale);
    await page.evaluate(() => document.fonts.ready);
    // The board's height, its own caption in place of the films', no finger.
    await page.addStyleTag({
      content: `html, body, .frame { height: ${FRAME.height}px; }
        .film .captions, .tap { display: none !important; }
        #board-caption { opacity: 1; z-index: 60; }`,
    });
    await page.evaluate(() => {
      const caption = document.createElement("div");
      caption.className = "caption";
      caption.id = "board-caption";
      caption.innerHTML = '<span class="eyebrow"></span><h1><span class="line"></span><span class="line"><em></em></span></h1>';
      document.getElementById("root").appendChild(caption);
    });
    await page.waitForTimeout(800);
    for (const [name, film, second, captions] of BOARDS) {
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
      await page.screenshot({ path: file, clip: { x: 0, y: 0, width: FRAME.width, height: FRAME.height } });
      console.log(file);
    }
    await page.close();
  }
  await browser.close();
})();
