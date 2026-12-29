// The cut made for Reddit: the maker's own story, then pieces of the three
// App Store films, then a last card. It takes main.js's place in reddit.html
// (written by reddit.sh): the films stay paused and this timeline moves
// their playheads, one piece after the other (assets/reddit.timing.js).
(function () {
  var T = window.FouleeTiming.reddit;
  var films = window.FouleeFilms;
  var tl = gsap.timeline({ paused: true });

  // ---------- The cards ----------
  function tracks(prefix) {
    return (
      '<svg class="tracks" viewBox="0 0 886 1920" aria-hidden="true">' +
      '<path id="' + prefix + '-lilas" stroke="#c5afff" pathLength="1" d="M-420 1980 L-280 1590 Q-220 1424 -44 1424 L2400 1424" />' +
      '<path id="' + prefix + '-piste" stroke="#ff6036" pathLength="1" d="M-420 2180 L-248 1700 Q-190 1540 -20 1540 L2400 1540" />' +
      "</svg>"
    );
  }
  var section = document.createElement("section");
  section.className = "film";
  section.id = "film-reddit";
  section.style.zIndex = 40;
  section.innerHTML =
    '<div class="endcard" id="r-tracks">' + tracks("r-track") + "</div>" +
    '<div class="line-card" id="r-walk"><span>I just wanted to</span><em class="lilas">walk at lunch.</em></div>' +
    '<div class="line-card" id="r-run"><span>Little by little,</span><em>I started running.</em></div>' +
    '<div class="line-card" id="r-later"><span>7 months later</span></div>' +
    '<div class="figures">' +
    "<div><b>5x</b><span>workouts a week</span></div>" +
    "<div><b>\u221215 kg</b><span>that's 33 lb</span></div>" +
    "<div><b>+10</b><span>VO2 max</span></div>" +
    "</div>" +
    '<div class="endcard" id="r-app"><img class="icon" src="assets/app/app-icon.png" alt="" />' +
    '<div class="line-card"><span>This is the app I built</span><em>to get myself moving.</em></div></div>' +
    '<div class="endcard" id="r-end"><img class="icon" src="assets/app/app-icon.png" alt="" />' +
    '<div class="name">Foulée</div>' +
    '<div class="facts">Free. No account. No ads. Open source.</div>' +
    '<div class="url">getfoulee.app/en</div>' +
    '<div class="note">One person, in my spare time.<br />All feedback welcome, good or bad.</div></div>';
  document.getElementById("stage").appendChild(section);
  // The home comes here without the App Store film's « 33 days later ».
  document.querySelector("#c-caption-home .eyebrow").textContent = "Every day";

  var card = "#film-reddit ";
  function enter(target, at) {
    tl.fromTo(card + target, { y: 60, opacity: 0 }, { y: 0, opacity: 1, duration: 0.45, ease: "power3.out" }, at);
  }
  function leave(target, at) {
    tl.to(card + target, { y: -50, opacity: 0, duration: 0.25, ease: "power2.in" }, at - 0.25);
  }

  // ---------- The story ----------
  section.style.visibility = "visible";
  // The first line is there from the first frame: it is the post's picture.
  gsap.set("#r-track-lilas, #r-track-piste", { attr: { "stroke-dasharray": "0 1" } });
  tl.fromTo("#r-track-lilas", { attr: { "stroke-dasharray": "0.42 1" } }, { attr: { "stroke-dasharray": "1 1" }, duration: 5.5, ease: "none" }, 0);
  leave("#r-walk", T.run);
  enter("#r-run", T.run);
  tl.to("#r-track-piste", { attr: { "stroke-dasharray": "1 1" }, duration: 3.2, ease: "power1.in" }, T.run);
  leave("#r-run", T.later);
  enter("#r-later", T.later);
  T.figures.forEach(function (at, index) {
    tl.fromTo(
      card + ".figures > div:nth-child(" + (index + 1) + ")",
      { scale: 0.7, opacity: 0 },
      { scale: 1, opacity: 1, duration: 0.45, ease: "back.out(1.8)" },
      at,
    );
  });
  leave("#r-later", T.app);
  leave(".figures", T.app);
  tl.fromTo(card + "#r-app .icon", { scale: 0.6, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.5, ease: "back.out(1.7)" }, T.app);
  enter("#r-app .line-card", T.app + 0.15);
  tl.set(card + "#r-app, #r-tracks", { opacity: 0 }, T.cuts[0][0]);
  tl.set(section, { visibility: "hidden" }, T.cuts[0][0]);

  // ---------- The app ----------
  // A seek does not call onUpdate: a property's setter moves the film.
  function playhead(film) {
    var at = 0;
    return Object.defineProperty({}, "at", {
      get: function () { return at; },
      set: function (value) { at = value; film.time(value); },
    });
  }
  var heads = {};
  T.cuts.forEach(function (cut, index) {
    var name = cut[1];
    var length = cut[3] - cut[2];
    var picture = document.getElementById("film-" + name);
    heads[name] = heads[name] || playhead(films[name]);
    tl.set(picture, { visibility: "visible" }, cut[0]);
    tl.fromTo(heads[name], { at: cut[2] }, { at: cut[3], duration: length, ease: "none", immediateRender: false }, cut[0]);
    // Each piece lands with a small push, on the beat.
    tl.fromTo(picture, { scale: 1.05, transformOrigin: "50% 45%" }, { scale: 1, duration: 0.5, ease: "power3.out", immediateRender: false }, cut[0]);
    var next = T.cuts[index + 1];
    if (!next || next[1] !== name) tl.set(picture, { visibility: "hidden" }, cut[0] + length);
  });

  // ---------- The last card ----------
  tl.set(section, { visibility: "visible" }, T.end);
  tl.set("#r-tracks", { opacity: 1 }, T.end);
  tl.fromTo(
    "#r-track-lilas, #r-track-piste",
    { attr: { "stroke-dasharray": "0 1" } },
    { attr: { "stroke-dasharray": "1 1" }, duration: 1.4, stagger: 0.12, ease: "power2.inOut", immediateRender: false },
    T.end,
  );
  tl.fromTo(card + "#r-end .icon", { scale: 0.6, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.5, ease: "back.out(1.7)" }, T.end);
  enter("#r-end .name", T.end + 0.12);
  enter("#r-end .facts", T.end + 0.5);
  tl.fromTo(card + "#r-end .url", { xPercent: -50, scale: 0.8, opacity: 0 }, { xPercent: -50, scale: 1, opacity: 1, duration: 0.5, ease: "back.out(1.8)" }, T.end + 1);
  enter("#r-end .note", T.end + 1.5);
  tl.to({}, { duration: T.duration }, 0);

  window.__timelines = window.__timelines || {};
  window.__timelines["foulee"] = tl;
})();
