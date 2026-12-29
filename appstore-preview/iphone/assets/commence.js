// The film « Commence »: its timeline. The pictures are in index.html
// (#film-commence), the cues in commence.timing.js. main.js places the
// timeline on the three films' own.
(function () {
  window.Foulee.apply();

  var T = window.FouleeTiming.commence;
  var tl = gsap.timeline({ paused: true });

  // Where a finger lands on the stage, read from the page before anything moves.
  var stage = window.FouleeStage;
  var BUTTON = stage.spot("#c-begin"); // the setup's main button, the same place on every screen
  var spots = {
    run: stage.spot("#c-choice-run"),
    other: stage.spot("#c-other"),
    start: stage.spot("#c-start"),
    thumb: stage.spot("#c-slider-thumb"),
  };
  var rail = stage.box("#c-goal .slider");
  var PAGE = document.querySelector("#c-rig .screen").offsetWidth; // a setup page comes in from the screen's right edge
  var phoneTop = stage.box("#c-rig .phone").top;
  var wallEnd = stage.box("#film-commence .wall").top + 622; // under the rows of sports
  var pickerScroll = stage.scrollToEnd("#c-picker-column", 142);
  function tap(time, point) {
    tl.set("#c-tap", point, time - 0.14);
    tl.fromTo("#c-tap", { scale: 0.4, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.16, ease: "power2.out" }, time - 0.12);
    tl.to("#c-tap", { scale: 1.7, opacity: 0, duration: 0.42, ease: "power1.out" }, time + 0.06);
  }
  function press(time, button) {
    tl.to(button, { scale: 0.96, filter: "brightness(0.94)", duration: 0.1, ease: "power1.out" }, time);
    tl.to(button, { scale: 1, filter: "brightness(1)", duration: 0.2, ease: "power1.out" }, time + 0.14);
  }
  function caption(id, from, to) {
    var element = document.getElementById("c-caption-" + id);
    tl.set(element, { opacity: 1 }, from);
    tl.fromTo(
      element.querySelectorAll(".eyebrow, .line"),
      { y: 38, opacity: 0 },
      { y: 0, opacity: 1, duration: 0.5, stagger: 0.07, ease: "power3.out" },
      from,
    );
    if (to) tl.to(element, { opacity: 0, y: -18, duration: 0.3, ease: "power2.in" }, to - 0.3);
  }
  // One screen of the setup gives way to the next.
  function step(time, leaving, arriving) {
    tl.to(leaving, { x: -150, opacity: 0, duration: 0.3, ease: "power2.in" }, time + 0.12);
    tl.fromTo(arriving, { x: PAGE, opacity: 0 }, { x: 0, opacity: 1, duration: 0.38, ease: "power3.out" }, time + 0.22);
  }

  gsap.set("#c-rig", { y: 1750 });
  gsap.set("#c-sports, #c-goal, #c-perm", { x: PAGE, opacity: 0 });
  gsap.set("#c-home, #c-dim", { opacity: 0 });
  gsap.set("#c-picker", { y: 900 });

  // The title: it is there from the first frame, and the two tracks run in.
  tl.fromTo("#c-track-lilas", { attr: { "stroke-dasharray": "0 1" } }, { attr: { "stroke-dasharray": "1 1" }, duration: 1.3, ease: "power2.out" }, 0);
  tl.fromTo("#c-track-piste", { attr: { "stroke-dasharray": "0 1" } }, { attr: { "stroke-dasharray": "1 1" }, duration: 1.3, ease: "power2.out" }, 0.2);
  tl.fromTo("#c-title-icon", { scale: 0.86 }, { scale: 1, duration: 0.9, ease: "back.out(1.6)" }, 0);
  tl.to("#c-title", { y: -260, scale: 0.8, opacity: 0, duration: 0.55, ease: "power2.in" }, T.phone - 0.55);

  // The setup: a cover and three steps.
  tl.to("#c-rig", { y: 0, duration: 0.95, ease: "expo.out" }, T.phone - 0.35);
  caption("setup", T.phone + 0.15, T.home - 0.1);
  tap(T.begin, BUTTON);
  press(T.begin, "#c-begin");
  step(T.begin, "#c-welcome", "#c-sports");
  tap(T.pick, spots.run);
  tl.set("#c-choice-run", { attr: { class: "choice on" } }, T.pick + 0.05);
  tl.fromTo("#c-choice-run", { scale: 0.97 }, { scale: 1, duration: 0.25, ease: "back.out(2.5)" }, T.pick + 0.05);
  tap(T.next, BUTTON);
  press(T.next, "#c-next-1");
  step(T.next, "#c-sports", "#c-goal");

  // The daily goal: the slider goes from 20 to 30 minutes, five at a time.
  var thumb = document.getElementById("c-slider-thumb");
  var fill = document.getElementById("c-slider-fill");
  var figure = document.getElementById("c-minutes");
  var goal = {};
  var minutes = 20;
  Object.defineProperty(goal, "minutes", {
    get: function () {
      return minutes;
    },
    set: function (value) {
      minutes = value;
      var share = ((value - 10) / 50) * 100;
      thumb.style.left = share + "%";
      fill.style.width = share + "%";
      figure.textContent = Math.round(value / 5) * 5;
    },
  });
  goal.minutes = 20;
  // The finger rides the thumb, from 20 to 30 minutes: a fifth of the rail.
  tl.set("#c-tap", { left: rail.left + rail.width * 0.2, top: rail.top + rail.height / 2 }, T.slide[0] - 0.2);
  tl.fromTo("#c-tap", { scale: 0.4, opacity: 0 }, { scale: 0.8, opacity: 1, duration: 0.16, ease: "power2.out" }, T.slide[0] - 0.18);
  tl.to("#c-tap", { x: rail.width * 0.2, duration: T.slide[1] - T.slide[0], ease: "power1.inOut" }, T.slide[0]);
  tl.to(goal, { minutes: 30, duration: T.slide[1] - T.slide[0], ease: "power1.inOut" }, T.slide[0]);
  tl.to("#c-tap", { scale: 1.5, opacity: 0, duration: 0.3, ease: "power1.out" }, T.slide[1] + 0.05);
  tl.set("#c-tap", { x: 0 }, T.slide[1] + 0.4);
  tap(T.goal, BUTTON);
  press(T.goal, "#c-next-2");
  step(T.goal, "#c-goal", "#c-perm");

  // The permissions: one button asks both.
  tap(T.allow, BUTTON);
  press(T.allow, "#c-allow");
  document.querySelectorAll("#c-perm .permission").forEach(function (row, index) {
    var ask = row.querySelector(".ask");
    var asked = row.querySelector(".asked");
    if (!ask) return;
    tl.set(ask, { display: "none" }, T.allow + 0.3 + index * 0.22);
    tl.set(asked, { display: "block" }, T.allow + 0.3 + index * 0.22);
    tl.fromTo(asked, { scale: 0.6 }, { scale: 1, duration: 0.3, ease: "back.out(2.5)" }, T.allow + 0.3 + index * 0.22);
  });

  // The home, some weeks on: the goal's two tracks fill, the week's days land.
  tl.set("#c-perm", { opacity: 0 }, T.home);
  tl.set("#c-home", { opacity: 1 }, T.home);
  tl.fromTo("#c-home > *", { y: 34, opacity: 0 }, { y: 0, opacity: 1, duration: 0.55, stagger: 0.06, ease: "power3.out" }, T.home);
  tl.from("#c-goal-card .tracks path[pathLength]", { attr: { "stroke-dasharray": "0 1" }, duration: 1.0, stagger: 0.15, ease: "power2.out" }, T.home + 0.35);
  tl.from("#c-goal-card .tracks circle", { opacity: 0, duration: 0.2, stagger: 0.15 }, T.home + 1.2);
  tl.from("#c-week-strip .disc", { scale: 0, duration: 0.35, stagger: 0.07, ease: "back.out(2)" }, T.home + 0.7);
  caption("home", T.home + 0.2, T.sport + 0.3);
  tl.to("#c-rig", { scale: 1.1, transformOrigin: "50% 17%", duration: 1.3, ease: "power2.inOut" }, T.home + 1.8);
  tl.to("#c-rig", { scale: 1, duration: 0.9, ease: "power2.inOut" }, T.sport - 1.3);

  // « Autre sport »: the sheet, its list, then the eighteen illustrations.
  tap(T.sport, spots.other);
  tl.to("#c-other", { opacity: 0.5, duration: 0.1, yoyo: true, repeat: 1 }, T.sport);
  tl.to("#c-dim", { opacity: 0.5, duration: 0.5, ease: "power1.out" }, T.sport + 0.12);
  tl.to("#c-home", { scale: 0.94, y: 12, transformOrigin: "50% 0%", duration: 0.5, ease: "power2.out" }, T.sport + 0.12);
  tl.to("#c-picker", { y: 0, duration: 0.7, ease: "power3.out" }, T.sport + 0.12);
  caption("sports", T.sport + 0.5, T.back + 0.2);
  tl.to("#c-picker-column", { y: pickerScroll, duration: 1.0, ease: "power2.inOut" }, T.sport + 0.8);
  // The phone goes down until its top edge is under the rows of sports.
  tl.to("#c-rig", { y: wallEnd - phoneTop, duration: 0.85, ease: "power3.inOut" }, T.wall - 0.35);
  var drift = T.back - T.wall - 0.3;
  var E = stage.extra; // a wider frame shows the rows further on each side
  [
    // a row is 2 610 pixels wide: where it comes from, where it lands, where it drifts to
    ["#c-wall-0", 900 + E, 40 - E, -1150 - E],
    ["#c-wall-1", -2700 - E, -1700 + E, -560 + E],
    ["#c-wall-2", 900 + E, 170 - E, -980 - E],
  ].forEach(function (row, index) {
    var enter = T.wall - 0.1 + index * 0.1;
    tl.fromTo(row[0], { x: row[1], opacity: 0 }, { x: row[2], opacity: 1, duration: 0.7, ease: "power3.out" }, enter);
    tl.to(row[0], { x: row[3], duration: drift, ease: "none" }, enter + 0.7);
    tl.to(row[0], { opacity: 0, y: -40, duration: 0.4, ease: "power2.in" }, T.back - 0.4 + index * 0.06);
  });

  // Back to the home: the button waits for the first outing.
  tl.set("#c-picker", { y: 900 }, T.back - 0.3);
  tl.set("#c-dim", { opacity: 0 }, T.back - 0.3);
  tl.set("#c-home", { scale: 1, y: 0 }, T.back - 0.3);
  tl.to("#c-rig", { y: 0, duration: 0.95, ease: "expo.out" }, T.back);
  caption("go", T.back + 0.45, null);
  T.pulse.forEach(function (time) {
    tl.fromTo(
      "#c-start",
      { boxShadow: "0 0 0 0px rgb(255 96 54 / 0.65)" },
      { boxShadow: "0 0 0 26px rgb(255 96 54 / 0)", duration: 0.85, ease: "power1.out" },
      time,
    );
    tl.fromTo("#c-start", { scale: 1 }, { scale: 1.03, duration: 0.16, yoyo: true, repeat: 1, ease: "power2.out" }, time);
  });
  tap(T.final, spots.start);
  press(T.final, "#c-start");

  // Thirty seconds, whatever the last tween.
  tl.to({}, { duration: T.duration }, 0);

  window.FouleeFilms = window.FouleeFilms || {};
  window.FouleeFilms.commence = tl;
})();
