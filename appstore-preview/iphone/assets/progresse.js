// The film « Progresse »: its timeline. The pictures are in index.html
// (#film-progresse), the cues in progresse.timing.js. main.js places the
// timeline on the three films' own.
//
// Everything here only moves or fades: GSAP tweens, nothing computed.
(function () {
  window.Foulee.apply();

  var T = window.FouleeTiming.progresse;
  var tl = gsap.timeline({ paused: true });

  // Where a finger lands, in the frame's pixels: the phone's screen starts at
  // (91.2, 341.2) and shows a point as 1.6 pixels.
  function at(x, y) {
    return { left: 91.2 + x * 1.6, top: 341.2 + y * 1.6 };
  }
  function tap(time, point) {
    tl.set("#p-tap", at(point[0], point[1]), time - 0.14);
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

  var ICON = [72, 606]; // Foulée's icon on the Home Screen
  gsap.set("#p-app", { opacity: 0, scale: 0.155, borderRadius: 70, transformOrigin: ICON[0] + "px " + ICON[1] + "px" });
  gsap.set("#p-dim", { opacity: 0 });
  gsap.set("#p-bilan, #p-share", { y: 900 });
  gsap.set("#p-story, #p-preview-story", { opacity: 0 });
  gsap.set("#p-wrist", { x: 760, y: 1242, rotation: 9, transformOrigin: "50% 50%" });
  gsap.set("#p-end > :not(svg), #p-end svg path", { opacity: 0 });

  // The Home Screen and the wrist: the widgets settle, the rings close, the watch comes in.
  caption("wrist", 0, T.open + 0.5);
  tl.fromTo("#p-rig", { y: 46, scale: 0.975, transformOrigin: "50% 60%" }, { y: 0, scale: 1, duration: 0.9, ease: "power3.out" }, 0);
  tl.fromTo("#p-springboard .widget", { scale: 0.9 }, { scale: 1, duration: 0.6, stagger: 0.1, ease: "back.out(1.8)" }, 0.05);
  tl.from("#p-springboard .ring-steps, #p-springboard .ring-minutes", { attr: { "stroke-dasharray": "0 1" }, duration: 1.1, stagger: 0.05, ease: "power2.out" }, 0.3);
  tl.to("#p-wrist", { x: 197, rotation: 0, duration: 0.85, ease: "power3.out" }, T.watch);
  tl.from("#p-wrist .ring-steps, #p-wrist .ring-minutes", { attr: { "stroke-dasharray": "0 1" }, duration: 1.0, stagger: 0.05, ease: "power2.out" }, T.watch + 0.45);

  // The app opens from its icon, on the home after the outing.
  tap(T.open, ICON);
  tl.to("#p-wrist", { x: 800, rotation: 9, duration: 0.5, ease: "power2.in" }, T.open - 0.15);
  tl.to("#p-app", { opacity: 1, duration: 0.2, ease: "none" }, T.open + 0.12);
  tl.to("#p-app", { scale: 1, borderRadius: 0, duration: 0.55, ease: "power3.out" }, T.open + 0.12);

  // « Ta semaine » opens the Bilan: the home steps back, the sheet rises, the bars grow.
  tap(T.week, [220, 636]);
  tl.to("#p-week-card", { opacity: 0.55, duration: 0.1, yoyo: true, repeat: 1 }, T.week);
  tl.to("#p-dim", { opacity: 0.5, duration: 0.5, ease: "power1.out" }, T.week + 0.12);
  tl.to("#p-home-page", { scale: 0.94, y: 12, transformOrigin: "50% 0%", duration: 0.5, ease: "power2.out" }, T.week + 0.12);
  tl.set("#p-app > .status", { color: "#fff" }, T.week + 0.25);
  tl.to("#p-bilan", { y: 0, duration: 0.7, ease: "power3.out" }, T.week + 0.12);
  tl.from("#p-bilan .day-bars .bar", { scaleY: 0, transformOrigin: "50% 100%", duration: 0.6, stagger: 0.06, ease: "power2.out" }, T.week + 0.55);
  caption("bilan", T.week + 0.35, T.share + 0.3);
  tl.to("#p-bilan-column", { y: -572, duration: 1.2, ease: "power2.inOut" }, T.scroll);
  tl.from("#p-comparison .bar", { scaleX: 0, transformOrigin: "0% 50%", duration: 0.5, stagger: 0.07, ease: "power2.out" }, T.scroll + 0.7);
  tl.from("#p-comparison .chip", { scale: 0, duration: 0.35, stagger: 0.12, ease: "back.out(2.2)" }, T.scroll + 1.1);

  // The share sheet: the picture, portrait at first, then the story format.
  tap(T.share, [342, 112]);
  tl.to("#p-bilan", { scale: 0.95, y: -8, transformOrigin: "50% 0%", duration: 0.5, ease: "power2.out" }, T.share + 0.12);
  tl.to("#p-share", { y: 0, duration: 0.7, ease: "power3.out" }, T.share + 0.12);
  caption("share", T.share + 0.45, T.end - 0.1);
  tap(T.format, [320, 213]);
  tl.set("#p-format-portrait", { backgroundColor: "transparent", boxShadow: "none" }, T.format + 0.05);
  tl.set("#p-format-story", { backgroundColor: "#fff", boxShadow: "0 2px 6px rgb(0 0 0 / 0.1)" }, T.format + 0.05);
  tl.to("#p-preview-portrait", { opacity: 0, duration: 0.25, ease: "power1.in" }, T.format + 0.05);
  tl.to("#p-preview-story", { opacity: 1, duration: 0.3, ease: "power1.out" }, T.format + 0.12);

  // « Partager »: the picture leaves the sheet and lands in a story.
  tap(T.send, [220, 884]);
  tl.to("#p-send", { scale: 0.96, filter: "brightness(0.94)", duration: 0.1, yoyo: true, repeat: 1 }, T.send);
  tl.to("#p-story", { opacity: 1, duration: 0.35, ease: "power1.out" }, T.story);
  tl.set("#p-preview-story", { opacity: 0 }, T.story + 0.02);
  // The card starts where the preview stood (five points higher, at its size).
  tl.fromTo(
    "#p-story-card",
    { y: -5, scale: 0.6875, rotation: 0 },
    { y: 0, scale: 0.94, rotation: -2.2, duration: 0.75, ease: "power3.inOut" },
    T.story,
  );
  tl.fromTo("#p-story-progress", { width: "0%" }, { width: "100%", duration: T.end - T.story - 0.5, ease: "none" }, T.story + 0.4);

  // Someone likes it.
  tap(T.like, [356, 883]);
  tl.to("#p-heart", { color: "#ff6036", duration: 0.05 }, T.like);
  tl.fromTo("#p-heart", { scale: 1 }, { scale: 1.4, duration: 0.14, yoyo: true, repeat: 1, ease: "power2.out", transformOrigin: "50% 50%" }, T.like);
  var fly = document.getElementById("p-heart-fly");
  [[-36, -250], [18, -310], [-70, -360], [40, -420], [-12, -480]].forEach(function (drift, index) {
    var heart = document.createElement("i");
    heart.innerHTML = '<svg class="ic"><use href="#i-heart" /></svg>';
    fly.appendChild(heart);
    gsap.set(heart, { x: 341, y: 868 });
    tl.fromTo(
      heart,
      { x: 341, y: 868, scale: 0.5, opacity: 0 },
      { x: 341 + drift[0], y: 868 + drift[1], scale: 1.15, opacity: 1, duration: 0.5, ease: "power1.out" },
      T.like + 0.08 + index * 0.13,
    );
    tl.to(heart, { y: 868 + drift[1] - 90, opacity: 0, duration: 0.6, ease: "power1.in" }, T.like + 0.58 + index * 0.13);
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
