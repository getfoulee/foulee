#!/usr/bin/env python3
"""Draws a film's map and its route from the OpenStreetMap cache.

    tools/build_map.py paris
    tools/build_map.py newyork

Reads cache/<city>.json (see fetch_map.py) and writes, in assets/maps/:

  <city>.svg         the map: ground, green areas, water, buildings, streets,
                     paths and a few names, in the film's colours. One unit
                     is one metre on the ground.
  <city>.route.js    the outing: a walk through town, then a run in the
                     woods. Each leg follows real streets and paths, found on
                     OpenStreetMap's own network between the waypoints below.
                     It is a script that sets `window.FouleeRoutes.<city>`, so
                     a scene reads it with no request.

Needs shapely. Data © OpenStreetMap contributors, ODbL.
"""
import heapq
import json
import math
import pathlib
import sys

from shapely import affinity
from shapely.geometry import LineString, MultiLineString, MultiPolygon, Polygon, box
from shapely.ops import linemerge, polygonize, unary_union

ROOT = pathlib.Path(__file__).resolve().parent.parent

# Each map: the heading at the top of the picture (0 is north) and the outing.
# The pictures are turned so that the outing climbs a portrait frame: Paris
# looks down avenue Daumesnil towards the wood, New York up Manhattan's grid.
# The frame itself is fitted around the route (see `fitted`).
#
# `walk` follows the streets of `walk_on` between its points; `run` goes on
# from there to the named loop, `turns` times round it, then through `exit`.
CITIES = {
    "paris": {
        "heading": 122,
        "walk_on": ["Avenue Daumesnil"],
        "walk": [(48.84300, 2.38830), (48.83515, 2.40605)],
        "run": {
            "loop": "Route de la Ceinture du Lac Daumesnil",
            "loop_center": (48.8316, 2.4135),
            "clockwise": False,
            "turns": 1.0,
            "exit": [],
        },
        "areas": [("Bois de Vincennes", (48.8258, 2.4212), "park"), ("Lac Daumesnil", (48.8313, 2.4150), "water")],
        "streets": ["Avenue Daumesnil", "Boulevard Poniatowski", "Boulevard Soult", "Rue de Charenton", "Avenue de Gravelle", "Boulevard de Reuilly", "Rue de Picpus"],
    },
    "newyork": {
        "heading": 29,
        "walk_on": ["Broadway", "West 90th Street"],
        "walk": [(40.78430, -73.97940), (40.79070, -73.97440), (40.78800, -73.96760)],
        "run": {
            "loop": "Stephanie and Fred Shuman Reservoir Running Track",
            "loop_center": (40.7856, -73.9627),
            "clockwise": False,
            "turns": 0.97,
            "exit": [],
        },
        "areas": [("Central Park", (40.7812, -73.9665), "park"), ("Reservoir", (40.7856, -73.9627), "water"), ("North Woods", (40.7972, -73.9578), "park")],
        "streets": ["Broadway", "Amsterdam Avenue", "Columbus Avenue", "Central Park West", "West 86th Street", "West 90th Street", "5th Avenue", "West End Avenue", "West 96th Street"],
    },
}

# The film's frame, 886 x 1920, and the room the route takes in it: the
# captions and the figures cover the top and the bottom of the map.
ASPECT = 886 / 1920
ROUTE_HEIGHT = 0.6
ROUTE_WIDTH = 0.82

# Street widths on the ground, in metres, wider than life as maps draw them.
ROADS = {
    "motorway": 24, "trunk": 24, "motorway_link": 12, "trunk_link": 12,
    "primary": 20, "secondary": 17, "tertiary": 14, "primary_link": 10, "secondary_link": 10,
    "residential": 11, "unclassified": 11, "living_street": 10, "pedestrian": 9, "service": 5,
}
MAJOR = {"primary", "secondary", "tertiary", "primary_link", "secondary_link"}
FAST = {"motorway", "trunk", "motorway_link", "trunk_link"}
PATHS = {"footway", "path", "steps", "cycleway", "track", "bridleway"}

