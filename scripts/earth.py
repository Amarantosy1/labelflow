"""Reproduce the regional Natural Earth extract from verified upstream GeoJSON."""
import argparse
import hashlib
import json
from pathlib import Path
from urllib.request import urlopen

ROOT = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/"
HASHES = {
    "ne_10m_airports": "28892a892f670f1cf654c62253c6169fdc2504b92c956addb4ac8224f50cebe0",
    "ne_10m_rivers_lake_centerlines": "bb854a900ecbd3b408df46d5e16e3e0f974ba55993f9d8b5c26e855273c0905a",
    "ne_10m_railroads": "a0962d7866060ae3e24df255f6d662389ac9ba7e0df40cf329c2281190b861e6",
    "ne_10m_populated_places": "9b8e3de09048ef00dfc70357dbb9fa324493f214b5e0ae4daf1aa79a8d10116b",
    "ne_50m_land": "e874b27a51d146452be360cafb3cc50c86001074a67d534113e6534682f9826b",
    "ne_50m_lakes": "d350b75978b26fe839b797c2c529b2fb8f47fb3983c03f4964e36d5df9378a52",
}
CACHE = Path("_build/earth")
OUTPUT = Path("examples/geo/japan.json")
BOUNDS = [123, 24, 148, 47]


def features(layer):
    file = CACHE / (layer + ".geojson")
    if not file.exists():
        CACHE.mkdir(parents=True, exist_ok=True)
        with urlopen(ROOT + file.name, timeout=90) as response:
            data = response.read()
    else:
        data = file.read_bytes()
    if hashlib.sha256(data).hexdigest() != HASHES[layer]:
        raise ValueError(f"Unexpected contents of {file}. Check upstream version and SHA-256.")
    if not file.exists():
        file.write_bytes(data)
    return json.loads(data)["features"]


def clip(ring):
    """Clip a closed ring to the regional rectangle, keeping crossing segments."""
    west, south, east, north = BOUNDS
    pts = ring[:-1]
    for axis, limit, sign in [(0, west, 1), (0, east, -1), (1, south, 1), (1, north, -1)]:
        if not pts:
            return []
        out = []
        a = pts[-1]
        for b in pts:
            inside = (b[axis] - limit) * sign >= 0
            if ((a[axis] - limit) * sign >= 0) != inside:
                t = (limit - a[axis]) / (b[axis] - a[axis])
                other = round(a[1-axis] + t * (b[1-axis] - a[1-axis]), 6)
                out.append([limit, other] if axis == 0 else [other, limit])
            if inside:
                out.append(b)
            a = b
        pts = out
    return pts + pts[:1] if len(pts) >= 3 else []


def polygons(layer):
    for feature in features(layer):
        g = feature["geometry"]
        assert g["type"] in ("Polygon", "MultiPolygon")
        coords = g["coordinates"]
        for polygon in ([coords] if g["type"] == "Polygon" else coords):
            exterior = clip(polygon[0])
            if exterior:
                yield [exterior] + [r for r in map(clip, polygon[1:]) if r]


def build():
    cities = []
    for feature in features("ne_10m_populated_places"):
        props = feature["properties"]
        if props["ADM0_A3"] == "JPN":
            cities.append(dict(id="ne-" + str(props["NE_ID"]), name=props["NAME_ZH"],
                               en=props["NAME"], rank=props["SCALERANK"],
                               coordinates=feature["geometry"]["coordinates"]))
    cities.sort(key=lambda c: (c["rank"], c["id"]))
    return dict(source="Natural Earth v5.1.2", bounds=BOUNDS, cities=cities,
                land=list(polygons("ne_50m_land")), lakes=list(polygons("ne_50m_lakes")))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="compare against the committed extract")
    args = parser.parse_args()
    data = build()
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"
    if args.check:
        if OUTPUT.read_text(encoding="utf-8") != text:
            raise SystemExit("regional data differs from verified source")
    else:
        OUTPUT.write_text(text, encoding="utf-8")
    print(data["source"], {key: len(data[key]) for key in ("cities", "land", "lakes")})
