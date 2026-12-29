// The frame and the device, set before any film builds its timeline.
//
// The films are drawn on a stage of 886 x 1920, the 6.9" iPhone's preview.
// Another frame (the iPad's 1200 x 1600, a store board's canvas) shows the
// same stage scaled to its height and centred; what fills the frame (the
// ground, the map) runs `extra` stage pixels further on each side.
//
// The device is which screen the films draw: `iphone` (and `ipad`, where
// Foulée is the iPhone app in compatibility mode) or `duo`, the iPhone Duo's
// inner screen, 669 x 951 points, where the app lays itself out on a wider
// column and shows its sheets as cards (ADR 0015).
//
// Both come from the page's address (?device=duo&frame=1200x1600), then
// from the composition's variables, then from the root element. A store
// board (tools/boards.js) also says how much of the stage's height it
// shows (&shown=1680): the stage is scaled for that much to fill the frame.
(function () {
  var root = document.getElementById("root");
  var query = window.location.search || "";
  var variables = {};
  try {
    variables = (window.__hyperframes && window.__hyperframes.getVariables && window.__hyperframes.getVariables()) || {};
  } catch (error) {}

  var device = (/[?&]device=(iphone|duo|ipad)/.exec(query) || [])[1] || variables.device || root.getAttribute("data-device") || "iphone";
  var asked = /[?&]frame=(\d+(?:\.\d+)?)x(\d+(?:\.\d+)?)/.exec(query);
  var width = asked ? Number(asked[1]) : Number(root.getAttribute("data-width"));
  var height = asked ? Number(asked[2]) : Number(root.getAttribute("data-height"));
  var STAGE = { width: 886, height: 1920 };
  var shown = /[?&]shown=(\d+(?:\.\d+)?)/.exec(query);
  var scale = height / (shown ? Number(shown[1]) : STAGE.height);
  var extra = Math.max(0, (width / scale - STAGE.width) / 2);

  var style = document.documentElement.style;
  style.setProperty("--frame-width", width + "px");
  style.setProperty("--frame-height", height + "px");
  style.setProperty("--stage-scale", scale);
  // A board a hair taller than the stage (the 6.9" iPhone's) gets a stage of its height.
  style.setProperty("--stage-height", Math.max(STAGE.height, shown ? Number(shown[1]) : 0) + "px");
  style.setProperty("--extra", extra + "px");
  root.classList.add("device-" + (device === "duo" ? "duo" : "iphone"));
  if (shown) root.classList.add("board");

  var stage = document.getElementById("stage");

  /** An element's place on the stage, in stage pixels, as it is laid out now:
      ask before a timeline moves it. */
  function box(element) {
    if (typeof element === "string") element = document.querySelector(element);
    var own = element.getBoundingClientRect();
    var frame = stage.getBoundingClientRect();
    var ratio = frame.width / STAGE.width;
    return {
      left: (own.left - frame.left) / ratio,
      top: (own.top - frame.top) / ratio,
      width: own.width / ratio,
      height: own.height / ratio,
    };
  }
  /** The centre of an element on the stage: where a finger lands on it. */
  function spot(element, shiftX, shiftY) {
    var b = box(element);
    return { left: b.left + b.width / 2 + (shiftX || 0), top: b.top + b.height / 2 + (shiftY || 0) };
  }
  /** How far a sheet's column scrolls for `target` to sit `under` points
      below the sheet's top. */
  function scrollTo(column, target, under) {
    if (typeof column === "string") column = document.querySelector(column);
    if (typeof target === "string") target = document.querySelector(target);
    return -Math.max(0, target.offsetTop + column.offsetTop - under);
  }
  /** How far a sheet's column scrolls to its end, `margin` points of the
      sheet left under its last row. */
  function scrollToEnd(column, margin) {
    if (typeof column === "string") column = document.querySelector(column);
    return -Math.max(0, column.offsetTop + column.scrollHeight + margin - column.parentElement.clientHeight);
  }

  // The home's goal card (GoalTracks): two tracks that rise from the left and
  // run level to the card's right edge, wherever that edge is. Each
  // `svg.tracks` says how full they are in data-minutes and data-steps.
  var NS = "http://www.w3.org/2000/svg";
  var TRACKS = [
    { key: "minutes", color: "#ff6036", start: "M10 151.27L32.21 89.58Q52.71 32.63 113.07 32.63L", level: 32.63 },
    { key: "steps", color: "#c5afff", start: "M48 151.27L59.14 120.33Q69.42 91.77 99.69 91.77L", level: 91.77 },
  ];
  document.querySelectorAll("svg.tracks[data-minutes]").forEach(function (svg) {
    var card = svg.parentElement.offsetWidth;
    svg.setAttribute("viewBox", "0 0 " + card + " 152");
    svg.style.width = card + "px";
    TRACKS.forEach(function (track) {
      var fill = Number(svg.getAttribute("data-" + track.key));
      var d = track.start + (card - 30.5) + " " + track.level;
      function path(attributes) {
        var element = document.createElementNS(NS, "path");
        element.setAttribute("d", d);
        for (var key in attributes) element.setAttribute(key, attributes[key]);
        svg.appendChild(element);
        return element;
      }
      path({ stroke: "#48374e" });
      if (fill <= 0) return;
      var line = path({ stroke: track.color, pathLength: 1, "stroke-dasharray": fill + " 1" });
      var end = line.getPointAtLength(line.getTotalLength() * Math.min(fill, 1));
      var dot = document.createElementNS(NS, "circle");
      dot.setAttribute("cx", end.x);
      dot.setAttribute("cy", end.y);
      dot.setAttribute("r", 4.2);
      dot.setAttribute("fill", fill >= 1 ? "#241731" : "#ffe67b");
      svg.appendChild(dot);
    });
  });

  window.FouleeStage = { device: device, duo: device === "duo", extra: extra, scale: scale, width: STAGE.width + 2 * extra, height: STAGE.height, box: box, spot: spot, scrollTo: scrollTo, scrollToEnd: scrollToEnd };
})();
