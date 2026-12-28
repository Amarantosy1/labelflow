"""Offline integrity checks for the Natural Earth extract."""
import json
from pathlib import Path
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
