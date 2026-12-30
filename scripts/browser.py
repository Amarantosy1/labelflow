"""Exercise the built HTML via a temporary, offline Chromium profile."""
import argparse
import html
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--preview", action="store_true", help="also render the desktop README preview to _build/japan.png")
args = parser.parse_args()
chrome = (shutil.which("google-chrome") or shutil.which("chromium") or
          "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
page = Path("_build/LabelFlow.html").read_text(encoding="utf-8")
probe = """
<script>
function checkNarrowZoom() {
  const get=id=>document.getElementById(id);
  document.querySelector('[data-scene="japan"]').click();
  document.querySelector('[data-layout="joint"]').click();
  const check=(ok,msg)=>{if(!ok) throw Error('zoom: '+msg);};
  const plot=get('plot');
  const color=()=>getComputedStyle(plot.querySelector('rect.gained')).fill;
  const idle=color();
  const top=get('motion').getBoundingClientRect().top+scrollY;
  get('play').click();
  check(color()==='rgb(255, 255, 255)' && getComputedStyle(get('gainKey')).visibility==='hidden','tint suppression');
  check(Math.abs(get('motion').getBoundingClientRect().top+scrollY-top)<1,'moving controls');
  get('play').click();
  check(color()===idle && getComputedStyle(get('gainKey')).visibility==='visible','pause tint');
  get('play').click();
  setTimeout(()=>{
    check(get('frames').textContent==='33 帧' && get('progress').hidden,'completion');
    const values=id=>Array.from(get(id).cells).slice(1,4).map(c=>c.textContent).join('/');
    check(values('currentStats')==='95/14/115','tracking '+values('currentStats'));
    check(values('staticStats')==='298/50/194','reference');
    check(color()===idle && !plot.querySelector('.over-feature'),'restored tint and protection');
    check(get('status').textContent.includes('沿边移动'),'slide counter');
    check(Array.from(plot.querySelectorAll('.lockable title')).some(t=>/[EWNS][+-][0-9]/.test(t.textContent)),'shifted label');
    parent.postMessage('pass','*');
  },5100);
}
window.addEventListener('error', e => parent.postMessage('error: ' + e.message, '*'));
window.addEventListener('load', () => {
  const get = id => document.getElementById(id);
  let step=0;
  const check = value => { step++; if (!value) throw Error('Unexpected result at check '+step); };
  const select = name => document.querySelector('[data-scene="' + name + '"]').click();
  check(document.documentElement.scrollWidth <= innerWidth);
  check(get('lockbar').hidden && get('baseline').hidden && !get('status').textContent);
  checkPan();
  check(get('jump').options.length === 70);
  check(get('plot').querySelectorAll('path').length > 2);
  check(get('plot').querySelectorAll('.pin').length >= 52);
  check(get('visible').textContent !== '0');
  check(get('plot').querySelector('g.airport') && get('plot').querySelector('path.rail'));
  check(get('plot').querySelector('path.river') && !get('features').hidden);
  check(get('tools').scrollWidth <= get('tools').clientWidth);
  const protect = value => document.querySelector('[data-protect="' + value + '"]').click();
  check(get('plot').nextElementSibling === get('protection'));
  const compare = mode => document.querySelector('[data-layout="'+mode+'"]').click();
  check(get('mode').value==='joint' && get('visible').textContent==='29');
  check(get('total').textContent==='/ 59' && get('coverage').textContent==='49%' && !get('inspector').hidden);
  check(get('panel').getBoundingClientRect().width===0);
  check(get('comparison').textContent.includes('29 / 15.7 px'));
  check(get('comparison').textContent.includes('25 / 8.3 px'));
  check(get('comparison').scrollWidth<=get('comparison').clientWidth);
  check(get('plot').querySelectorAll('rect[fill="#d6f7e8"]').length===4);
  check(!get('gainKey').hidden);
  check(get('impact').textContent==='压盖 5 → 0');
  compare('dense');
  check(get('gainKey').hidden);
  check(get('visible').textContent==='25' && !get('density').classList.contains('gains'));
  check(get('impact').textContent === '压盖 5 → 0');
  check(get('switch').scrollWidth <= get('switch').clientWidth);
  protect('off');
  check(get('plot').querySelectorAll('.over-feature').length === 5);
  check(get('visible').textContent === '29');
  protect('water');
  check(get('impact').textContent === '压盖 2 → 0');
  protect('all');
  check(!get('plot').querySelector('.over-feature') && get('visible').textContent === '25');
  check(get('mode').value==='dense' && get('plot').querySelectorAll('.leader').length===2);
  get('mode').value='repair';
  get('mode').dispatchEvent(new Event('change'));
  check(get('visible').textContent === '23' && get('lockbar').hidden);
  get('mode').value='dense';
  get('mode').dispatchEvent(new Event('change'));
  get('more').click();
  check(get('level').textContent === '150%');
  get('less').click();
  check(get('level').textContent === '100%');
  get('jump').selectedIndex = 1;
  get('jump').dispatchEvent(new Event('change'));
  check(get('level').textContent === '400%');
  check(get('plot').textContent.includes('东京'));
  check(!get('lockbar').hidden && !get('lockFocus').hidden);
  get('lockFocus').click();
  check(get('locked').textContent.includes('东京'));
  check(get('lockbar').scrollWidth <= get('lockbar').clientWidth);
  const pinned=get('plot').querySelector('.pinned title')?.textContent;
  check(pinned?.includes('东京'));
  compare('joint');
  check(get('plot').querySelector('.pinned title')?.textContent===pinned);
  check(get('mode').value==='joint');
  get('plot').dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowLeft'}));
  check(get('status').textContent.includes('方向变化'));
  check(get('plot').querySelector('.pinned title')?.textContent===pinned);
  select('board');
  check(get('lockbar').hidden && get('mode').value==='repair');
  select('japan');
  check(get('locked').textContent.includes('东京'));
  get('clearLocks').click();
  check(!get('locked').children.length);
  get('home').click();
  check(get('level').textContent === '100%');
  check(get('list').querySelector('button'));
  get('list').querySelector('button').click();
  check(get('level').textContent === '400%');
  get('import').click();
  check(get('importer').open);
  get('example').click();
  get('apply').click();
  check(!get('importer').open && !get('custom').hidden);
  check(get('total').textContent === '/ 20' && !get('credit').hidden);
  check(get('jump').options.length === 21 && get('plot').textContent.includes('中央车站'));
  check(document.documentElement.scrollWidth <= innerWidth);
  check(get('custom').getBoundingClientRect().right <= innerWidth);
  check(get('lockbar').hidden && get('baseline').hidden && !get('status').textContent);
  checkPan();
  compare("dense");
  get('list').querySelector('.reserve').click();
  check(get('locked').children.length===1);
  get('import').click();
  get('field').value = 'station';
  get('apply').click();
  check(get('problem').textContent.includes('features[0].properties.station'));
  check(get('importer').open && get('total').textContent === '/ 20');
  get('source').value = JSON.stringify({type:'Feature',properties:{station:'<b>A</b>'},
    geometry:{type:'Point',coordinates:[-73,-12]}});
  get('apply').click();
  check(!get('importer').open && get('total').textContent === '/ 1');
  check(!get('locked').children.length);
  check(get('plot').textContent.includes('<b>A</b>') && !get('plot').querySelector('b'));
  get('jump').selectedIndex = 1;
  get('jump').dispatchEvent(new Event('change'));
  check(get('loc').textContent === '12.000°S  73.000°W');
  select('japan');
  check(get('jump').options.length === 70 && !get('credit').hidden);
  select('custom');
  check(get('jump').options.length === 2 && get('level').textContent === '100%');
  select('harbor');
  check(get('plot').querySelector('.art-harbor'));
  check(!get('tools').hidden && get('jump').hidden && get('protection').hidden && get('visible').textContent === '22');
  select('board');
  check(get('visible').textContent === '6');
  check(get('plot').querySelector('.art-board'));
  const exclusions=()=>Array.from(get('plot').querySelectorAll('.exclusion'),
    rect=>[rect.x.baseVal.value,rect.y.baseVal.value,rect.width.baseVal.value,rect.height.baseVal.value]);
  check(JSON.stringify(exclusions())==='[[112,72,126,64],[8,149,66,52]]');
  check(get('frames').textContent==='1 帧');
  check(get('motion').scrollWidth<=get('motion').clientWidth);
  checkDiagram();
  get('more').click();
  check(get('level').textContent==='150%' && get('frames').textContent==='2 帧');
  get('plot').dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowDown'}));
  check(JSON.stringify(exclusions())==='[[112,72,126,64],[8,149,66,52]]');
  check(!get('plot').querySelector('.diagram-layer .exclusion'));
  check(get('frames').textContent==='3 帧');
  get('home').click();
  check(get('visible').textContent==='6' && get('level').textContent==='100%');
  select('scatter');
  check(get('plot').querySelector('.art-scatter') && !exclusions().length);
  check(get('visible').textContent === '16');
  get('mode').value = 'greedy';
  get('mode').dispatchEvent(new Event('change'));
  check(get('visible').textContent === '15');
  get('mode').value = 'repair';
  get('mode').dispatchEvent(new Event('change'));
  select('harbor');
  get('evaluate').click();
  check(document.activeElement===get('trajectory') && get('result').hidden);
  get('plot').scrollIntoView();
  window.scrollBy(0, 90);
  get('play').click();
  check(!get('progress').hidden && get('progress').value===1);
  check(get('plot').getBoundingClientRect().top>=0);
  check(get('play').getBoundingClientRect().bottom<=innerHeight);
  setTimeout(() => {
    check(get('status').textContent.includes('3/712'));
    check(get('status').textContent.includes('18/702'));
    check(get('pan').value === '0');
    check(get('currentStats').cells[1].textContent==='3');
    check(get('frames').textContent==='33 帧');
    check(get('progress').hidden && get('progress').value===33);
    check(get('result').textContent.includes('跳变减少 15 次，闪烁持平'));
    select('scatter');
    get('trajectory').value='zoom';
    get('trajectory').dispatchEvent(new Event('change'));
    get('play').click();
    setTimeout(()=>{
      check(get('currentStats').cells[1].textContent==='7');
      check(get('staticStats').cells[1].textContent==='50');
      check(get('result').textContent.includes('跳变减少 43 次，闪烁减少 1 次'));
      check(!get('result').classList.contains('warn'));
      check(get('level').textContent==='100%');
      check(get('frames').textContent==='33 帧');
      checkNarrowZoom();
    },5100);
  }, 5100);
});
</script>
"""
with tempfile.TemporaryDirectory() as tmp:
    sample = Path(tmp) / "probe.html"
    # Desktop Chrome can clamp --window-size to 500px. Test a real narrow viewport.
    drag_tests = Path("web/check-pan.js").read_text(encoding="utf-8")
    inner = page.replace("</html>", "<script>" + drag_tests + "</script>" + probe + "</html>")
    desktop = page.replace("</html>", """<script>
window.addEventListener('error', e => parent.postMessage('error: ' + e.message, '*'));
window.addEventListener('load', () => {
  const get = id => document.getElementById(id);
  const width = () => get('plot').getBoundingClientRect().width;
  const initial = width();
  if (get('coverage').textContent!=='98%' || document.documentElement.scrollWidth>innerWidth)
    throw Error('desktop coverage or width');
  get('jump').selectedIndex=1;
  get('jump').dispatchEvent(new Event('change'));
  get('lockFocus').click();
  get('less').click();
  const frames=get('frames').textContent, label=get('locked').textContent;
  get('panel').click();
  if (!get('inspector').hidden || width()<=initial || get('panel').ariaExpanded!=='false')
    throw Error('canvas expansion');
  get('panel').click();
  if (width()!==initial || !label || get('locked').textContent!==label ||
      get('frames').textContent!==frames || get('panel').ariaExpanded!=='true')
    throw Error('panel lost camera history or lock');
  get('import').click();
  get('closeImport').click();
  if (get('importer').open) throw Error('import close');
  parent.postMessage('desktop','*');
});
</script></html>""")
    sample.write_text('<script>window.addEventListener("message",e=>{'
                      'if(e.data==="pass") document.body.dataset.audit="passed"; '
                      'else if(e.data==="desktop") document.body.dataset.desktop="passed"; '
                      'else document.body.dataset.failure=e.data})</script>' +
                      '<iframe width="360" height="1600" srcdoc="' + html.escape(inner, quote=True) +
                      '"></iframe><iframe width="1280" height="1280" srcdoc="' +
                      html.escape(desktop, quote=True) + '"></iframe>', encoding="utf-8")
    proc = subprocess.run([chrome, "--headless", "--disable-background-networking",
                           "--no-first-run", "--disable-sync", f"--user-data-dir={tmp}/profile",
                           "--window-size=390,980", "--virtual-time-budget=18000",
                           "--dump-dom", sample.as_uri()], capture_output=True, timeout=45)
    if (proc.returncode or b'data-audit="passed"' not in proc.stdout or
            b'data-desktop="passed"' not in proc.stdout or b'data-failure="' in proc.stdout):
        failure = proc.stdout.split(b'data-failure="',1)
        detail = failure[1].split(b'"',1)[0] if len(failure)>1 else proc.stderr[-700:]
        raise RuntimeError("HTML smoke test failed. " + detail.decode(errors="replace"))
    print("Chrome: responsive viewport, drag gestures, leaders, locks, GeoJSON, scenes, strategy switch and 33-frame pan/zoom replays passed")

    if args.preview:
        output = Path(tmp) / "japan.png"
        subprocess.run([chrome, "--headless", "--disable-background-networking",
                        "--no-first-run", "--disable-sync", f"--user-data-dir={tmp}/profile",
                        "--window-size=1340,1090", "--force-device-scale-factor=1",
                        "--hide-scrollbars", "--virtual-time-budget=1500",
                        f"--screenshot={output}", Path("_build/LabelFlow.html").resolve().as_uri()],
                       check=True, timeout=45, capture_output=True)
        shutil.copyfile(output, "_build/japan.png")
        print("Rendered _build/japan.png")