COLORS = {
    "land": "#f3eee4",
    "building": "#e4dccf",
    "building_edge": "#d6cdbd",
    "park": "#d2e7c1",
    "wood": "#b9dbaa",
    "pitch": "#c4e0b4",
    "sand": "#ece3c6",
    "water": "#a6d3ec",
    "road": "#ffffff",
    "casing": "#d9d1c3",
    "fast": "#fbe3a0",
    "fast_casing": "#e6c878",
    "path": "#fbf8f1",
    "rail": "#c5bdb0",
    "label": "#6f6577",
    "label_green": "#4d7a45",
    "label_water": "#3f7ea3",
}


class Frame:
    """Latitude and longitude to the picture's metres, turned to the heading."""

    def __init__(self, center, size, heading):
        self.lat0, self.lon0 = center
        self.width, self.height = size
        self.heading = heading
        angle = math.radians(heading)
        self.cos, self.sin = math.cos(angle), math.sin(angle)
        self.box = box(0, 0, self.width, self.height)

    def xy(self, lat, lon):
        east = (lon - self.lon0) * 111320 * math.cos(math.radians(self.lat0))
        north = (lat - self.lat0) * 110540
        # Heading at the top: turn the ground by -heading.
        x = east * self.cos - north * self.sin
        y = east * self.sin + north * self.cos
        return (self.width / 2 + x, self.height / 2 - y)

    def latlon(self, x, y):
        x, y = x - self.width / 2, self.height / 2 - y
        east = x * self.cos + y * self.sin
        north = -x * self.sin + y * self.cos
        return (self.lat0 + north / 110540, self.lon0 + east / (111320 * math.cos(math.radians(self.lat0))))

    def line(self, geometry):
        return [self.xy(p["lat"], p["lon"]) for p in geometry]

    def fitted(self, bounds):
        """The frame of the film's shape in which a route of these bounds takes
        its room, centred on it."""
        left, top, right, bottom = bounds
        height = max((bottom - top) / ROUTE_HEIGHT, (right - left) / ROUTE_WIDTH / ASPECT)
        height = math.ceil(height / 10) * 10
        width = round(height * ASPECT)
        center = self.latlon((left + right) / 2, (top + bottom) / 2)
        return Frame(center, (width, height), self.heading)

    def corners(self):
        """South, west, north, east of the ground the picture covers."""
        points = [self.latlon(x, y) for x in (0, self.width) for y in (0, self.height)]
        lats, lons = [p[0] for p in points], [p[1] for p in points]
        return min(lats), min(lons), max(lats), max(lons)


def polygons_of(element, frame):
    """The polygons of a closed way or of a multipolygon relation."""
    if element["type"] == "way":
        points = frame.line(element["geometry"])
        if len(points) >= 4 and points[0] == points[-1]:
            return [Polygon(points)]
        return []
    outers, inners = [], []
    for member in element["members"]:
        points = frame.line(member["geometry"])
        if len(points) >= 2:
            (inners if member["role"] == "inner" else outers).append(LineString(points))
    shells = list(polygonize(linemerge(outers))) if outers else []
    holes = list(polygonize(linemerge(inners))) if inners else []
    if not shells:
        return []
    area = unary_union(shells)
    if holes:
        area = area.difference(unary_union(holes))
    return [area]


def path_data(geometry, digits=1):
    """SVG path data of a shapely polygon, line or collection."""
    parts = []

    def ring(coords, close):
        text = "M" + "L".join(f"{x:.{digits}f},{y:.{digits}f}" for x, y in coords)
        parts.append(text + ("Z" if close else ""))

    def walk(geom):
        if geom.is_empty:
            return
        if isinstance(geom, Polygon):
            ring(geom.exterior.coords[:-1], True)
            for interior in geom.interiors:
                ring(interior.coords[:-1], True)
        elif isinstance(geom, LineString):
            ring(geom.coords, False)
        elif hasattr(geom, "geoms"):
            for part in geom.geoms:
                walk(part)

    walk(geometry)
    return "".join(parts)


