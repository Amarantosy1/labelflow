"""Exercise the built HTML via a temporary, offline Chromium profile."""
import html
from pathlib import Path
import shutil
import subprocess
import tempfile

chrome = (shutil.which("google-chrome") or shutil.which("chromium") or
          "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
page = Path("_build/LabelFlow.html").read_text(encoding="utf-8")
probe = """
<script>
window.addEventListener('error', e => parent.postMessage('error: ' + e.message, '*'));
window.addEventListener('load', () => {
  const get = id => document.getElementById(id);
  const check = value => { if (!value) throw Error('Unexpected result'); };
  const select = name => document.querySelector('[data-scene="' + name + '"]').click();
  check(document.documentElement.scrollWidth <= innerWidth);
  checkPan();
  check(get('jump').options.length === 70);
  check(get('plot').querySelectorAll('path').length > 2);
  check(get('plot').querySelectorAll('.pin').length >= 52);
  check(get('visible').textContent !== '0');
  check(get('tools').scrollWidth <= get('tools').clientWidth);
  get('more').click();
  check(get('level').textContent === '150%');
  get('less').click();
  check(get('level').textContent === '100%');
  get('jump').selectedIndex = 1;
  get('jump').dispatchEvent(new Event('change'));
  check(get('level').textContent === '400%');
  check(get('plot').textContent.includes('东京'));
  get('plot').dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowLeft'}));
  check(get('status').textContent.includes('方向变化'));
  get('home').click();
  check(get('level').textContent === '100%');
  check(get('list').querySelector('button'));
  get('list').querySelector('button').click();
  check(get('level').textContent === '400%');
  select('harbor');
  check(get('tools').hidden && get('visible').textContent === '22');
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
    parent.postMessage('pass','*');
  }, 5200);
});
</script>
"""
with tempfile.TemporaryDirectory() as tmp:
    sample = Path(tmp) / "probe.html"
    # Desktop Chrome can clamp --window-size to 500px. Test a real narrow viewport.
    drag_tests = Path("web/check-pan.js").read_text(encoding="utf-8")
    inner = page.replace("</html>", "<script>" + drag_tests + "</script>" + probe + "</html>")
    sample.write_text('<iframe width="360" height="1600" srcdoc="' +
                      html.escape(inner, quote=True) + '"></iframe>' +
                      '<script>window.addEventListener("message",e=>{if(e.data==="pass") '
                      'document.body.dataset.audit="passed"; else document.body.dataset.failure=e.data})</script>', encoding="utf-8")
    proc = subprocess.run([chrome, "--headless", "--disable-background-networking",
                           "--no-first-run", "--disable-sync", f"--user-data-dir={tmp}/profile",
                           "--window-size=390,980", "--virtual-time-budget=6500",
                           "--dump-dom", sample.as_uri()], capture_output=True, timeout=45)
    if proc.returncode or b'data-audit="passed"' not in proc.stdout:
        failure = proc.stdout.split(b'data-failure="',1)
        detail = failure[1].split(b'"',1)[0] if len(failure)>1 else proc.stderr[-700:]
        raise RuntimeError("HTML smoke test failed. " + detail.decode(errors="replace"))
    print("Chrome: responsive viewport, drag gestures, scenes, strategy switch and 33-frame replay passed")
