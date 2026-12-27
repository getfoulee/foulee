// The three films on one timeline, « Commence », « Bouge », « Progresse »,
// thirty seconds each. A film builds its own timeline (assets/<film>.js) and
// leaves it in window.FouleeFilms; here each is set at its place and shown
// only during its own thirty seconds.
(function () {
  var ORDER = ["commence", "bouge", "progresse"];
  var LENGTH = 30;
  var films = window.FouleeFilms || {};
  var master = gsap.timeline({ paused: true });
  var offsets = {};

  ORDER.forEach(function (name, index) {
    var film = films[name];
    var section = document.getElementById("film-" + name);
    var start = index * LENGTH;
    offsets[name] = start;
    if (!film || !section) return;
    // A film's timeline is built paused; inside the master it must run.
    master.add(film.paused(false), start);
    if (start > 0) master.set(section, { visibility: "visible" }, start);
    else section.style.visibility = "visible";
    if (index < ORDER.length - 1) master.set(section, { visibility: "hidden" }, start + LENGTH);
  });
  // Ninety seconds whatever the films hold, so that a film's place never moves.
  master.to({}, { duration: ORDER.length * LENGTH }, 0);

  window.FouleeFilms = films;
  window.FouleeFilms.offsets = offsets;
  window.__timelines = window.__timelines || {};
  window.__timelines["foulee"] = master;
})();
