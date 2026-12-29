// The outing on its map, for the film « Bouge »: the map and its camera, the
// route as it is travelled, the markers the app puts on it, and the figures
// of the outing in progress.
//
//   var outing = FouleeOuting.create({ root, city, miles, paces });
//   outing.render({ seconds, scale, overview });   // every frame, from the timeline
//
// Everything on screen is a function of what `render` is given: no clock, no
// state kept from one frame to the next, so a frame is the same however the
// timeline reaches it.
(function () {
  var NS = "http://www.w3.org/2000/svg";
  // The map fills the frame: the stage, and what a wider frame shows beside
  // it. create() reads the real size, once assets/setup.js has measured it.
  var FRAME = { width: 886, height: 1920 };
  var COLORS = { walking: "#0097b7", running: "#d96c00" };
  // The app's sizes are points; the frame shows a point as two pixels.
  var PT = 2;

  function node(parent, tag, attributes) {
    var element = document.createElementNS(NS, tag);
    for (var key in attributes) element.setAttribute(key, attributes[key]);
    parent.appendChild(element);
    return element;
  }
  function clamp(value, low, high) {
    return Math.min(high, Math.max(low, value));
  }
  // A marker's entrance: it grows past its size and settles, over `span` metres.
  function pop(metresPast, span) {
    if (metresPast <= 0) return 0;
    var u = clamp(metresPast / span, 0, 1);
    var back = 2.2;
    var v = u - 1;
    return 1 + (back + 1) * v * v * v + back * v * v;
  }

  function create(options) {
    var route = window.FouleeRoutes[options.city];
    var walk = route.legs[0];
    var run = route.legs[1];
    var total = walk.length + run.length;
    var paces = options.paces; // seconds per kilometre: { walking, running }
    var walkSeconds = (walk.length / 1000) * paces.walking;
    var runSeconds = (run.length / 1000) * paces.running;
    var unit = options.miles ? 1609.344 : 1000;
    var marks = options.miles ? route.miles : route.kilometres;

    FRAME = { width: window.FouleeStage.width, height: window.FouleeStage.height };

    // The map: its picture, one unit a metre, under the camera's transform.
    var world = options.root.querySelector("#world");
    world.style.width = route.width + "px";
    world.style.height = route.height + "px";
    var picture = document.createElement("img");
    picture.src = options.mapSrc;
    world.appendChild(picture);

    // The route and its markers, in the frame's own pixels.
    var svg = node(options.root.querySelector("#route"), "svg", {
      viewBox: "0 0 " + FRAME.width + " " + FRAME.height,
      width: FRAME.width,
      height: FRAME.height,
    });
    var lines = node(svg, "g", {});
    var legs = [walk, run].map(function (data) {
      var common = { d: data.d, fill: "none", "stroke-linecap": "round", "stroke-linejoin": "round", pathLength: 1 };
      return {
        length: data.length,
        from: data.from,
        casing: node(lines, "path", Object.assign({ stroke: "#fff" }, common)),
        line: node(lines, "path", Object.assign({ stroke: COLORS[data.sport] }, common)),
      };
    });
    legs.forEach(function (leg) {
      leg.drawn = leg.line.getTotalLength();
    });

    function at(metres) {
      var leg = metres <= walk.length ? legs[0] : legs[1];
      var share = clamp((metres - leg.from) / leg.length, 0, 1);
      return leg.line.getPointAtLength(leg.drawn * share);
    }

    var start = node(svg, "circle", { r: 7 * PT, fill: "#239f42", stroke: "#fff", "stroke-width": 2 * PT });
    var pastilles = marks.map(function (mark) {
      var group = node(svg, "g", {});
      node(group, "circle", { r: 9 * PT, fill: "rgb(0 0 0 / 0.75)", stroke: "#fff", "stroke-width": 1.5 * PT });
      var text = node(group, "text", {
        y: 3.6 * PT,
        "text-anchor": "middle",
        "font-size": 10 * PT,
        "font-weight": 700,
        fill: "#fff",
        "font-family": "DM Sans",
        // A pastille passes under the figures and the summary: meant, for the layout check.
        "data-layout-allow-occlusion": "",
      });
      text.textContent = mark.n;
      return { group: group, mark: mark };
    });
    var change = node(svg, "g", {});
    node(change, "circle", { r: 8.5 * PT, fill: COLORS.running, stroke: "#fff", "stroke-width": 1.5 * PT });
    node(change, "use", { href: "#i-run", x: -5 * PT, y: -5 * PT, width: 10 * PT, height: 10 * PT, color: "#fff" });
    var finish = node(svg, "g", {});
    node(finish, "circle", { r: 12 * PT, fill: "rgb(0 0 0 / 0.75)" });
    node(finish, "use", { href: "#i-flag", x: -6.5 * PT, y: -6.5 * PT, width: 13 * PT, height: 13 * PT, color: "#fff" });
    var halo = node(svg, "circle", { fill: "rgb(197 175 255 / 0.3)" });
    var runner = node(svg, "circle", { r: 9 * PT, fill: "#c5afff", stroke: "#fff", "stroke-width": 3 * PT });

    // The park and the water, named upright whatever the map's heading.
    var names = route.areas.map(function (area) {
      var label = document.createElement("div");
      label.className = "area " + area.kind;
      label.textContent = area.text;
      label.setAttribute("data-layout-allow-occlusion", "");
      options.root.querySelector("#names").appendChild(label);
      return { label: label, area: area };
    });

    var live = options.root.querySelector(".live");
    var parts = {
      sport: live.querySelector(".sport"),
      sportName: live.querySelector(".sport span"),
      sportIcon: live.querySelector(".sport use"),
      clock: live.querySelector("#clock"),
      pace: live.querySelector("#pace"),
      distance: live.querySelector("#distance"),
      goal: live.querySelector("#goal"),
    };
    var english = !!options.english;

    /** Metres done at an outing time: the walk at its pace, then the run at its own. */
    function metresAt(seconds) {
      if (seconds <= walkSeconds) return (seconds / paces.walking) * 1000;
      return Math.min(total, walk.length + ((seconds - walkSeconds) / paces.running) * 1000);
    }
    /** The outing time at which a distance is reached. */
    function secondsAt(metres) {
      if (metres <= walk.length) return (metres / 1000) * paces.walking;
      return walkSeconds + ((metres - walk.length) / 1000) * paces.running;
    }
    function clock(seconds) {
      var whole = Math.floor(seconds + 1e-6);
      return String(Math.floor(whole / 60)).padStart(2, "0") + ":" + String(whole % 60).padStart(2, "0");
    }
    function paceFigure(secondsPerUnit) {
      var whole = Math.round(secondsPerUnit);
      return Math.floor(whole / 60) + "'" + String(whole % 60).padStart(2, "0") + '"';
    }
    /** The live pace: it breathes a little, in the steps the app rounds it to. */
    function livePace(seconds, running) {
      var base = running ? paces.running : paces.walking;
      var step = running ? 5 : 10;
      var perKm = Math.round((base + (running ? 7 : 12) * Math.sin(seconds / 47)) / step) * step;
      return paceFigure((perKm * unit) / 1000);
    }

    function render(view) {
      var seconds = view.seconds;
      var metres = metresAt(seconds);
      var running = metres > walk.length + 0.5 || view.running === true;
      var here = at(metres);

      // The camera looks at the walker, or, as `overview` grows, at the whole map.
      var scale = Math.max(view.scale, FRAME.width / route.width, FRAME.height / route.height);
      var aimX = here.x + (route.width / 2 - here.x) * view.overview;
      var aimY = here.y + (route.height / 2 - here.y) * view.overview;
      var standY = view.stand + (FRAME.height / 2 - view.stand) * view.overview;
      var shiftX = clamp(FRAME.width / 2 - aimX * scale, FRAME.width - route.width * scale, 0);
      var shiftY = clamp(standY - aimY * scale, FRAME.height - route.height * scale, 0);
      var transform = "translate(" + shiftX.toFixed(2) + "px," + shiftY.toFixed(2) + "px) scale(" + scale.toFixed(5) + ")";
      world.style.transform = transform;
      lines.setAttribute("transform", "translate(" + shiftX.toFixed(2) + "," + shiftY.toFixed(2) + ") scale(" + scale.toFixed(5) + ")");
      function place(element, point, size) {
        var x = shiftX + point.x * scale;
        var y = shiftY + point.y * scale;
        element.setAttribute("transform", "translate(" + x.toFixed(2) + "," + y.toFixed(2) + ") scale(" + size.toFixed(4) + ")");
        element.style.display = size > 0.001 ? "" : "none";
      }

      // The line travelled so far: 5 points wide in its sport's colour, on white.
      legs.forEach(function (leg) {
        var share = clamp((metres - leg.from) / leg.length, 0, 1);
        [leg.casing, leg.line].forEach(function (path, index) {
          path.setAttribute("stroke-width", ((index ? 5 : 8) * PT) / scale);
          path.setAttribute("stroke-dasharray", share.toFixed(5) + " 1");
          path.style.display = share > 0 ? "" : "none";
        });
      });

      place(start, { x: route.start[0], y: route.start[1] }, view.started === false ? 0 : 1);
      pastilles.forEach(function (pastille) {
        place(pastille.group, pastille.mark, pop(metres - pastille.mark.at, 70));
      });
      place(change, at(walk.length), running ? pop(Math.max(metres - walk.length, 0) + 30 * (view.changed || 0), 30) : 0);
      place(finish, at(total), pop(metres - (total - 1), 1) * (view.finished || 0));
      place(runner, here, 1 - (view.finished || 0));
      halo.setAttribute("r", (18 + 8 * Math.sin(view.time * Math.PI * 2)) * PT);
      place(halo, here, 1 - (view.finished || 0));

      names.forEach(function (name) {
        var y = shiftY + name.area.y * scale;
        name.label.style.left = shiftX + name.area.x * scale + "px";
        name.label.style.top = y + "px";
        // Under the caption a name would fight the title: it gives way.
        name.label.style.opacity = clamp((y - 400) / 80, 0, 1);
      });

      // The figures, as the app's live screen writes them.
      var sportColor = running ? "#ff9f0a" : "#64d2ff";
      parts.sport.style.color = sportColor;
      parts.sportName.textContent = running ? (english ? "Run" : "Course") : english ? "Walk" : "Marche";
      parts.sportIcon.setAttribute("href", running ? "#i-run" : "#i-walk");
      parts.clock.textContent = clock(seconds);
      parts.pace.textContent = seconds < 20 ? "—" : livePace(seconds, running);
      parts.distance.textContent = window.Foulee.dec(metres / unit, 2);
      var left = options.goalMinutes - options.minutesBefore - Math.floor(seconds / 60);
      if (left > 0) {
        parts.goal.className = "goal";
        parts.goal.textContent = english ? left + " min to your goal" : left + " min avant ton objectif";
      } else if (parts.goal.className !== "goal reached") {
        parts.goal.className = "goal reached";
        parts.goal.innerHTML = '<svg><use href="#i-check" /></svg><span>' + (english ? "Goal reached" : "Objectif atteint") + "</span>";
      }
    }

    return {
      render: render,
      metresAt: metresAt,
      secondsAt: secondsAt,
      clock: clock,
      paceFigure: paceFigure,
      walk: walk.length,
      run: run.length,
      total: total,
      walkSeconds: walkSeconds,
      runSeconds: runSeconds,
      seconds: walkSeconds + runSeconds,
      marks: marks,
      unit: unit,
      route: route,
    };
  }

  window.FouleeOuting = { create: create };
})();
