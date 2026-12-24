"""Test the README in a second module using only the packaged source."""
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

subprocess.run(["moon", "package"], check=True)
archive = Path("_build/publish/Amarantosy1-labelflow-0.1.0.zip")
with tempfile.TemporaryDirectory() as work:
    root = Path(work)
    with zipfile.ZipFile(archive) as package:
        package.extractall(root / "library")
    readme = (root / "library/README.md").read_text(encoding="utf-8")
    imports, test = re.findall(r"```moonbit\n(.*?)```", readme, re.S)
    app = root / "consumer"
    app.mkdir()
    (app / "moon.mod").write_text(
        'name = "example/downstream"\nimport { "Amarantosy1/labelflow@0.1.0" }\n')
    (app / "moon.pkg").write_text(imports.strip() + ' for "test"\n')
    (app / "consumer_test.mbt").write_text(test)
    subprocess.run(["moon", "work", "init", "library", "consumer"], cwd=root, check=True)
    subprocess.run(["moon", "test", "--target", "wasm-gc", "--deny-warn", "."], cwd=app, check=True)
