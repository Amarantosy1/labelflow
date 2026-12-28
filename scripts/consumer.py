"""Run README snippets in a fresh module from the local archive or public release."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--registry", action="store_true", help="test the published version online")
args = parser.parse_args()
manifest = Path("moon.mod").read_text(encoding="utf-8")
version = re.search(r'^version\s*=\s*"([^"]+)"', manifest, re.M)[1]
module = "Amarantosy1/labelflow"
dependency = f"{module}@{version}"
with tempfile.TemporaryDirectory() as work:
    root = Path(work)
    app = root / "consumer"
    app.mkdir()
    env = os.environ.copy()
    if args.registry:
        env["MOON_HOME"] = str(root / "cache")
        (app / "moon.mod").write_text('name = "example/downstream"\n', encoding="utf-8")
        subprocess.run(["moon", "add", dependency], cwd=app, env=env, check=True)
        readme = Path("README.md")
    else:
        subprocess.run(["moon", "package"], check=True)
        archive = Path(f"_build/publish/Amarantosy1-labelflow-{version}.zip")
        with zipfile.ZipFile(archive) as package:
            package.extractall(root / "library")
        readme = root / "library/README.md"
        (app / "moon.mod").write_text(
            f'name = "example/downstream"\nimport {{ "{dependency}" }}\n', encoding="utf-8")
        subprocess.run(["moon", "work", "init", "library", "consumer"], cwd=root, check=True)
    imports, *tests = re.findall(r"```moonbit\n(.*?)```", readme.read_text(encoding="utf-8"), re.S)
    assert tests and all(t.startswith("test ") for t in tests)
    (app / "moon.pkg").write_text(imports.strip() + ' for "test"\n', encoding="utf-8")
    (app / "consumer_test.mbt").write_text("\n///|\n".join(tests), encoding="utf-8")
    for target in ["native", "js", "wasm-gc", "wasm"]:
        subprocess.run(["moon", "test", "--target", target, "--deny-warn", "."],
                       cwd=app, env=env, check=True)
