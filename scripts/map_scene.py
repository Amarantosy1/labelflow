"""Independent reference projection for the default desktop viewport."""
from math import floor, log, pi, radians, tan
import json
from pathlib import Path
import argparse


def mercator(lat):
    return log(tan(pi / 4 + radians(lat) / 2)) * 180 / pi


def scene():
    data = json.loads(Path("examples/geo/japan.json").read_bytes())
    points = []
    for city in data["cities"]:
        lon, lat = city["coordinates"]
        x = floor(380.5 + (lon - 135.45) * 54)
        y = floor(240.5 + (mercator(35.45) - mercator(lat)) * 54)
        if 0 <= x < 760 and 0 <= y < 480:
            points.append(dict(id=city["id"], text=city["name"], x=x, y=y,
                               w=14 * len(city["name"]) + 12, h=22, priority=10-city["rank"]))
    return dict(width=760, height=480, obstacles=[], points=points)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    file = Path("examples/japan.json")
    if args.check:
        assert json.loads(file.read_bytes()) == scene()
    else:
        file.write_text(json.dumps(scene(), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(len(scene()["points"]), "cities in the desktop viewport")
