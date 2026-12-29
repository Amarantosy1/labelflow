"""Build a self-contained HTML file, including MoonBit standard library notices."""
from base64 import b64encode
import json
from pathlib import Path
import shutil
import subprocess

subprocess.run(["moon", "build", "web", "--target", "js", "--release", "--deny-warn"], check=True)
core = Path(shutil.which("moon")).resolve().parents[1] / "lib/core"
notices = "\n".join(path.read_text(encoding="utf-8") for path in
                    [Path("LICENSE"), core / "LICENSE", core / "NOTICE"])
engine = Path("_build/js/release/build/web/web.js").read_bytes()
scenes = {key: json.loads(Path(f"examples/{key}.json").read_bytes())
          for key in ["harbor", "scatter", "board"]}
region = Path("examples/geo/japan.json").read_text(encoding="utf-8").replace("<", r"\u003c")
atlas = Path("examples/geo/atlas.json").read_text(encoding="utf-8").replace("<", r"\u003c")
sample = Path("examples/stations.geojson").read_text(encoding="utf-8")
page = (Path("web/index.html").read_text(encoding="utf-8")
        .replace("/* STUDIO_CSS */", Path("web/studio.css").read_text(encoding="utf-8"))
        .replace("REGION_DATA", region.strip())
        .replace("/* ATLAS_MODULE */", Path("web/atlas.mjs").read_text(encoding="utf-8"))
        .replace("/* MAP_MODULE */", Path("web/map.mjs").read_text(encoding="utf-8"))
        .replace("/* MOTION_MODULE */", Path("web/motion.mjs").read_text(encoding="utf-8"))
        .replace("/* BACKDROPS */", Path("web/backdrops.js").read_text(encoding="utf-8"))
        .replace("/* WORKBENCH */", Path("web/workbench.js").read_text(encoding="utf-8"))
        .replace("SCENES", json.dumps(scenes, ensure_ascii=False).replace("<", r"\u003c"))
        .replace("GEOJSON_SAMPLE", json.dumps(sample, ensure_ascii=False).replace("<", r"\u003c"))
        .replace("ENGINE", b64encode(engine).decode("ascii"))
        .replace("ATLAS_DATA", atlas.strip())
        .replace("<!-- LICENSES -->", "<!--\n" + notices.replace("--", "- -") + "\n-->"))
out = Path("_build/LabelFlow.html")
out.write_text(page, encoding="utf-8")
print(out.resolve())
