const $ = id => document.getElementById(id);
const plot = $('plot'), pan = $('pan'), mode = $('mode'), remember = $('remember');
const reasons = {outside:'越界', obstacle:'禁放区', marker:'遮挡点位', mixed:'多重限制', conflict:'标签冲突'};
let key = 'japan', plan, fresh, timer, drag;
let counts, steps, protection = 'all';
const japan = prepareMap(region,project_geo);
let earth = japan, cities, imported;
const mobile = matchMedia('(max-width:767px)');
let view, mapLayer, zoom = 1, focus = '';
const help = $('help').textContent;
const isMap = () => key === 'japan' || key === 'custom';
function setMap(map) {
  earth = map;
  cities = new Map(earth.cities.map(c=>[c.id,c]));
  const title = key === 'custom' ? '定位点位' : '定位城市';
  $('jump').setAttribute('aria-label',title);
  $('jump').replaceChildren(new Option(title,''));
  for (const c of earth.cities) {
    $('jump').add(new Option(c.en ? c.name+' · '+c.en : c.name, c.id));
  }
}
function setView(x=0, y=0) {
  view = camera(earth, mobile.matches?400:760, mobile.matches?390:480, zoom, x, y);
}
function moveMap(x,y) {
  stop();
  setView(x,y);
  render();
}
function setZoom(value) {
  zoom = Math.max(1,Math.min(6,value));
  moveMap(view.x,view.y);
}
function locate(id) {
  const c = cities.get(id);
  if (!c) return reset();
  focus = c.id;
  $('jump').value = focus;
  zoom = 4;
  moveMap(c.x,c.y);
}
$('jump').onchange = () => locate($('jump').value);
$('less').onclick = () => setZoom(zoom/1.5);
$('more').onclick = () => setZoom(zoom*1.5);
$('home').onclick = () => reset();
function positionProtection() {
  if (mobile.matches) plot.after($('protection'));
  else $('baseline').parentElement.after($('protection'));
}
positionProtection();
mobile.onchange = () => {
  positionProtection();
  if (isMap()) reset();
};
function geography(v,base) {
  const water = '#d7ecf4';
  svg('rect',{width:v.width,height:v.height,fill:water});
  mapLayer = svg('g',{'class':'map-layer'});
  const path = pts => 'M'+pts.join('L');
  const drawAreas = (polys,fill,stroke) => {
    const d = polys.map(poly=>poly.map(p=>path(p)+'Z').join('')).join('');
    if (d) svg('path',{d,fill,stroke,'fill-rule':'evenodd','stroke-width':.9},null,mapLayer);
  };
  drawAreas(base.land,'#faf8ed','#9dbebc');
  drawAreas(base.lakes,water,'#67aecb');
  const line = (lines,style) => {
    if (lines.length) svg('path',{d:lines.map(path).join(''),fill:'none',
      'stroke-linejoin':'round','stroke-linecap':'round',...style},null,mapLayer);
  };
  line(base.rivers,{class:'river',stroke:'#62acca','stroke-width':1.6});
  line(base.rails,{class:'rail',stroke:'#c09972','stroke-width':1.2,'stroke-dasharray':'4 3'});
  for (const {point,code,name} of base.airports) {
    const g = svg('g',{class:'airport',transform:'translate('+point+')'},null,mapLayer);
    svg('title',{},[name,code].filter(Boolean).join(' · '),g);
    svg('circle',{r:6.5,fill:'#79589a',stroke:'white','stroke-width':1},null,g);
    svg('path',{d:'M0 -4V4 M-3 1L0 -1L3 1 M-1.5 4L0 3L1.5 4',transform:'rotate(35)',
      fill:'none',stroke:'white','stroke-width':1.25,'stroke-linecap':'round'},null,g);
  }
  $('level').textContent = Math.round(zoom*100)+'%';
  $('less').disabled = zoom<=1;
  $('more').disabled = zoom>=6;
  const c = cities.get(focus);
  const degree = (n,pos,neg) => Math.abs(n).toFixed(3)+'°'+(n<0?neg:pos);
  $('loc').textContent = c ? degree(c.coordinates[1],'N','S')+'  '+degree(c.coordinates[0],'E','W')
    : earth.cities.length+(key === 'custom' ? ' 个点位' : ' 个城市点');
}
function svg(tag, attrs, text, parent = plot) {
  const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
  for (const [name, value] of Object.entries(attrs)) node.setAttribute(name, value);
  if (text != null) node.textContent = text;
  parent.appendChild(node);
  return node;
}
function hiddenReason(h) {
  return isMap() && h.reason==='obstacle' ? '地物保护区' : reasons[h.reason];
}
function draw(scene, dx, base, affected) {
  const {width, height, points, obstacles} = scene;
  plot.setAttribute('viewBox', [0, 0, width, height].join(' '));
  plot.replaceChildren();
  const grid = svg('pattern', {id:'dots', width:12, height:12, patternUnits:'userSpaceOnUse'});
  svg('circle', {cx:3, cy:3, r:.65, fill:'#d5e1dc'}, null, grid);
  const stripe = svg('pattern', {id:'stripes', width:5, height:5, patternUnits:'userSpaceOnUse'});
  svg('rect', {width:5, height:5, fill:'#eaf0ee'}, null, stripe);
  svg('path', {d:'M0 5L5 0', stroke:'#bccbc6','stroke-width':.7}, null, stripe);
  svg('rect',{width,height,fill:'#f9fcfa'});
  if (isMap()) geography(view,base);
  if (key === 'harbor') {
    const coast = svg('g',{transform:'translate(' + dx + ' 0)'});
    svg('path',{d:'M300 -10L356 32 388 20 429 55 459 57 447 90 403 105 409 120 375 131 383 165 354 185 380 212 350 232 320 228 304 253 336 281 320 330H600V-10Z',fill:'#d8eee7',stroke:'#bcdad1'}, null, coast);
    svg('path',{d:'M-90 220L130 90 300 94 360 64M80 -20L189 130 240 300M60 320L180 148 310 128 380 180M140 10L280 120 342 220M20 150L190 236 310 230',fill:'none',stroke:'#e9efec','stroke-width':5}, null, coast);
    svg('path',{d:'M384 160Q434 170 490 81M390 170Q429 238 490 268',fill:'none',stroke:'#98c6ba','stroke-dasharray':'4 4'}, null, coast);
  }
  if (!isMap()) svg('rect',{width,height,fill:'url(#dots)'});
  for (const r of base ? [] : obstacles) {
    svg('rect',{x:r.x,y:r.y,width:r.w,height:r.h,rx:2,fill:'url(#stripes)',stroke:'#99ada6'});
  }
  const layer = isMap() ? mapLayer : plot;
  // Keep incoming points attached to the land while the viewport moves.
  // They join the solver only on release, when their new bounds are known.
  if (isMap()) {
    const incoming = svg('g',{'class':'incoming',fill:'white',stroke:'#192926','stroke-width':1.4},null,layer);
    const visible = new Set(points.map(p=>p.id));
    for (const c of earth.cities) {
      if (!visible.has(c.id)) svg('circle',{
        cx:Math.round(c.x*view.scale)+view.tx, cy:Math.round(c.y*view.scale)+view.ty, r:3.4,
      },null,incoming);
    }
  }
  const placed = new Map(plan.placed.map(p => [p.id,p]));
  const hidden = new Map(plan.hidden.map(p => [p.id,hiddenReason(p)]));
  const target = base && cities.get(focus);
  $('focusName').hidden = !target;
  if (target) {
    const state = placed.has(focus) ? '已标注' : '未标注 · '+hidden.get(focus);
    $('focusName').textContent = target.name+' · '+state;
    if (!placed.has(focus)) $('loc').textContent = state+'　'+$('loc').textContent;
  }
  for (const p of points) {
    const label = placed.get(p.id);
    const selected = isMap() && focus === p.id;
    if (label) {
      const {x,y,w,h} = label.rect;
      const endX = Math.max(x,Math.min(x+w,p.x)), endY = Math.max(y,Math.min(y+h,p.y));
      svg('path',{d:'M'+p.x+' '+p.y+'L'+endX+' '+endY,stroke:'#398b77','stroke-width':1},null,layer);
      const conflict = affected?.has(p.id);
      svg('rect',{x:x+.5,y:y+.5,width:w-1,height:h-1,rx:4,
        class:conflict?'over-feature':'label',fill:selected?'#16765f':conflict?'#fff2dd':'white',
        stroke:conflict?'#c26821':selected?'#104a3d':'#c4d6cf','stroke-width':conflict?1.5:.75},null,layer);
      const labelNode = svg('text',{x:x+w/2,y:y+h/2,'font-size':isMap()?14:key==='harbor'?11:10,'font-weight':550,
        'text-anchor':'middle','dominant-baseline':'central',fill:selected?'white':'#1b3931'},p.text,layer);
      if (labelNode.getComputedTextLength() > w - 5) {
        labelNode.setAttribute('textLength',w-5);
        labelNode.setAttribute('lengthAdjust','spacingAndGlyphs');
      }
    }
    if (selected) svg('circle',{cx:p.x,cy:p.y,r:7,fill:'none',stroke:'#16765f','stroke-width':2},null,layer);
    const marker = svg('circle',{cx:p.x,cy:p.y,r:3.4,fill:label?'#16765f':'white',
      stroke:label?'white':'#192926','stroke-width':1.4},null,layer);
    const city = isMap() && cities.get(p.id);
    const name = city ? p.text+(city.en?' · '+city.en:'')+' · '+city.coordinates.join(', ') : p.text;
    svg('title',{},name+' · '+(label?.anchor || hidden.get(p.id)),marker);
    if (city) {
      marker.classList.add('pin');
      marker.dataset.city = p.id;
    }
  }
}
function run(input, strategy, previous) {
  const result = JSON.parse(place(input, strategy, previous ? JSON.stringify(previous) : ''));
  if (result.error) throw Error(result.error);
  return result;
}
function tally(i, before, after) {
  const prior = new Map(before.placed.map(p => [p.id,p.anchor]));
  for (const p of after.placed) {
    if (!prior.has(p.id)) continue;
    counts[i].common++;
    if (prior.get(p.id) !== p.anchor) counts[i].changed++;
  }
}
function showOffset(value) {
  pan.value = value;
  $('offset').textContent = pan.value + ' px';
}
function render(resetHistory = false) {
  if (isMap()) {
    // The slider and readout describe the same world translation as dragging.
    pan.min = Math.round(view.width/2 - earth.se[0]*view.scale);
    pan.max = Math.round(-view.width/2 - earth.nw[0]*view.scale);
    pan.value = view.tx - view.width/2;
  } else {
    pan.min = -80;
    pan.max = 80;
  }
  const dx = Number(pan.value), src = scenes[key];
  const scene = isMap() ? mapScene(earth,view) : {...src,points:
    src.points.map(p => ({...p,x:p.x+dx})).filter(p => p.x>=0 && p.x<src.width)};
  const base = isMap() ? baseLayers(atlas,earth,view) : null;
  const boxes = base ? protectedBoxes(base,view,protect_features,protection!=='water') : [];
  if (base && protection!=='off') scene.obstacles = boxes;
  const {points} = scene, input = JSON.stringify(scene);
  if (isMap() && focus && !points.some(p=>p.id===focus)) {
    focus = '';
    $('jump').value = '';
  }
  const next = run(input,mode.value);
  const nextPlan = !resetHistory && remember.checked ? run(input,mode.value,plan) : next;
  if (resetHistory) {
    counts = [{changed:0,common:0},{changed:0,common:0}];
    steps = 0;
  } else {
    tally(0,fresh,next);
    tally(1,plan,nextPlan);
    steps++;
  }
  plan = nextPlan;
  fresh = next;
  const affected = base ? affectedLabels(plan,boxes) : null;
  if (base) {
    const off = protection==='off';
    const baseline = off ? plan : run(JSON.stringify({...scene,obstacles:[]}),mode.value);
    const before = off ? affected.size : affectedLabels(baseline,boxes).size;
    $('impact').textContent = '压盖 '+(off?'':before+' → ')+affected.size;
    $('impact').classList.toggle('warn',affected.size>0);
    $('impactNote').textContent = off
      ? '橙框标出进入机场、水系或铁路保护区的标签。'
      : '保护机场、河湖'+(protection==='all'?'和铁路':'')+'。同视口关闭避让时，独立布局可见 '+baseline.visible+' 个。';
  }
  draw(scene,dx,base,affected);
  showOffset(dx);
  $('size').textContent = scene.width + ' × ' + scene.height + ' px';
  $('visible').textContent = plan.visible;
  $('total').textContent = '/ ' + plan.total;
  $('fill').style.width = (100*plan.visible/Math.max(plan.total,1)) + '%';
  $('baseline').textContent = '同一视口固定右侧可显示 ' + run(input,'right').visible + ' 个';
  $('hiddenCount').textContent = plan.hidden.length + ' 个';
  $('list').replaceChildren();
  const names = new Map(points.map(p => [p.id,p.text]));
  for (const h of plan.hidden) {
    const item = document.createElement('li'), reason = document.createElement('span');
    const name = names.get(h.id);
    if (isMap()) {
      const button = document.createElement('button');
      button.textContent = name + ' ↗';
      button.setAttribute('aria-label','定位 '+name);
      button.onclick = () => locate(h.id);
      item.append(button);
    } else {
      item.textContent = name;
    }
    reason.textContent = hiddenReason(h);
    item.append(reason);
    $('list').append(item);
  }
  if (!plan.hidden.length) $('list').textContent = points.length ? '所有标签均已显示' : '视口内无点位，可重置视图';
  const ratio = c => c.changed + '/' + c.common;
  $('status').textContent = steps ? '方向变化 · 当前 ' + ratio(counts[1]) + '，独立布局 ' + ratio(counts[0])
    : '回放可对比连续可见标签的换向次数。';
}
function stop() {
  clearInterval(timer);
  timer = null;
  $('play').textContent = '回放 33 帧';
}
function reset() {
  cancelDrag();
  stop();
  zoom = 1;
  focus = '';
  $('jump').value = '';
  setView();
  $('tools').hidden = $('protection').hidden = !isMap();
  $('credit').hidden = $('features').hidden = !isMap();
  $('zone').hidden = isMap() || !scenes[key].obstacles.length;
  plot.classList.toggle('map',isMap());
  $('help').textContent = key === 'custom'
    ? '离线区域底图经概化，街区尺度可能缺少细节。切换场景保留点位，刷新页面清除。'
    : key === 'japan'
    ? '拖动地图或使用方向键平移。选择城市可定位到 4 倍视图，点击初始视图返回。仅标注数据集收录的日本城市。'
    : help;
  pan.value = 0;
  render(true);
}
for (const button of document.querySelectorAll('[data-scene]')) button.onclick = () => {
  key = button.dataset.scene;
  if (isMap()) setMap(key === 'custom' ? imported : japan);
  for (const tab of document.querySelectorAll('[data-scene]')) tab.setAttribute('aria-pressed',tab===button);
  reset();
};
for (const button of document.querySelectorAll('[data-protect]')) button.onclick = () => {
  if (protection===button.dataset.protect) return;
  cancelDrag();
  stop();
  protection = button.dataset.protect;
  for (const item of document.querySelectorAll('[data-protect]')) item.setAttribute('aria-pressed',item===button);
  render(true);
};
mode.onchange = () => {
  remember.disabled = mode.value === 'right';
  stop();
  render(true);
};
remember.onchange = () => { stop(); render(true); };
function slide() {
  if (isMap()) setView(-Number(pan.value)/view.scale,view.y);
  render();
}
pan.oninput = () => { stop(); slide(); };
$('reset').onclick = reset;
$('play').onclick = () => {
  if (timer) return stop();
  reset();
  $('play').textContent = '停止回放';
  timer = setInterval(() => {
    pan.value = -5*Math.min(steps+1,31-steps);
    slide();
    if (steps === 32) stop();
  },140);
};
plot.onkeydown = e => {
  if (!isMap() || drag) return;
  const shift = {ArrowLeft:[-40,0],ArrowRight:[40,0],ArrowUp:[0,-40],ArrowDown:[0,40]}[e.key];
  if (!shift) return;
  e.preventDefault();
  moveMap(view.x+shift[0]/view.scale,view.y+shift[1]/view.scale);
};
// A gesture owns a stable SVG group. The solver and the statistics see one
// committed viewport, independent of how many pointer events the device sends.
function cancelDrag() {
  if (!drag) return;
  const current = drag;
  drag = null;
  cancelAnimationFrame(current.frame);
  current.layer?.removeAttribute('transform');
  if (current.layer) showOffset(current.offset);
  plot.classList.remove('dragging');
  if (plot.hasPointerCapture(current.id)) plot.releasePointerCapture(current.id);
}
function updateDrag(e) {
  const dx = e.clientX-drag.x, dy = e.clientY-drag.y;
  if (!drag.moved && Math.hypot(dx,dy)<3) return;
  drag.moved = true;
  if (!drag.layer) {
    const old = pan.value;
    pan.value = Math.round(drag.offset+dx*drag.ratio);
    if (pan.value !== old) render();
    return;
  }
  const start = drag.start;
  const factor = drag.ratio/start.scale;
  const x = start.x-dx*factor, y = start.y-dy*factor;
  drag.next = camera(earth,start.width,start.height,zoom,x,y);
  // Discard overshoot so reversing at an edge moves the map immediately.
  drag.x += (drag.next.x-x)/factor;
  drag.y += (drag.next.y-y)/factor;
}
function previewDrag() {
  drag.frame = 0;
  const {start,next,layer} = drag;
  const dx = (start.x-next.x)*start.scale, dy = (start.y-next.y)*start.scale;
  layer.setAttribute('transform','translate('+dx+' '+dy+')');
  plot.classList.add('dragging');
  showOffset(next.tx-next.width/2);
}
plot.onpointerdown = e => {
  if (drag || !e.isPrimary || e.button !== 0) return;
  stop();
  plot.setPointerCapture(e.pointerId);
  drag = {
    id:e.pointerId, x:e.clientX, y:e.clientY, offset:Number(pan.value),
    ratio:plot.viewBox.baseVal.width/plot.getBoundingClientRect().width,
    layer:isMap()?mapLayer:null, city:e.target.dataset.city,
    start:view, next:view, moved:false, frame:0,
  };
};
plot.onpointermove = e => {
  if (!drag || drag.id !== e.pointerId) return;
  updateDrag(e);
  if (drag.layer && drag.moved && !drag.frame) {
    drag.frame = requestAnimationFrame(previewDrag);
  }
};
plot.onpointerup = e => {
  if (!drag || drag.id !== e.pointerId) return;
  updateDrag(e);
  const {layer,moved,city,start,next} = drag;
  cancelDrag();
  if (!layer) return;
  if (!moved && city) return locate(city);
  if (next.tx !== start.tx || next.ty !== start.ty) moveMap(next.x,next.y);
};
plot.onlostpointercapture = plot.onpointercancel = e => {
  if (drag?.id === e.pointerId && (e.type === 'pointercancel' || e.target === plot)) cancelDrag();
};
window.addEventListener('blur',cancelDrag);
$('download').onclick = () => {
  const url = URL.createObjectURL(new Blob([JSON.stringify(plan,null,2)],{type:'application/json'}));
  const link = document.createElement('a');
  link.href = url;
  link.download = key+'-'+mode.value+'.json';
  link.click();
  setTimeout(() => URL.revokeObjectURL(url),1000);
};

