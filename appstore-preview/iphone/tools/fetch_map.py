#!/usr/bin/env python3
"""Downloads the OpenStreetMap data of a film's map into cache/<city>.json.

    tools/fetch_map.py paris
    tools/fetch_map.py newyork

Reads the city's bounding box from the OpenStreetMap API tile by tile (a call
returns at most 50,000 nodes), keeps the roads and paths, the buildings, the
green areas, the water and the rails, and writes them with their geometry. A
park or a lake drawn as a relation whose outline leaves the box is read whole
with a second call. The cache is not versioned; `build_map.py` turns it into
the picture and the route the film draws, which are.

Data © OpenStreetMap contributors, ODbL: the film credits it on the map.
"""
import json
import pathlib
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET

# south, west, north, east
CITIES = {
    # Paris 12e: place Félix-Éboué, avenue Daumesnil, Porte Dorée, lac Daumesnil.
    "paris": (48.8120, 2.3640, 48.8570, 2.4430),
    # New York: Upper West Side, Central Park from the Lake to the North Woods.
    "newyork": (40.7630, -73.9930, 40.8060, -73.9460),
}
API = "https://api.openstreetmap.org/api/0.6"
TILE = 0.009  # degrees per side

AREA_KEYS = {
    "leisure": {"park", "garden", "pitch", "playground", "track", "golf_course", "sports_centre", "stadium", "nature_reserve"},
    "landuse": {"forest", "grass", "meadow", "cemetery", "recreation_ground", "village_green", "railway"},
    "natural": {"wood", "water", "scrub", "grassland", "sand", "beach"},
}


def wanted(tags):
    if "highway" in tags or "building" in tags or "waterway" in tags:
        return True
    if tags.get("railway") in {"rail", "tram"}:
        return True
    return any(tags.get(key) in values for key, values in AREA_KEYS.items())


def get(path):
    last = None
    for attempt in range(4):
        try:
            request = urllib.request.Request(f"{API}/{path}", headers={"User-Agent": "map-render-script"})
            with urllib.request.urlopen(request, timeout=120) as response:
                return response.read()
        except Exception as error:
            last = error
            time.sleep(3 * (attempt + 1))
    raise SystemExit(f"{path}: {last}")


def parse(xml, nodes, ways, relations):
    root = ET.fromstring(xml)
    for node in root.iter("node"):
        nodes[int(node.get("id"))] = (float(node.get("lat")), float(node.get("lon")))
    for way in root.iter("way"):
        tags = {tag.get("k"): tag.get("v") for tag in way.iter("tag")}
        ways[int(way.get("id"))] = ([int(nd.get("ref")) for nd in way.iter("nd")], tags)
    for relation in root.iter("relation"):
        tags = {tag.get("k"): tag.get("v") for tag in relation.iter("tag")}
        members = [(m.get("type"), int(m.get("ref")), m.get("role")) for m in relation.iter("member")]
        relations[int(relation.get("id"))] = (members, tags)


def main():
    city = sys.argv[1]
    s, w, n, e = CITIES[city]
    nodes, ways, relations = {}, {}, {}
    rows = max(1, round((n - s) / TILE))
    columns = max(1, round((e - w) / TILE))
    for row in range(rows):
        for column in range(columns):
            south, north = s + (n - s) * row / rows, s + (n - s) * (row + 1) / rows
            west, east = w + (e - w) * column / columns, w + (e - w) * (column + 1) / columns
            parse(get(f"map?bbox={west:.5f},{south:.5f},{east:.5f},{north:.5f}"), nodes, ways, relations)
            print(f"tile {row + 1}/{rows} {column + 1}/{columns}: {len(nodes)} nodes", file=sys.stderr)
            time.sleep(1)

    # A multipolygon we draw, with a member way the tiles did not bring: read it whole.
    for relation_id, (members, tags) in list(relations.items()):
        if tags.get("type") != "multipolygon" or not wanted(tags):
            continue
        if any(kind == "way" and ref not in ways for kind, ref, _ in members):
            parse(get(f"relation/{relation_id}/full"), nodes, ways, relations)
            print(f"relation {relation_id} ({tags.get('name', '')}) read whole", file=sys.stderr)
            time.sleep(1)

    def geometry(refs):
        return [{"lat": nodes[ref][0], "lon": nodes[ref][1]} for ref in refs if ref in nodes]

    elements = []
    for way_id, (refs, tags) in ways.items():
        if wanted(tags):
            elements.append({"type": "way", "id": way_id, "tags": tags, "geometry": geometry(refs)})
    for relation_id, (members, tags) in relations.items():
        if tags.get("type") == "multipolygon" and wanted(tags):
            parts = [
                {"role": role, "geometry": geometry(ways[ref][0])}
                for kind, ref, role in members
                if kind == "way" and ref in ways
            ]
            elements.append({"type": "relation", "id": relation_id, "tags": tags, "members": parts})

    out = pathlib.Path(__file__).resolve().parent.parent / "cache" / f"{city}.json"
    out.write_text(json.dumps({"bbox": [s, w, n, e], "elements": elements}))
    print(out, len(elements), "elements")


if __name__ == "__main__":
    main()
