// The film « Progresse »: its timeline. The pictures are in index.html
// (#film-progresse), the cues in progresse.timing.js. main.js places the
// timeline on the three films' own.
//
// Everything here only moves or fades: GSAP tweens, nothing computed.
(function () {
  window.Foulee.apply();

  var T = window.FouleeTiming.progresse;
  var tl = gsap.timeline({ paused: true });

  // Where things stand on the stage, read from the page before anything moves.
  var stage = window.FouleeStage;
  var spots = {
    icon: stage.spot("#p-icon img"),
    week: stage.spot("#p-week-card .head"),
    share: stage.spot("#p-share-button"),
    format: stage.spot("#p-format-story"),
    send: stage.spot("#p-send"),
    heart: stage.spot("#p-heart"),
  };
  // The same places inside the app's screen, in its own points.
  var app = stage.box("#p-app");
  var points = app.width / document.getElementById("p-app").offsetWidth;
  function inApp(spot) {
    return { x: (spot.left - app.left) / points, y: (spot.top - app.top) / points };
  }
  var ICON = inApp(spots.icon);
  var HEART = inApp(spots.heart);
  var previewToCard = inApp(stage.spot("#p-preview-story")).y - inApp(stage.spot("#p-story-card")).y;
  // The watch comes to rest over the phone's lower right corner.
  var phone = stage.box("#p-rig .phone");
  var WATCH = { x: phone.left + phone.width - 617.2, y: phone.top + phone.height - (stage.duo ? 520 : 648) };
  var bilanScroll = stage.scrollTo("#p-bilan-column", "#p-bilan .sessions", 32);
  function tap(time, point) {
    tl.set("#p-tap", point, time - 0.14);
    tl.fromTo("#p-tap", { scale: 0.4, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.16, ease: "power2.out" }, time - 0.12);
    tl.to("#p-tap", { scale: 1.7, opacity: 0, duration: 0.42, ease: "power1.out" }, time + 0.06);
  }
  function caption(id, from, to) {
    var element = document.getElementById("p-caption-" + id);
    if (from > 0) {
      tl.set(element, { opacity: 1 }, from);
      tl.fromTo(
        element.querySelectorAll(".eyebrow, .line"),
        { y: 38, opacity: 0 },
        { y: 0, opacity: 1, duration: 0.5, stagger: 0.07, ease: "power3.out" },
        from,
      );
    } else {
      gsap.set(element, { opacity: 1 }); // there from the first frame
    }
    tl.to(element, { opacity: 0, y: -18, duration: 0.3, ease: "power2.in" }, to - 0.3);
  }

  // The app opens from Foulée's icon on the Home Screen.
  gsap.set("#p-app", { opacity: 0, scale: 0.155, borderRadius: 70, transformOrigin: ICON.x + "px " + ICON.y + "px" });
  gsap.set("#p-dim", { opacity: 0 });
  gsap.set("#p-bilan, #p-share", { y: 900 });
  gsap.set("#p-story, #p-preview-story", { opacity: 0 });
  gsap.set("#p-wrist", { x: 760 + stage.extra, y: WATCH.y, rotation: 9, transformOrigin: "50% 50%" });
  gsap.set("#p-end > :not(svg), #p-end svg path", { opacity: 0 });

  // The Home Screen and the wrist: the widgets settle, the rings close, the watch comes in.
  caption("wrist", 0, T.open + 0.5);
  tl.fromTo("#p-rig", { y: 46, scale: 0.975, transformOrigin: "50% 60%" }, { y: 0, scale: 1, duration: 0.9, ease: "power3.out" }, 0);
  tl.fromTo("#p-springboard .widget", { scale: 0.9 }, { scale: 1, duration: 0.6, stagger: 0.1, ease: "back.out(1.8)" }, 0.05);
  tl.from("#p-springboard .ring-steps, #p-springboard .ring-minutes", { attr: { "stroke-dasharray": "0 1" }, duration: 1.1, stagger: 0.05, ease: "power2.out" }, 0.3);
  tl.to("#p-wrist", { x: WATCH.x, rotation: 0, duration: 0.85, ease: "power3.out" }, T.watch);
  tl.from("#p-wrist .ring-steps", { attr: { "stroke-dasharray": "0 1" }, duration: 1.0, ease: "power2.out" }, T.watch + 0.45);

  // The app opens from its icon, on the home after the outing.
  tap(T.open, spots.icon);
  tl.to("#p-wrist", { x: 800 + stage.extra, rotation: 9, duration: 0.5, ease: "power2.in" }, T.open - 0.15);
  tl.to("#p-app", { opacity: 1, duration: 0.2, ease: "none" }, T.open + 0.12);
  tl.to("#p-app", { scale: 1, borderRadius: 0, duration: 0.55, ease: "power3.out" }, T.open + 0.12);

  // « Ta semaine » opens the Bilan: the home steps back, the sheet rises, the bars grow.
  tap(T.week, spots.week);
  tl.to("#p-week-card", { opacity: 0.55, duration: 0.1, yoyo: true, repeat: 1 }, T.week);
  tl.to("#p-dim", { opacity: 0.5, duration: 0.5, ease: "power1.out" }, T.week + 0.12);
  tl.to("#p-home-page", { scale: 0.94, y: 12, transformOrigin: "50% 0%", duration: 0.5, ease: "power2.out" }, T.week + 0.12);
  tl.set("#p-app > .status", { color: "#fff" }, T.week + 0.25);
  tl.to("#p-bilan", { y: 0, duration: 0.7, ease: "power3.out" }, T.week + 0.12);
  tl.from("#p-bilan .day-bars .bar", { scaleY: 0, transformOrigin: "50% 100%", duration: 0.6, stagger: 0.06, ease: "power2.out" }, T.week + 0.55);
  caption("bilan", T.week + 0.35, T.share + 0.3);
  tl.to("#p-bilan-column", { y: bilanScroll, duration: 1.2, ease: "power2.inOut" }, T.scroll);
  tl.from("#p-comparison .bar", { scaleX: 0, transformOrigin: "0% 50%", duration: 0.5, stagger: 0.07, ease: "power2.out" }, T.scroll + 0.7);
  tl.from("#p-comparison .chip", { scale: 0, duration: 0.35, stagger: 0.12, ease: "back.out(2.2)" }, T.scroll + 1.1);

  // The share sheet: the picture, portrait at first, then the story format.
  tap(T.share, spots.share);
  tl.to("#p-bilan", { scale: 0.95, y: -8, transformOrigin: "50% 0%", duration: 0.5, ease: "power2.out" }, T.share + 0.12);
  tl.to("#p-share", { y: 0, duration: 0.7, ease: "power3.out" }, T.share + 0.12);
  caption("share", T.share + 0.45, T.end - 0.1);
  tap(T.format, spots.format);
  tl.set("#p-format-portrait", { backgroundColor: "transparent", boxShadow: "none" }, T.format + 0.05);
  tl.set("#p-format-story", { backgroundColor: "#fff", boxShadow: "0 2px 6px rgb(0 0 0 / 0.1)" }, T.format + 0.05);
  tl.to("#p-preview-portrait", { opacity: 0, duration: 0.25, ease: "power1.in" }, T.format + 0.05);
  tl.to("#p-preview-story", { opacity: 1, duration: 0.3, ease: "power1.out" }, T.format + 0.12);

  // « Partager »: the picture leaves the sheet and lands in a story.
  tap(T.send, spots.send);
  tl.to("#p-send", { scale: 0.96, filter: "brightness(0.94)", duration: 0.1, yoyo: true, repeat: 1 }, T.send);
  tl.to("#p-story", { opacity: 1, duration: 0.35, ease: "power1.out" }, T.story);
  tl.set("#p-preview-story", { opacity: 0 }, T.story + 0.02);
  // The card starts where the preview stood, at its size.
  tl.fromTo(
    "#p-story-card",
    { y: previewToCard, scale: 0.6875, rotation: 0 },
    { y: 0, scale: 0.94, rotation: -2.2, duration: 0.75, ease: "power3.inOut" },
    T.story,
  );
  tl.fromTo("#p-story-progress", { width: "0%" }, { width: "100%", duration: T.end - T.story - 0.5, ease: "none" }, T.story + 0.4);

  // Someone likes it.
  tap(T.like, spots.heart);
  tl.to("#p-heart", { color: "#ff6036", duration: 0.05 }, T.like);
  tl.fromTo("#p-heart", { scale: 1 }, { scale: 1.4, duration: 0.14, yoyo: true, repeat: 1, ease: "power2.out", transformOrigin: "50% 50%" }, T.like);
  var fly = document.getElementById("p-heart-fly");
  [[-36, -250], [18, -310], [-70, -360], [40, -420], [-12, -480]].forEach(function (drift, index) {
    var heart = document.createElement("i");
    heart.innerHTML = '<svg class="ic"><use href="#i-heart" /></svg>';
    fly.appendChild(heart);
    var from = { x: HEART.x - 15, y: HEART.y - 15 };
    gsap.set(heart, from);
    tl.fromTo(
      heart,
      { x: from.x, y: from.y, scale: 0.5, opacity: 0 },
      { x: from.x + drift[0], y: from.y + drift[1], scale: 1.15, opacity: 1, duration: 0.5, ease: "power1.out" },
      T.like + 0.08 + index * 0.13,
    );
    tl.to(heart, { y: from.y + drift[1] - 90, opacity: 0, duration: 0.6, ease: "power1.in" }, T.like + 0.58 + index * 0.13);
  });

  // The last card: the phone leaves, the two tracks run in, the name and the promise.
  tl.to("#p-rig", { y: 1850, rotation: 5, duration: 0.7, ease: "power2.in" }, T.end - 0.35);
  tl.set("#p-end svg path", { opacity: 1 }, T.end);
  tl.fromTo("#p-track-lilas", { attr: { "stroke-dasharray": "0 1" } }, { attr: { "stroke-dasharray": "1 1" }, duration: 1.5, ease: "power2.out" }, T.end);
  tl.fromTo("#p-track-piste", { attr: { "stroke-dasharray": "0 1" } }, { attr: { "stroke-dasharray": "1 1" }, duration: 1.5, ease: "power2.out" }, T.end + 0.25);
  tl.fromTo("#p-end-icon", { scale: 0.4, opacity: 0, rotation: -14 }, { scale: 1, opacity: 1, rotation: 0, duration: 0.8, ease: "back.out(1.5)" }, T.end + 0.15);
  tl.fromTo("#p-end-name", { y: 60, opacity: 0 }, { y: 0, opacity: 1, duration: 0.6, ease: "power3.out" }, T.end + 0.55);
  tl.fromTo("#p-end-tagline", { y: 40, opacity: 0 }, { y: 0, opacity: 1, duration: 0.6, ease: "power3.out" }, T.end + 0.8);
  tl.fromTo("#p-end-devices", { y: 30, opacity: 0 }, { y: 0, opacity: 1, duration: 0.6, ease: "power3.out" }, T.end + 1.5);
  tl.fromTo("#p-end-promise", { scale: 0.7, opacity: 0, xPercent: -50 }, { scale: 1, opacity: 1, xPercent: -50, duration: 0.55, ease: "back.out(1.8)" }, T.end + 2.0);
  tl.fromTo("#p-end-icon", { scale: 1 }, { scale: 1.05, duration: 0.2, yoyo: true, repeat: 1, ease: "power2.out", immediateRender: false }, T.final);

  // Thirty seconds, whatever the last tween.
  tl.to({}, { duration: T.duration }, 0);

  window.FouleeFilms = window.FouleeFilms || {};
  window.FouleeFilms.progresse = tl;
})();
