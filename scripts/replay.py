"""Replay a deterministic harbor pan against both native layout paths."""
import json
from pathlib import Path
import tempfile

from verify import audit, cli


def directions(plan):
    return {p["id"]: p["anchor"] for p in plan["placed"]}


def changes(before, after):
    common = before.keys() & after.keys()
    return sum(before[key] != after[key] for key in common), len(common)


def replay():
    src = json.loads(Path("examples/harbor.json").read_bytes())
    # The legend stays fixed. Points outside the viewport leave the input.
    offsets = [*range(0, -81, -5), *range(-75, 1, 5)]
    fresh, stable = {}, {}
    jumps = [0, 0]
    shared = [0, 0]
    with tempfile.TemporaryDirectory() as folder:
        previous = Path(folder) / "previous.json"
        for dx in offsets:
            points = [dict(p, x=p["x"] + dx) for p in src["points"] if p["x"] + dx >= 0]
            scene = dict(src, points=points)
            data = json.dumps(scene).encode()
            normal = cli("-", stdin=data)
            if previous.exists():
                frame = cli("-", "--previous", previous, stdin=data)
            else:
                frame = normal
            previous.write_bytes(frame)
            plain, plan = json.loads(normal), json.loads(frame)
            next_fresh, next_stable = directions(plain), directions(plan)
            assert next_fresh.keys() <= next_stable.keys()
            audit(scene, plan, len(next_stable))
            for i, pair in enumerate(((fresh, next_fresh), (stable, next_stable))):
                count, total = changes(*pair)
                jumps[i] += count
                shared[i] += total
            fresh, stable = next_fresh, next_stable
        svg = cli("-", "--previous", previous, "--svg", stdin=data)
        assert b"<svg" in svg and b"East Pier" in svg
        previous.write_text('{"placed":[{"id":"p","anchor":"Z"}]}', encoding="utf-8")
        cli("-", "--previous", previous, stdin=data, error="invalid anchor")
    print(f"{len(offsets)} frames, direction changes among consecutive visible IDs")
    for i, label in enumerate(("fresh", "stable")):
        print(f"{label}: {jumps[i]}/{shared[i]} ({jumps[i]/shared[i]:.1%})")
    assert jumps[1] * shared[0] < jumps[0] * shared[1]


if __name__ == "__main__":
    replay()