const dialog = $('importer'), source = $('source'), file = $('file');
const maxBytes = 2 * 1024 * 1024;
let reading;
function cancelRead() {
  reading?.abort();
  reading = null;
  $('apply').disabled = false;
  source.disabled = false;
  $('problem').textContent = '';
}
$('import').onclick = () => {
  stop();
  dialog.showModal();
};
$('cancel').onclick = () => dialog.close();
dialog.onclose = cancelRead;
$('example').onclick = () => {
  cancelRead();
  file.value = '';
  source.value = sample;
  $('field').value = 'name';
};
source.oninput = () => { file.value = ''; };
file.onchange = () => {
  cancelRead();
  const selected = file.files[0];
  if (!selected) return;
  source.value = '';
  if (selected.size > maxBytes) {
    $('problem').textContent = '文件超过 2 MiB，请缩小数据范围。';
    return;
  }
  const reader = reading = new FileReader();
  $('apply').disabled = source.disabled = true;
  reader.onload = () => {
    source.value = reader.result;
    cancelRead();
  };
  reader.onerror = () => {
    cancelRead();
    $('problem').textContent = '无法读取文件，请重新选择或粘贴内容。';
  };
  reader.readAsText(selected);
};
$('importForm').onsubmit = event => {
  event.preventDefault();
  try {
    const label = $('field').value.trim();
    if (!label || !source.value.trim()) throw Error('请提供 GeoJSON 内容和标签字段。');
    if (new Blob([source.value]).size > maxBytes) throw Error('内容超过 2 MiB，请缩小数据范围。');
    const data = JSON.parse(import_geojson(source.value,label));
    if (data.error) throw Error(data.error);
    imported = prepareImported(data);
  } catch (err) {
    $('problem').textContent = '导入失败 · '+err.message;
    return;
  }
  dialog.close();
  $('custom').hidden = false;
  $('custom').click();
};
setMap(japan);
reset();
