"""Measure complete CLI runs on the Natural Earth populated places layer."""
import argparse
import json
import math
from pathlib import Path
from tempfile import TemporaryDirectory

from benchmark import BINARY, measure
from earth import features


def world(rows, side):
    """Use square Web Mercator world pixels and a fixed-width label estimate."""
    points = []
    for row in rows:
        lon, lat = row["geometry"]["coordinates"]
        x = (lon + 180) / 360
        y = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2
        p = row["properties"]
        points.append(dict(id=str(p["NE_ID"]), text=p["NAME"],
                           x=min(side - 1, max(0, round(side * x))),
                           y=min(side - 1, max(0, round(side * y))),
                           w=12 + 7 * len(p["NAME"]), h=18, priority=10 - p["SCALERANK"]))
    assert len(points) == len({p["id"] for p in points}) == 7342
    return dict(width=side, height=side, points=points, obstacles=[])


def metrics(report):
    lengths = [math.hypot(s["x2"] - s["x1"], s["y2"] - s["y1"])
               for s in (p["leader"] for p in report["placed"])]
    assert len(lengths) == report["visible"]
    return sum(lengths) / len(lengths), sum(p["gap"] > 6 for p in report["placed"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repeat", type=int, default=3)
    args = parser.parse_args()
    if args.repeat < 1:
        parser.error("repeat must be positive")
    rows = features("ne_10m_populated_places")
    print("world_px strategy visible extended mean_px median_ms")
    with TemporaryDirectory() as folder:
        path = Path(folder) / "cities.json"
        for side in (4096, 8192, 16384):
            path.write_text(json.dumps(world(rows, side)), encoding="utf-8")
            for mode in ("dense", "joint"):
                output, ms = measure(BINARY, path, mode, args.repeat)
                report = json.loads(output)
                ids = {p["id"] for p in report["placed"]}
                if mode == "dense":
                    baseline = ids
                else:
                    assert baseline <= ids, "joint lost a dense placement"
                mean, count = metrics(report)
                print(side, mode, report["visible"], count, f"{mean:.2f}", f"{ms:.2f}", flush=True)


if __name__ == "__main__":
    main()
