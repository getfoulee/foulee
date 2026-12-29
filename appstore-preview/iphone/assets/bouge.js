// The film « Bouge »: its timeline. The pictures are in index.html
// (#film-bouge), the cues in bouge.timing.js, the map and the outing's figures
// in outing.js. main.js places the timeline on the three films' own.
//
// Two kinds of motion live here. What only moves or fades (a phone rising, a
// caption) is a GSAP tween. What must be computed (the outing's clock, the
// camera, the watch's figures) is a function of the film's time alone, called
// by the one tween that carries that time: a frame is the same however the
// timeline is sought.
(function () {
  window.Foulee.apply();

  var T = window.FouleeTiming.bouge;
  var english = window.Foulee.en;
  var city = english ? "newyork" : "paris";
  // The kilometres in French, the miles in English: not the same cues.
  var markCues = T.marks[english ? "en" : "fr"];
  var root = document.getElementById("film-bouge");
  function $(selector) {
    return root.querySelector(selector);
  }
  function clamp(value, low, high) {
    return Math.min(high, Math.max(low, value));
  }

  // ---------- The outing: a 12 min/km walk, then a run, 38 minutes in all ----------

  var route = window.FouleeRoutes[city];
  var WALK_PACE = 720;
  var OUTING = 38 * 60;
  var GOAL = 30;
  var BEFORE = 4; // minutes already done today
  var STARTED = 16 * 60 + 12; // the outing starts at 16:12
  var walkSeconds = (route.legs[0].length / 1000) * WALK_PACE;
  var outing = window.FouleeOuting.create({
    root: $("#map-scene"),
    city: city,
    mapSrc: "assets/maps/" + city + ".svg",
    miles: english,
    english: english,
    paces: { walking: WALK_PACE, running: (OUTING - walkSeconds) / (route.legs[1].length / 1000) },
    goalMinutes: GOAL,
    minutesBefore: BEFORE,
  });
  var unitName = english ? "mi" : "km";

  function wall(seconds, suffix) {
    var minutes = STARTED + Math.floor(seconds / 60);
    var hour = Math.floor(minutes / 60);
    var minute = String(minutes % 60).padStart(2, "0");
    if (!english) return hour + ":" + minute;
    return ((hour + 11) % 12) + 1 + ":" + minute + (suffix ? "\u202f" + (hour < 12 ? "AM" : "PM") : "");
  }
  function pace(secondsPerKm, step) {
    return outing.paceFigure(((Math.round(secondsPerKm / step) * step) * outing.unit) / 1000);
  }

  // ---------- Keyframes: a value along the film's time ----------

  /** `keys` are [time, value, ease into this key]; linear when no ease is named. */
  function track(keys) {
    var eases = keys.map(function (key) {
      return key[2] ? gsap.parseEase(key[2]) : null;
    });
    return function (time) {
      if (time <= keys[0][0]) return keys[0][1];
      for (var i = 1; i < keys.length; i++) {
        if (time <= keys[i][0]) {
          var from = keys[i - 1];
          var to = keys[i];
          var share = (time - from[0]) / (to[0] - from[0]);
          return from[1] + (to[1] - from[1]) * (eases[i] ? eases[i](share) : share);
        }
      }
      return keys[keys.length - 1][1];
    };
  }

  // The outing's clock. It runs in real time on the wrist, and many times
  // faster on the map; each kilometre and the goal fall on their cue.
  var clockKeys = [
    [T.wrist, 0],
    [T.walk[0], T.walk[0] - T.wrist],
    [T.walk[1], walkSeconds - (T.change - T.walk[1])],
    [T.change, walkSeconds],
    [T.run[0], walkSeconds + (T.run[0] - T.change)],
    [T.goal, (GOAL - BEFORE) * 60],
    [T.run[1], OUTING],
  ];
  outing.marks.slice(0, markCues.length).forEach(function (mark, index) {
    clockKeys.push([markCues[index], outing.secondsAt(mark.at)]);
  });
  clockKeys.sort(function (a, b) {
    return a[0] - b[0];
  });
  clockKeys.forEach(function (key, index) {
    if (index && key[1] < clockKeys[index - 1][1]) console.error("the outing's clock runs backwards at " + key[0] + " s");
  });
  var secondsAt = track(clockKeys);

  var scaleAt = track([
    [T.map - 0.3, 1.5],
    [T.walk[0] + 0.6, 1.25, "power2.out"],
    [T.walk[1], 0.95, "sine.inOut"],
    [T.change, 1.05, "power2.inOut"],
    [T.run[0], 0.95, "sine.inOut"],
    [T.run[1] - 1.8, 0.8, "sine.inOut"],
    [T.run[1] + 0.6, 0.3, "power2.inOut"],
  ]);
  var overviewAt = track([
    [T.run[1] - 1.8, 0],
    [T.run[1] + 0.6, 1, "power2.inOut"],
  ]);
  var finishedAt = track([
    [T.run[1], 0],
    [T.run[1] + 0.3, 1, "back.out(2)"],
  ]);
  // The map opens from the watch's face, as a circle.
  var revealAt = track([
    [T.map - 0.3, 0],
    [T.map + 0.6, 2300, "power2.in"],
  ]);
  var WRIST = { x: 443, y: 1038 };
  var stage = window.FouleeStage;
  // Where things stand before the timeline moves them.
  var startSpot = stage.spot("#start");
  var detailScroll = stage.scrollTo("#detail-column", "#film-bouge .route-card", 38);

  // ---------- The watch ----------

  var watch = {};
  root.querySelectorAll("[data-watch]").forEach(function (element) {
    watch[element.getAttribute("data-watch")] = element;
  });
  var watchRoot = $(".watch");
  var border = $(".watch .border");
  var haptics = root.querySelectorAll(".watch .haptic");
  var CYAN = [100, 210, 255];
  var ORANGE = [255, 159, 10];

  function heart(seconds) {
    if (seconds < walkSeconds) return 100 + 4 * Math.sin(seconds / 23) + 2 * Math.sin(seconds / 7);
    return 104 + Math.min(14, (seconds - walkSeconds) * 4.5);
  }

  function renderWatch(seconds, time) {
    var changed = seconds >= walkSeconds;
    var since = seconds - walkSeconds;
    var metres = outing.metresAt(seconds);
    var whole = Math.max(seconds, 0);

    watch.time.textContent = wall(whole, false);
    watch.head.textContent = changed
      ? (english ? "Run" : "Course") + " · " + outing.clock(since)
      : english
        ? "Walk"
        : "Marche";
    if (changed) watch.pace.textContent = since < 1.4 ? "—" : pace(outing.runSeconds / (outing.run / 1000), 5);
    else watch.pace.textContent = whole < 3 ? "—" : pace(WALK_PACE, 10);
    watch["sport-distance"].textContent = window.Foulee.dec((changed ? metres - outing.walk : metres) / outing.unit, 2);
    watch["sport-unit"].textContent = changed ? (english ? "mi running" : "km de course") : unitName;
    watch.clock.textContent = outing.clock(whole);
    if (changed) {
      watch.right.textContent = window.Foulee.dec(metres / outing.unit, 2);
      watch["right-unit"].textContent = unitName;
      watch["right-unit"].style.color = "#0a84ff";
    } else {
      watch.right.textContent = whole < 2 ? "—" : "112";
      watch["right-unit"].textContent = english ? "steps/min" : "pas/min";
      watch["right-unit"].style.color = "#bf5af2";
    }
    watch.kcal.textContent = Math.round(whole * 0.0838);
    var bpm = whole < 4 ? 92 : Math.round(heart(whole));
    watch.bpm.textContent = bpm;
    var third = bpm >= 112;
    watch.zone.textContent = third ? "Z3" : "Z2";
    watch.zone.style.color = third ? "#ffd60a" : "#30d158";
    watch.z3.setAttribute("opacity", third ? 0.6 : 0.2);
    watch.z2.setAttribute("opacity", third ? 0.2 : 0.6);
    // The last three minutes of heart rate, 60 to 180 bpm over the curve's height.
    var points = [];
    for (var i = 0; i <= 30; i++) {
      var then = whole - (30 - i) * 6;
      if (then < 0) continue;
      points.push((i * 5).toFixed(1) + "," + (30 - ((heart(then) - 60) / 120) * 30).toFixed(1));
    }
    watch.curve.setAttribute("d", points.length > 1 ? "M" + points.join("L") : "");

    // The change of sport: the border takes the run's colour in 0.6 s and
    // lights up once, and the wrist is tapped. The start taps it too.
    var mix = clamp((time - T.change) / 0.6, 0, 1);
    mix = mix * mix * (3 - 2 * mix);
    var color = CYAN.map(function (channel, index) {
      return Math.round(channel + (ORANGE[index] - channel) * mix);
    });
    watchRoot.style.setProperty("--sport", "rgb(" + color.join(" ") + ")");
    var lit = 0;
    [T.wrist, T.change].forEach(function (cue) {
      var after = time - cue;
      if (after >= 0 && after < 0.9) lit = Math.max(lit, after < 0.27 ? after / 0.27 : 1 - (after - 0.27) / 0.63);
      haptics.forEach(function (ring, index) {
        var share = (after - index * 0.16) / 0.75;
        if (share < 0 || share > 1) {
          if (ring.dataset.cue === String(cue)) ring.style.opacity = 0;
          return;
        }
        ring.dataset.cue = String(cue);
        ring.style.opacity = (1 - share) * 0.85;
        ring.style.transform = "scale(" + (1 + 0.24 * share).toFixed(4) + ")";
      });
    });
    border.style.opacity = 0.5 + 0.5 * lit;
    border.style.boxShadow = "0 0 " + (9 * lit).toFixed(2) + "px rgb(" + color.join(" ") + ")";
  }

  // ---------- The burst of the goal reached ----------

  var burstColors = ["#ff6036", "#c5afff", "#ffe67b", "#30d158", "#ff9f0a"];
  var dots = [];
  for (var index = 0; index < 16; index++) {
    var dot = document.createElement("i");
    dot.style.background = burstColors[index % burstColors.length];
    $("#burst").appendChild(dot);
    dots.push(dot);
  }
  function renderBurst(time) {
    var share = (time - T.goal) / 0.9;
    var out = 1 - Math.pow(1 - clamp(share, 0, 1), 3);
    dots.forEach(function (dot, index) {
      if (share <= 0 || share >= 1) {
        dot.style.opacity = 0;
        return;
      }
      var angle = (index / 16) * Math.PI * 2;
      var reach = 230 * out;
      dot.style.opacity = 1 - share;
      dot.style.transform =
        "translate(" + (Math.cos(angle) * reach).toFixed(1) + "px," + (Math.sin(angle) * reach * 0.55).toFixed(1) + "px) scale(" + (1 - 0.7 * out).toFixed(3) + ")";
    });
  }

  // ---------- One frame ----------

  var mapScene = $("#map-scene");
  function frame(time) {
    var seconds = secondsAt(time);
    var radius = revealAt(time);
    if (radius <= 0) {
      mapScene.style.visibility = "hidden";
    } else {
      mapScene.style.visibility = "inherit"; // the film's own, hidden outside its thirty seconds
      mapScene.style.clipPath = radius >= 2300 ? "none" : "circle(" + radius.toFixed(1) + "px at " + (WRIST.x + stage.extra) + "px " + WRIST.y + "px)";
      outing.render({
        seconds: seconds,
        scale: scaleAt(time),
        overview: overviewAt(time),
        stand: 800,
        time: time,
        finished: finishedAt(time),
      });
    }
    renderWatch(seconds, time);
    renderBurst(time);
  }

  // ---------- The summary's own figures and map ----------

  $("#d-duration").textContent = outing.clock(OUTING);
  $("#d-when").textContent = (english ? "Today" : "Aujourd'hui") + " · " + wall(0, true) + " → " + wall(OUTING, true);
  $("#d-distance").textContent = window.Foulee.dec(outing.total / outing.unit, 2) + " " + unitName;
  $("#d-walk-detail").textContent =
    window.Foulee.dec(outing.walk / outing.unit, 2) + " " + unitName + " · " + pace(WALK_PACE, 1) + "/" + unitName;
  $("#d-run-detail").textContent =
    window.Foulee.dec(outing.run / outing.unit, 2) + " " + unitName + " · " + pace(outing.runSeconds / (outing.run / 1000), 1) + "/" + unitName;
  $("#d-walk-time").textContent = outing.clock(outing.walkSeconds);
  $("#d-run-time").textContent = outing.clock(outing.runSeconds);
  var bars = root.querySelectorAll("#d-timeline i");
  bars[0].style.flex = outing.walkSeconds;
  bars[1].style.flex = outing.runSeconds;
  [3, 13, 23, 33].forEach(function (minute) {
    var label = document.createElement("span");
    label.textContent = wall(minute * 60, false); // the hour alone: four labels share the bar
    label.style.left = ((minute * 60) / OUTING) * 100 + "%";
    $("#d-axis").appendChild(label);
  });
  $("#done-distance").textContent = window.Foulee.dec(outing.total / outing.unit, 1) + " " + unitName;
  $("#done-duration").textContent = english ? "in 38 min." : "en 38 min.";

  // The splits: a kilometre (a mile in the US) a row, its bar as long as its
  // time against the slowest, a capsule a sport inside (WorkoutDetailKilometres).
  (function () {
    var host = $("#d-splits");
    var runPace = outing.runSeconds / (outing.run / 1000);
    var splits = [];
    for (var from = 0; from + outing.unit <= outing.total; from += outing.unit) {
      var to = from + outing.unit;
      var walked = clamp(outing.walk - from, 0, outing.unit);
      splits.push({ walked: walked, ran: outing.unit - walked, seconds: outing.secondsAt(to) - outing.secondsAt(from) });
    }
    var slowest = Math.max.apply(null, splits.map(function (split) { return split.seconds; }));
    function metresText(metres) {
      return english ? Math.round(metres / 0.3048 / 10) * 10 + " ft" : Math.round(metres / 10) * 10 + " m";
    }
    splits.forEach(function (split, index) {
      var row = document.createElement("div");
      row.className = "split num";
      var inside = "";
      if (split.walked > 0) inside += '<i style="flex: ' + split.walked + '; background: var(--walk)"></i>';
      if (split.ran > 0) inside += '<i style="flex: ' + split.ran + '; background: var(--run)"></i>';
      row.innerHTML =
        "<span>" + (index + 1) + '</span><div class="bar"><div style="width: ' + ((split.seconds / slowest) * 100).toFixed(1) + '%">' + inside + "</div></div><span>" + outing.clock(split.seconds) + "</span>";
      host.appendChild(row);
      if (split.walked > 0 && split.ran > 0) {
        var note = document.createElement("div");
        note.className = "astride num";
        note.textContent =
          metresText(split.walked) + " · " + pace(WALK_PACE, 1) + (english ? " walking · " : " marche · ") +
          metresText(split.ran) + " · " + pace(runPace, 1) + (english ? " running" : " course");
        host.appendChild(note);
      }
    });
  })();

  // The heart rate: the walk's plateau, then the climb of the run, each leg
  // on its sport's colour (WorkoutDetailHeartRate), 80 to 170 bpm.
  (function () {
    var NS = "http://www.w3.org/2000/svg";
    var chart = $("#d-heart");
    function add(tag, attributes) {
      var element = document.createElementNS(NS, tag);
      for (var key in attributes) element.setAttribute(key, attributes[key]);
      chart.appendChild(element);
    }
    var turn = (outing.walkSeconds / OUTING) * 364;
    add("rect", { x: 0, y: 0, width: turn - 1, height: 120, rx: 4, fill: "#0097b7", opacity: 0.14 });
    add("rect", { x: turn + 1, y: 0, width: 364 - turn - 1, height: 120, rx: 4, fill: "#d96c00", opacity: 0.14 });
    var points = [];
    for (var step = 0; step <= 60; step++) {
      var seconds = (OUTING * step) / 60;
      var bpm =
        seconds < outing.walkSeconds
          ? 92 + 14 * (1 - Math.exp(-seconds / 150)) + 3 * Math.sin(seconds / 61)
          : 106 + 46 * (1 - Math.exp(-(seconds - outing.walkSeconds) / 260)) + 4 * Math.sin(seconds / 83);
      points.push(((step / 60) * 364).toFixed(1) + "," + (120 - ((bpm - 80) / 90) * 120).toFixed(1));
    }
    add("path", { d: "M" + points.join("L"), fill: "none", stroke: "#c01e43", "stroke-width": 2, "stroke-linejoin": "round", "stroke-linecap": "round" });
  })();

  // The route card: the same map, north at the top as the app shows it, the
  // whole outing inside the card.
  (function () {
    var NS = "http://www.w3.org/2000/svg";
    var host = $("#d-map");
    var card = { width: host.clientWidth, height: host.clientHeight, margin: 26 };
    var heading = english ? 29 : 122;
    var angle = (heading * Math.PI) / 180;
    function turned(point) {
      return { x: point.x * Math.cos(angle) - point.y * Math.sin(angle), y: point.x * Math.sin(angle) + point.y * Math.cos(angle) };
    }
    var probe = document.createElementNS(NS, "path");
    var points = [];
    var legs = route.legs.map(function (leg) {
      probe.setAttribute("d", leg.d);
      var length = probe.getTotalLength();
      for (var step = 0; step <= 60; step++) points.push(turned(probe.getPointAtLength((length * step) / 60)));
      return leg;
    });
    var xs = points.map(function (p) { return p.x; });
    var ys = points.map(function (p) { return p.y; });
    var box = { left: Math.min.apply(null, xs), right: Math.max.apply(null, xs), top: Math.min.apply(null, ys), bottom: Math.max.apply(null, ys) };
    var scale = Math.min((card.width - 2 * card.margin) / (box.right - box.left), (card.height - 2 * card.margin) / (box.bottom - box.top));
    var shift = {
      x: card.width / 2 - ((box.left + box.right) / 2) * scale,
      y: card.height / 2 - ((box.top + box.bottom) / 2) * scale,
    };
    function placed(point) {
      var t = turned(point);
      return { x: shift.x + t.x * scale, y: shift.y + t.y * scale };
    }
    var mini = document.createElement("div");
    mini.className = "mini";
    mini.style.width = route.width + "px";
    mini.style.height = route.height + "px";
    mini.style.transform = "translate(" + shift.x + "px," + shift.y + "px) rotate(" + heading + "deg) scale(" + scale + ")";
    var picture = document.createElement("img");
    picture.src = "assets/maps/" + city + ".svg";
    mini.appendChild(picture);
    host.insertBefore(mini, host.firstChild);

    var svg = document.createElementNS(NS, "svg");
    svg.setAttribute("class", "marks");
    svg.setAttribute("viewBox", "0 0 " + card.width + " " + card.height);
    host.insertBefore(svg, host.querySelector(".credit"));
    function draw(parent, tag, attributes) {
      var element = document.createElementNS(NS, tag);
      for (var key in attributes) element.setAttribute(key, attributes[key]);
      parent.appendChild(element);
      return element;
    }
    var group = draw(svg, "g", { transform: "translate(" + shift.x + "," + shift.y + ") rotate(" + heading + ") scale(" + scale + ")" });
    legs.forEach(function (leg) {
      draw(group, "path", {
        d: leg.d,
        fill: "none",
        stroke: leg.sport === "walking" ? "#0097b7" : "#d96c00",
        "stroke-width": 5 / scale,
        "stroke-linecap": "round",
        "stroke-linejoin": "round",
      });
    });
    var start = placed({ x: route.start[0], y: route.start[1] });
    draw(svg, "circle", { cx: start.x, cy: start.y, r: 7, fill: "#239f42", stroke: "#fff", "stroke-width": 2 });
    outing.marks.forEach(function (mark) {
      var at = placed(mark);
      draw(svg, "circle", { cx: at.x, cy: at.y, r: 9, fill: "rgb(0 0 0 / 0.75)", stroke: "#fff", "stroke-width": 1.5 });
      draw(svg, "text", { x: at.x, y: at.y + 3.6, "text-anchor": "middle", "font-size": 10, "font-weight": 700, fill: "#fff", "font-family": "DM Sans" }).textContent = mark.n;
    });
    probe.setAttribute("d", route.legs[1].d);
    var change = placed(probe.getPointAtLength(0));
    draw(svg, "circle", { cx: change.x, cy: change.y, r: 7.5, fill: "#d96c00", stroke: "#fff", "stroke-width": 1 });
    draw(svg, "use", { href: "#i-run", x: change.x - 4.5, y: change.y - 4.5, width: 9, height: 9, color: "#fff" });
    var finish = placed({ x: route.finish[0], y: route.finish[1] });
    draw(svg, "circle", { cx: finish.x, cy: finish.y, r: 12, fill: "rgb(0 0 0 / 0.75)" });
    draw(svg, "use", { href: "#i-flag", x: finish.x - 6.5, y: finish.y - 6.5, width: 13, height: 13, color: "#fff" });
  })();

  // ---------- The timeline ----------

  var tl = gsap.timeline({ paused: true });

  function caption(id, from, to) {
    var element = $("#caption-" + id);
    tl.set(element, { opacity: 1 }, from);
    tl.fromTo(
      element.querySelectorAll(".eyebrow, .line"),
      { y: 38, opacity: 0 },
      { y: 0, opacity: 1, duration: 0.5, stagger: 0.07, ease: "power3.out" },
      from,
    );
    if (to) tl.to(element, { opacity: 0, y: -18, duration: 0.3, ease: "power2.in" }, to - 0.3);
  }
  // The first caption is there from the first frame: a preview may show it still.
  gsap.set("#caption-start", { opacity: 1 });
  tl.to("#caption-start", { opacity: 0, y: -18, duration: 0.3, ease: "power2.in" }, T.map - 0.4);
  caption("walk", T.walk[0] + 0.2, T.walk[1] - 0.2);
  caption("watch", T.watch + 0.2, T.run[0] - 0.3);
  caption("run", T.run[0] + 0.2, T.goal - 0.1);
  caption("goal", T.goal, T.run[1] + 0.7);
  caption("done", T.stop + 0.1, T.summary + 0.3);
  caption("summary", T.summary + 0.7, null);

  // The start: the home, a press on its button, and the watch takes over.
  gsap.set("#tap", startSpot);
  gsap.set("#wrist", { x: 420, y: 2500, rotation: 14, scale: 0.7, transformOrigin: "50% 50%" });
  gsap.set("#rig-detail", { y: 1750 });
  gsap.set("#live", { y: 720 });
  gsap.set("#osm", { opacity: 0 });
  tl.fromTo("#rig-home", { y: 46, scale: 0.975, transformOrigin: "50% 60%" }, { y: 0, scale: 1, duration: 0.9, ease: "power3.out" }, 0);
  tl.fromTo("#tap", { scale: 0.4, opacity: 0 }, { scale: 1, opacity: 1, duration: 0.16, ease: "power2.out" }, T.tap - 0.12);
  tl.to("#tap", { scale: 1.7, opacity: 0, duration: 0.42, ease: "power1.out" }, T.tap + 0.06);
  tl.to("#start", { scale: 0.96, filter: "brightness(0.94)", duration: 0.1, ease: "power1.out" }, T.tap);
  tl.to("#start", { scale: 1, filter: "brightness(1)", duration: 0.2, ease: "power1.out" }, T.tap + 0.14);
  tl.set("#start-ready", { display: "none" }, T.tap + 0.16);
  tl.set("#start-going", { display: "inline" }, T.tap + 0.16);
  tl.to("#rig-home", { scale: 0.9, y: -24, opacity: 0.38, duration: 0.8, ease: "power2.inOut" }, T.wrist - 0.75);
  tl.to("#wrist", { x: 0, y: WRIST.y - 138, rotation: 0, scale: 1.12, duration: 0.8, ease: "power3.out" }, T.wrist - 0.75);

  // Into the map: the watch comes forward and lets the map through.
  tl.to("#wrist", { scale: 1.7, opacity: 0, duration: 0.6, ease: "power2.in" }, T.map - 0.2);
  tl.set("#rig-home", { opacity: 0 }, T.map + 0.6);
  tl.set("#wrist", { y: 2500, scale: 0.95, opacity: 1 }, T.map + 0.7);
  tl.to("#live", { y: 0, duration: 0.7, ease: "power3.out" }, T.map + 0.3);
  tl.to("#osm", { opacity: 1, duration: 0.4 }, T.map + 0.6);

  // The change of sport, on the wrist.
  tl.to("#veil-watch", { opacity: 0.42, duration: 0.5, ease: "power1.out" }, T.watch);
  tl.to("#wrist", { y: 690, duration: 0.75, ease: "back.out(1.15)" }, T.watch);
  tl.to("#wrist", { y: 2500, duration: 0.65, ease: "power2.in" }, T.run[0] - 0.7);
  tl.to("#veil-watch", { opacity: 0, duration: 0.5, ease: "power1.in" }, T.run[0] - 0.6);

  // The goal reached, then the end of the outing: the figures leave the map.
  tl.fromTo("#goal", { scale: 1 }, { scale: 1.16, duration: 0.16, yoyo: true, repeat: 1, ease: "power2.out" }, T.goal);
  tl.to("#live", { y: 720, duration: 0.6, ease: "power2.in" }, T.run[1] + 0.5);
  tl.to("#osm", { y: 588, duration: 0.6, ease: "power2.in" }, T.run[1] + 0.5);

  // The summary rises over the map.
  tl.to("#veil-summary", { opacity: 0.9, duration: 0.8, ease: "power1.inOut" }, T.summary - 0.2);
  tl.to("#rig-detail", { y: 0, duration: 0.95, ease: "expo.out" }, T.summary);
  tl.to("#detail-column", { y: detailScroll, duration: 1.0, ease: "power2.inOut" }, T.scroll);
  tl.from("#d-timeline i", { scaleX: 0, transformOrigin: "0 50%", duration: 0.5, stagger: 0.22, ease: "power2.out" }, T.summary + 1.0);
  tl.from("#d-splits .bar > div", { scaleX: 0, transformOrigin: "0 50%", duration: 0.5, stagger: 0.1, ease: "power2.out" }, T.scroll + 0.5);

  // The film's time, last: it carries every computed picture.
  var film = {};
  var now = 0;
  Object.defineProperty(film, "time", {
    get: function () {
      return now;
    },
    set: function (value) {
      now = value;
      frame(value);
    },
  });
  tl.to(film, { time: T.duration, duration: T.duration, ease: "none" }, 0);
  frame(0);

  window.FouleeFilms = window.FouleeFilms || {};
  window.FouleeFilms.bouge = tl;
})();
