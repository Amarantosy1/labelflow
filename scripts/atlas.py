"""Build the offline basemap. Only the optional rebuild reads upstream files."""
import argparse
import json
from math import asinh, pi, radians, tan
from pathlib import Path

from earth import features

OUTPUT = Path("examples/geo/atlas.json")
UNIT = 1_000_000


def xy(pair):
    lon, lat = pair
    phi = radians(max(-85.05112878, min(85.05112878, lat)))
    return round((lon + 180) * UNIT / 360), round((1 - asinh(tan(phi)) / pi) * UNIT / 2)


def simplify(points, tolerance):
    """Iterative Douglas-Peucker in Mercator space. Keep line endpoints."""
    keep = {0, len(points) - 1}
    todo = [(0, len(points) - 1)]
    while todo:
        start, end = todo.pop()
        x, y = points[start]
        dx, dy = points[end][0]-x, points[end][1]-y
        length = dx*dx + dy*dy
        limit = tolerance*tolerance
        split = None
        for i in range(start+1, end):
            u, v = points[i][0]-x, points[i][1]-y
            t = min(1, max(0, (u*dx+v*dy)/length)) if length else 0
            dist = (u-t*dx)**2 + (v-t*dy)**2
            if dist > limit:
                split, limit = i, dist
        if split is not None:
            keep.add(split)
            todo.extend([(start, split), (split, end)])
    return [points[i] for i in sorted(keep)]


def packed(line, tolerance=0):
    points = list(map(xy, line))
    if tolerance:
        points = simplify(points, tolerance)
    return [v for pair in points for v in pair]


def areas(layer):
    for feature in features(layer):
        shape = feature["geometry"]
        polygons = shape["coordinates"]
        if shape["type"] == "Polygon":
            polygons = [polygons]
        for polygon in polygons:
            yield [packed(ring) for ring in polygon]


def build():
    airports, rivers, rails = [], [], []
    for feature in features("ne_10m_airports"):
        p = feature["properties"]
        airports.append([p["scalerank"], *xy(feature["geometry"]["coordinates"]),
                         p["iata_code"] or "", p["name_zh"] or p["name"]])
    for feature in features("ne_10m_rivers_lake_centerlines"):
        p = feature["properties"]
        if p["featurecla"] == "River":
            for line in feature["geometry"]["coordinates"]:
                if len(line) >= 2:
                    rivers.append([int(p["scalerank"]), packed(line, 24)])
    for feature in features("ne_10m_railroads"):
        line = feature["geometry"]["coordinates"]
        if any(115 <= x <= 148 and 22 <= y <= 47 for x, y in line):
            rails.append([feature["properties"]["scalerank"], packed(line, 12)])
    return dict(unit=UNIT, land=list(areas("ne_50m_land")), lakes=list(areas("ne_50m_lakes")),
                rivers=rivers, rails=rails, airports=airports)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = build()
    # Keep each feature on its own line to make changes reviewable.
    text = '{"unit":' + str(UNIT)
    for layer, rows in data.items():
        if layer != "unit":
            text += ',\n"' + layer + '":[\n' + ',\n'.join(
                json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in rows) + '\n]'
    text += '}\n'
    if args.check:
        if OUTPUT.read_text(encoding="utf-8") != text:
            raise SystemExit("basemap differs from verified source")
    else:
        OUTPUT.write_text(text, encoding="utf-8")
    print({key: len(data[key]) for key in data if key != "unit"})
