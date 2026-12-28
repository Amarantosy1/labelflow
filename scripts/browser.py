"""Exercise the built HTML via a temporary, offline Chromium profile."""
from pathlib import Path
import shutil
import subprocess
import tempfile

chrome = (shutil.which("google-chrome") or shutil.which("chromium") or
          "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
page = Path("_build/LabelFlow.html").read_text(encoding="utf-8")
probe = """
<script>
window.addEventListener('load', () => {
  const get = id => document.getElementById(id);
  const check = value => { if (!value) throw Error('Unexpected result'); };
  const select = name => document.querySelector('[data-scene="' + name + '"]').click();
  check(document.documentElement.scrollWidth <= innerWidth);
  check(get('visible').textContent === '22');
  select('board');
  check(get('visible').textContent === '6');
  select('scatter');
  check(get('visible').textContent === '16');
  get('mode').value = 'greedy';
  get('mode').dispatchEvent(new Event('change'));
  check(get('visible').textContent === '15');
  get('mode').value = 'repair';
  get('mode').dispatchEvent(new Event('change'));
  select('harbor');
  get('play').click();
  setTimeout(() => {
    check(get('status').textContent.includes('9/702'));
    check(get('status').textContent.includes('18/702'));
    check(get('pan').value === '0');
    document.body.dataset.audit = 'passed';
  }, 5200);
});
</script>
"""
with tempfile.TemporaryDirectory() as tmp:
    sample = Path(tmp) / "probe.html"
    sample.write_text(page.replace("</html>", probe + "</html>"), encoding="utf-8")
    proc = subprocess.run([chrome, "--headless", "--disable-background-networking",
                           "--no-first-run", "--disable-sync", f"--user-data-dir={tmp}/profile",
                           "--window-size=390,980", "--virtual-time-budget=6500",
                           "--dump-dom", sample.as_uri()], capture_output=True, timeout=45)
    if proc.returncode or b'data-audit="passed"' not in proc.stdout:
        raise RuntimeError("HTML smoke test failed. " + proc.stderr.decode(errors="replace")[-700:])
    print("Chrome: responsive viewport, scenes, strategy switch and 33-frame replay passed")
