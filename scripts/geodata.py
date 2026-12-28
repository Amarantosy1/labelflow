"""Offline integrity checks for the Natural Earth extract."""
import json
from pathlib import Path
from atlas import OUTPUT as ATLAS, UNIT, packed, xy
from earth import BOUNDS, OUTPUT, clip

data = json.loads(OUTPUT.read_bytes())
assert data["bounds"] == BOUNDS
west, south, east, north = BOUNDS


def inside(pair):
    x, y = pair
    return west <= x <= east and south <= y <= north


cities = data["cities"]
assert len(cities) == len({c["id"] for c in cities}) == 69
assert all(c["name"] and c["en"] and inside(c["coordinates"]) for c in cities)
assert cities[0]["name"] == "东京" and cities[0]["coordinates"] == [139.749462, 35.686963]
assert len(data["land"]) == 54 and len(data["lakes"]) == 2
for polygon in data["land"] + data["lakes"]:
    assert polygon
    for ring in polygon:
        assert len(ring) >= 4 and ring[0] == ring[-1]
        assert all(map(inside, ring))
assert clip([[0, 0], [0, 1], [1, 0], [0, 0]]) == []
assert clip([[120, 30], [130, 30], [130, 35], [120, 35], [120, 30]]) == [
    [123, 30], [130, 30], [130, 35], [123, 35], [123, 30]]
print("Natural Earth: unique city IDs, Tokyo control point, closed rings and clipping passed")


atlas = json.loads(ATLAS.read_bytes())
assert atlas["unit"] == UNIT
assert {k: len(atlas[k]) for k in ("land", "lakes", "rivers", "rails", "airports")} == {
    "land": 1421, "lakes": 412, "rivers": 1992, "rails": 2239, "airports": 893}
assert xy([0, 0]) == (UNIT//2, UNIT//2)
assert xy([-180, 90]) == (0, 0) and xy([180, -90]) == (UNIT, UNIT)
assert packed([[0, 0], [1, 0], [2, 0]], 1) == [*xy([0, 0]), *xy([2, 0])]
assert [2, 888289, 394230, "HND", "東京國際機場"] in atlas["airports"]
for rank, x, y, code, name in atlas["airports"]:
    assert 0 <= x <= UNIT and 0 <= y <= UNIT and name
for polygon in atlas["land"] + atlas["lakes"]:
    assert polygon and all(r[:2] == r[-2:] and len(r) >= 8 for r in polygon)
for path in ([p for poly in atlas["land"] + atlas["lakes"] for p in poly] +
             [p for rank, p in atlas["rails"] + atlas["rivers"]]):
    assert len(path) >= 4 and len(path) % 2 == 0
    assert all(0 <= v <= UNIT for v in path)
    assert all(abs(a-b) < UNIT//2 for a, b in zip(path[::2], path[2::2]))
print("Atlas: geometry, Mercator limits, simplification and Haneda control point passed")