def clipped(shapes, frame, simplify=0.4):
    if not shapes:
        return None
    merged = unary_union([shape if shape.is_valid else shape.buffer(0) for shape in shapes])
    merged = merged.intersection(frame.box.buffer(40))
    return merged.simplify(simplify) if simplify else merged


# ---------- The route ----------


def distance(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


class Network:
    """The streets and paths someone on foot may take, as a graph in metres."""

    def __init__(self, elements, frame):
        self.edges = {}
        self.kind = {}
        self.named = {}
        for element in elements:
            tags = element["tags"]
            highway = tags.get("highway")
            if element["type"] != "way" or highway is None:
                continue
            if highway in FAST or highway in {"construction", "proposed", "corridor", "elevator", "platform"}:
                continue
            if tags.get("access") in {"private", "no"} or tags.get("foot") == "no" or tags.get("tunnel") == "yes":
                continue
            if tags.get("footway") in {"sidewalk", "crossing"}:
                continue
            street = highway not in PATHS
            points = [(round(x, 2), round(y, 2)) for x, y in frame.line(element["geometry"])]
            for a, b in zip(points, points[1:]):
                if a == b:
                    continue
                length = distance(a, b)
                self.edges.setdefault(a, []).append((b, length))
                self.edges.setdefault(b, []).append((a, length))
                self.kind[a] = self.kind.get(a, False) or street
                self.kind[b] = self.kind.get(b, False) or street
            if "name" in tags:
                self.named.setdefault(tags["name"], []).extend(points)

        self.keep_largest()

    def keep_largest(self):
        """Drops what cannot be reached from the main network: a courtyard, a
        path behind a gate. A waypoint then always snaps to a node with a way out."""
        seen, best = set(), []
        for node in self.edges:
            if node in seen:
                continue
            group, stack = [node], [node]
            seen.add(node)
            while stack:
                for neighbour, _ in self.edges[stack.pop()]:
                    if neighbour not in seen:
                        seen.add(neighbour)
                        group.append(neighbour)
                        stack.append(neighbour)
            if len(group) > len(best):
                best = group
        keep = set(best)
        self.edges = {node: edges for node, edges in self.edges.items() if node in keep}
        self.kind = {node: street for node, street in self.kind.items() if node in keep}
        self.named = {name: [node for node in nodes if node in keep] for name, nodes in self.named.items()}

    def loop(self, name):
        """The nodes of a named way that lie on its ring: a stub of the same
        name (a gatehouse, a landing) is cut back until every node has two
        neighbours of that name."""
        ring = set(self.named[name])
        while True:
            stubs = {node for node in ring if sum(1 for neighbour, _ in self.edges[node] if neighbour in ring) < 2}
            if not stubs:
                break
            ring -= stubs
        # A loop that changes name on the way closes on other ways: keep it whole.
        return list(ring) if ring else list(self.named[name])

    def nearest(self, point, among=None):
        nodes = among if among is not None else self.edges.keys()
        return min(nodes, key=lambda node: distance(node, point))

    def shortest(self, start, goal):
        best = {start: 0.0}
        previous = {}
        queue = [(0.0, start)]
        while queue:
            cost, node = heapq.heappop(queue)
            if node == goal:
                break
            if cost > best.get(node, math.inf):
                continue
            for neighbour, length in self.edges[node]:
                total = cost + length
                if total < best.get(neighbour, math.inf):
                    best[neighbour] = total
                    previous[neighbour] = node
                    heapq.heappush(queue, (total, neighbour))
        if goal not in previous and goal != start:
            raise SystemExit(f"no way from {start} to {goal}")
        path = [goal]
        while path[-1] != start:
            path.append(previous[path[-1]])
        return path[::-1]

    def through(self, nodes):
        path = [nodes[0]]
        for a, b in zip(nodes, nodes[1:]):
            path.extend(self.shortest(a, b)[1:])
        return path


def smooth(points, rounds=2):
    """Chaikin's corner cutting: a walker rounds a corner, a graph does not."""
    for _ in range(rounds):
        out = [points[0]]
        for a, b in zip(points, points[1:]):
            out.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
            out.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
        out.append(points[-1])
        points = out
    return points


def resample(points, step=4.0):
    line = LineString(points)
    count = max(2, int(line.length / step))
    return [line.interpolate(i / count, normalized=True).coords[0] for i in range(count + 1)]


def without_spurs(path):
    """Drops every there-and-back: a waypoint off the line must not leave a stub."""
    out = []
    for node in path:
        if len(out) >= 2 and out[-2] == node:
            out.pop()
        elif not out or out[-1] != node:
            out.append(node)
    return out


def without_hooks(points, reach=220.0, close=18.0):
    """Cuts a short there-and-back that survived as a hook: where the line
    comes back within `close` metres of itself in under `reach` metres."""
    out = []
    index = 0
    while index < len(points):
        out.append(points[index])
        travelled = 0.0
        back = None
        for ahead in range(index + 1, len(points)):
            travelled += distance(points[ahead - 1], points[ahead])
            if travelled > reach:
                break
            if travelled > 3 * close and distance(points[index], points[ahead]) < close:
                back = ahead
        index = back if back is not None else index + 1
    return out


def build_route(city, network, frame):
    # The walk keeps to the streets it names: a waypoint never snaps to a side street.
    streets = [node for name in city["walk_on"] for node in network.named[name] if network.kind.get(node)]
    walk_nodes = [network.nearest(frame.xy(*point), streets) for point in city["walk"]]
    walk = without_spurs(network.through(walk_nodes))

    run = city["run"]
    ring = network.loop(run["loop"])
    cx, cy = frame.xy(*run["loop_center"])
    first = network.nearest(walk[-1], ring)
    start_angle = math.atan2(first[1] - cy, first[0] - cx)
    # A positive step of the angle turns the same way on the ground whatever
    # the heading; with y growing downward it is clockwise in the picture.
    direction = 1 if run["clockwise"] else -1
    steps = max(4, int(round(16 * run["turns"])))
    stops = []
    for index in range(steps + 1):
        angle = start_angle + direction * 2 * math.pi * run["turns"] * index / steps
        stops.append(min(ring, key=lambda node: angular(node, cx, cy, angle)))
    exits = [network.nearest(frame.xy(*point)) for point in run["exit"]]
    run_path = without_spurs(network.through([walk[-1]] + stops + exits))

    legs = []
    for sport, path in (("walking", walk), ("running", run_path)):
        points = resample(without_hooks(resample(smooth(path))))
        legs.append({"sport": sport, "points": points, "length": LineString(points).length})

    # The films write the walk to two decimals, in kilometres or in miles. A
    # length that falls on the half (1.585 km) reads 1,58 here and 1,59 there:
    # the change of sport moves a few metres on until it reads the same everywhere.
    def on_the_half(length):
        return any(abs((length / unit * 100) % 1 - 0.5) < 0.12 for unit in (1000.0, 1609.344))

    walked, ran = legs
    while on_the_half(walked["length"]) and len(ran["points"]) > 2:
        walked["points"].append(ran["points"][1])
        ran["points"] = ran["points"][1:]
        for leg in legs:
            leg["length"] = LineString(leg["points"]).length
    return legs


def angular(node, cx, cy, angle):
    difference = math.atan2(node[1] - cy, node[0] - cx) - angle
    return abs((difference + math.pi) % (2 * math.pi) - math.pi)


def route_document(name, city, legs, frame):
    total = 0.0
    out_legs = []
    for leg in legs:
        points = leg["points"]
        d = "M" + "L".join(f"{x:.1f},{y:.1f}" for x, y in points)
        out_legs.append({"sport": leg["sport"], "d": d, "length": round(leg["length"], 1), "from": round(total, 1)})
        total += leg["length"]

    everything = [point for leg in legs for point in leg["points"]]
    line = LineString(everything)

    def marks(unit):
        result = []
        index = 1
        while index * unit < line.length:
            x, y = line.interpolate(index * unit).coords[0]
            result.append({"n": index, "x": round(x, 1), "y": round(y, 1), "at": round(index * unit, 1)})
            index += 1
        return result

    bounds = line.bounds
    document = {
        "width": frame.width,
        "height": frame.height,
        "length": round(line.length, 1),
        "legs": out_legs,
        "kilometres": marks(1000.0),
        "miles": marks(1609.344),
        "start": [round(v, 1) for v in everything[0]],
        "finish": [round(v, 1) for v in everything[-1]],
        "bounds": [round(v, 1) for v in bounds],
        "areas": [
            {"text": text, "kind": kind, "x": round(frame.xy(*at)[0], 1), "y": round(frame.xy(*at)[1], 1)}
            for text, at, kind in city["areas"]
        ],
    }
    return f"window.FouleeRoutes = window.FouleeRoutes || {{}};\nwindow.FouleeRoutes.{name} = {json.dumps(document, separators=(',', ':'))};\n"


# ---------- The picture ----------


def street_label(name, lines, frame):
    """A name along the longest straight run of a street inside the frame."""
    merged = linemerge([line for line in lines if line.length > 0])
    parts = list(merged.geoms) if hasattr(merged, "geoms") else [merged]
    inside = [part.intersection(frame.box.buffer(-60)) for part in parts]
    pieces = []
    for piece in inside:
        pieces.extend(piece.geoms if hasattr(piece, "geoms") else [piece])
    pieces = [piece for piece in pieces if isinstance(piece, LineString) and piece.length > 0]
    if not pieces:
        return None
    best = max(pieces, key=lambda piece: piece.length)
    if best.length < len(name) * 13:
        return None
    middle = best.length / 2
    span = min(best.length / 2 - 4, len(name) * 9)
    a, b = best.interpolate(middle - span).coords[0], best.interpolate(middle + span).coords[0]
    if a[0] > b[0]:
        a, b = b, a
    return a, b


def build_svg(name, city, elements, frame):
    layers = {key: [] for key in ("park", "wood", "pitch", "sand", "water", "building")}
    roads = {}
    paths, rails, streams = [], [], []
    names = {}
    for element in elements:
        tags = element["tags"]
        highway = tags.get("highway")
        if highway and element["type"] == "way":
            if tags.get("tunnel") == "yes" or tags.get("area") == "yes":
                if tags.get("area") == "yes" and highway == "pedestrian":
                    layers.setdefault("plaza", []).extend(polygons_of(element, frame))
                continue
            line = LineString(frame.line(element["geometry"])) if len(element["geometry"]) > 1 else None
            if line is None:
                continue
            if highway in ROADS:
                roads.setdefault(highway, []).append(line)
                if tags.get("name") in city["streets"]:
                    names.setdefault(tags["name"], []).append(line)
            elif highway in PATHS and tags.get("footway") not in {"sidewalk", "crossing"}:
                paths.append(line)
            continue
        if tags.get("railway") in {"rail", "tram"} and element["type"] == "way" and tags.get("tunnel") != "yes":
            if len(element["geometry"]) > 1:
                rails.append(LineString(frame.line(element["geometry"])))
            continue
        if "waterway" in tags and element["type"] == "way" and tags["waterway"] in {"stream", "river", "canal"}:
            if len(element["geometry"]) > 1 and tags.get("tunnel") != "yes":
                streams.append(LineString(frame.line(element["geometry"])))
            continue
        shapes = polygons_of(element, frame)
        if not shapes:
            continue
        if "building" in tags:
            layers["building"].extend(shapes)
        elif tags.get("natural") == "water":
            layers["water"].extend(shapes)
        elif tags.get("natural") in {"wood", "scrub"} or tags.get("landuse") == "forest":
            layers["wood"].extend(shapes)
        elif tags.get("leisure") in {"pitch", "track"}:
            layers["pitch"].extend(shapes)
        elif tags.get("natural") in {"sand", "beach"}:
            layers["sand"].extend(shapes)
        elif tags.get("landuse") == "railway":
            continue
        else:
            layers["park"].extend(shapes)

    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {frame.width} {frame.height}" width="{frame.width}" height="{frame.height}">',
        f"<!-- {name}: map data © OpenStreetMap contributors, ODbL. Drawn by tools/build_map.py. -->",
        f'<rect width="{frame.width}" height="{frame.height}" fill="{COLORS["land"]}"/>',
    ]

    def fill(key, color, extra=""):
        shape = clipped(layers.get(key, []), frame)
        if shape is not None and not shape.is_empty:
            out.append(f'<path fill="{color}" fill-rule="evenodd" {extra}d="{path_data(shape)}"/>')

    def stroke(lines, color, width, extra=""):
        if not lines:
            return
        shape = MultiLineString(lines).intersection(frame.box.buffer(40)).simplify(0.3)
        if not shape.is_empty:
            out.append(
                f'<path fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round" {extra}d="{path_data(shape)}"/>'
            )

    fill("park", COLORS["park"])
    fill("wood", COLORS["wood"])
    fill("sand", COLORS["sand"])
    fill("pitch", COLORS["pitch"])
    fill("water", COLORS["water"])
    stroke(streams, COLORS["water"], 3)
    fill("plaza", "#ece6da")
    fill("building", COLORS["building"], f'stroke="{COLORS["building_edge"]}" stroke-width="0.6" ')
    stroke(rails, COLORS["rail"], 2.2, 'stroke-dasharray="9 6" ')
    stroke(paths, COLORS["path"], 3.2)

    order = sorted(roads, key=lambda kind: ROADS[kind])
    plain = [kind for kind in order if kind not in FAST]
    for kind in plain:
        stroke(roads[kind], COLORS["casing"], ROADS[kind] + 3)
    for kind in plain:
        stroke(roads[kind], COLORS["road"], ROADS[kind])
    for kind in order:
        if kind in FAST:
            stroke(roads[kind], COLORS["fast_casing"], ROADS[kind] + 3)
    for kind in order:
        if kind in FAST:
            stroke(roads[kind], COLORS["fast"], ROADS[kind])

    # Names: a few streets along their line. The park and the water are named
    # by the scenes, upright, from the route's `areas`.
    out.append('<g font-family="DM Sans, sans-serif" text-anchor="middle">')
    for index, (street, lines) in enumerate(sorted(names.items())):
        placed = street_label(street, lines, frame)
        if placed is None:
            continue
        (ax, ay), (bx, by) = placed
        out.append(f'<path id="{name}-street-{index}" fill="none" d="M{ax:.1f},{ay:.1f}L{bx:.1f},{by:.1f}"/>')
        out.append(
            f'<text font-size="15" font-weight="700" fill="{COLORS["label"]}" stroke="{COLORS["road"]}" stroke-width="4" paint-order="stroke" dy="5">'
            f'<textPath href="#{name}-street-{index}" startOffset="50%">{street}</textPath></text>'
        )
    out.append("</g></svg>")
    return "\n".join(out)


