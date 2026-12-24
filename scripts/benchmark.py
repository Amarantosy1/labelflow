"""Generate reproducible scenes and time the full native CLI, including its audit."""
import argparse
import hashlib
import json
from pathlib import Path
import statistics
import subprocess
import tempfile
import time

BINARY = Path("_build/native/release/build/cmd/labelflow/labelflow.exe")


def scene(kind, n):
    # A fixed integer generator keeps coordinates identical across Python versions.
    state = 12345

    def draw(limit):
        nonlocal state
        state = (1664525 * state + 1013904223) % (1 << 32)
        return (state >> 8) % limit

    side = 10_000_000 if kind == "wide" else 4096
    points = []
    for i in range(n):
        if kind == "clusters":
            x = 256 + (i % 8) * 512 + draw(240)
            y = 256 + (i // 8 % 8) * 512 + draw(180)
        else:
            x, y = draw(side), draw(side)
        w = 36 + draw(72)
        if kind == "wide" and i % 17 == 0:
            w = side // 2
        points.append(dict(id=str(i), text="P" + str(i), x=x, y=y, w=w,
                           h=14 + draw(12), priority=draw(5)))
    obstacles = [dict(x=draw(side - 128), y=draw(side - 64), w=128, h=64)
                 for _ in range(n // 12)]
    if kind == "wide":
        obstacles.append(dict(x=0, y=0, w=side, h=64))
    return dict(width=side, height=side, points=points, obstacles=obstacles)


def measure(binary, path, strategy, repeats):
    samples = []
    previous = None
    for _ in range(repeats + 1):
        start = time.perf_counter_ns()
        output = subprocess.check_output([binary, path, "--strategy", strategy])
        samples.append((time.perf_counter_ns() - start) / 1e6)
        if previous is not None and previous != output:
            raise RuntimeError(f"unstable output from {binary}")
        previous = output
    return output, statistics.median(samples[1:])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, help="also compare full output against another CLI")
    parser.add_argument("--sizes", type=int, nargs="+", default=[1000, 5000])
    parser.add_argument("--repeat", type=int, default=3)
    parser.add_argument("--all-strategies", action="store_true")
    args = parser.parse_args()
    if min(args.sizes) < 1 or args.repeat < 1:
        parser.error("sizes and repeat must be positive")
    strategies = ("right", "greedy", "repair") if args.all_strategies else ("repair",)
    with tempfile.TemporaryDirectory() as root:
        path = Path(root) / "input.json"
        for n in args.sizes:
            for kind in ("uniform", "clusters", "wide"):
                path.write_text(json.dumps(scene(kind, n)), encoding="utf-8")
                for strategy in strategies:
                    output, ms = measure(BINARY, path, strategy, args.repeat)
                    digest = hashlib.sha256(output).hexdigest()[:12]
                    visible = json.loads(output)["visible"]
                    row = f"{kind:8} {strategy:6} {visible:5}/{n} {digest} {ms:8.2f} ms"
                    if args.baseline:
                        old, before = measure(args.baseline, path, strategy, args.repeat)
                        if old != output:
                            raise RuntimeError(f"baseline mismatch: {row}")
                        row += f"  baseline {before:8.2f} ms  {before/ms:.2f}x"
                    print(row, flush=True)


if __name__ == "__main__":
    main()
