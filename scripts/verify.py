"""Black-box acceptance checks. Run with Python 3.9+ from the repository root."""
import json
from pathlib import Path
import subprocess
from xml.etree import ElementTree

from benchmark import scene as benchmark_scene

EXAMPLES = Path("examples")
BINARY = Path("_build/native/release/build/cmd/labelflow/labelflow.exe")


def cli(*args, stdin=None, error=None):
    proc = subprocess.run([BINARY, *args], input=stdin, capture_output=True)
    if error:
        assert proc.returncode != 0 and error in proc.stderr.decode(), proc
        assert proc.stdout == b"", proc
    else:
        assert proc.returncode == 0, proc.stderr.decode()
    return proc.stdout


def pixels(rect):
    """A raster mask gives an oracle independent of rectangle intersections."""
    return {(x, y) for x in range(rect["x"], rect["x"] + rect["w"])
            for y in range(rect["y"], rect["y"] + rect["h"])}


def audit(scene, plan, expected):
    points = {p["id"]: p for p in scene["points"]}
    assert plan["total"] == len(points)
    assert plan["visible"] == expected == len(plan["placed"])
    assert sorted(r["id"] for r in plan["placed"] + plan["hidden"]) == sorted(points)
    occupied = set()
    for rect in scene["obstacles"]:
        occupied.update(pixels(rect))
    for p in points.values():
        occupied.update(pixels(dict(x=p["x"]-5, y=p["y"]-5, w=10, h=10)))
    for row in plan["placed"]:
        rect = row["rect"]
        p = points[row["id"]]
        assert (rect["w"], rect["h"]) == (p["w"], p["h"])
        mask = pixels(rect)
        assert all(0 <= x < scene["width"] and 0 <= y < scene["height"] for x, y in mask)
        assert mask.isdisjoint(occupied), row
        occupied.update(mask)
    return {r["id"] for r in plan["placed"]}


def run():
    subprocess.run(["moon", "build", "--release"], check=True)
    for name, counts in {"harbor": (13, 22, 22), "scatter": (4, 15, 16),
                         "board": (4, 6, 6)}.items():
        path = EXAMPLES / (name + ".json")
        scene = json.loads(path.read_bytes())
        ids = {}
        for strategy, count in zip(("right", "greedy", "repair"), counts):
            output = cli(path, "--strategy", strategy)
            ids[strategy] = audit(scene, json.loads(output), count)
        assert ids["greedy"] <= ids["repair"]
        assert cli("-", stdin=path.read_bytes()) == output
        image = cli(path, "--compare")
        assert image == path.with_suffix(".svg").read_bytes(), name
        for xml, n in [(image, 2), (cli(path, "--svg"), 1)]:
            root = ElementTree.fromstring(xml)
            assert len(root.findall(".//{*}circle")) == n * len(scene["points"]) + (2 if n == 2 else 0)
        print(name, "right / greedy / repair", *counts)
    geo = json.loads((EXAMPLES / "japan.json").read_bytes())
    for strategy, count in zip(("right", "greedy", "repair"), (32, 47, 48)):
        audit(geo, json.loads(cli(EXAMPLES / "japan.json", "--strategy", strategy)), count)
    print("japan right / greedy / repair 32 47 48")
    stations = EXAMPLES / "stations.geojson"
    report = json.loads(cli(stations, "--geojson"))
    assert report["total"] == 20 and report["visible"] == 18
    custom = stations.read_bytes().replace(b'"name":', b'"station":')
    assert json.loads(cli("-", "--geojson", "--label", "station", stdin=custom)) == report
    cli("-", "--geojson", stdin=custom, error="features[0].properties.name")
    cli("-", "--geojson", stdin=custom.replace(b'"Point"', b'"Polygon"'), error="expected Point")
    for flag, circles in [("--svg", 20), ("--compare", 42)]:
        image = ElementTree.fromstring(cli(stations, "--geojson", flag))
        assert len(image.findall(".//{*}circle")) == circles
    print("GeoJSON stations: 18/20 visible, field mapping, SVG and rejection passed")
    # Exercise the grid above its cutoff with an independent pixel oracle.
    # Counts were captured from the v0.1.0 scan implementation.
    dense = benchmark_scene("clusters", 512)
    data = json.dumps(dense).encode()
    ids = {}
    for strategy, count in zip(("right", "greedy", "repair"), (336, 494, 502)):
        output = cli("-", "--strategy", strategy, stdin=data)
        ids[strategy] = audit(dense, json.loads(output), count)
    assert ids["greedy"] < ids["repair"]
    print("clusters-512 right / greedy / repair 336 494 502")
    cli("-", stdin=b'{"width":1}', error="invalid scene")
    cli("-", stdin=b'{', error="invalid JSON")
    cli("-", "--strategy", "other", error="Usage")
    cli("examples/not-present.json", error="cannot read")
    print("OK: pixel masks, coverage, SVG snapshots, stdin and error exits")


if __name__ == "__main__":
    run()