def main():
    name = sys.argv[1]
    city = CITIES[name]
    cache = json.loads((ROOT / "cache" / f"{name}.json").read_text())
    elements = cache["elements"]
    south, west, north, east = cache["bbox"]
    out = ROOT / "assets" / "maps"
    out.mkdir(parents=True, exist_ok=True)

    # The route first, in a frame of any size, then the frame around the route.
    rough = Frame(((south + north) / 2, (west + east) / 2), (6000, 6000), city["heading"])
    legs = build_route(city, Network(elements, rough), rough)
    frame = rough.fitted(LineString([p for leg in legs for p in leg["points"]]).bounds)
    legs = build_route(city, Network(elements, frame), frame)

    s, w, n, e = frame.corners()
    print(f"frame {frame.width} x {frame.height} m, covers {s:.4f},{w:.4f},{n:.4f},{e:.4f}")
    if s < south or w < west or n > north or e > east:
        print("  the cache is smaller than the frame: widen the city in fetch_map.py", file=sys.stderr)

    (out / f"{name}.route.js").write_text(route_document(name, city, legs, frame))
    for leg in legs:
        print(f"{leg['sport']}: {leg['length'] / 1000:.2f} km, {leg['length'] / 1609.344:.2f} mi")

    svg = build_svg(name, city, elements, frame)
    (out / f"{name}.svg").write_text(svg)
    print(out / f"{name}.svg", f"{len(svg) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
