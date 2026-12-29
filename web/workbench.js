const $ = id => document.getElementById(id);
const plot = $('plot'), pan = $('pan'), mode = $('mode'), remember = $('remember');
const reasons = {outside:'越界', obstacle:'禁放区', marker:'遮挡点位', mixed:'多重限制', conflict:'标签冲突', locked:'锁定位受阻'};
let key = 'japan', plan, timer, drag;
let counts, steps, diagramY=0, protection = 'all';
const japan = prepareMap(region,project_geo);
let earth = japan, cities, imported;
const mobile = matchMedia('(max-width:767px)');
let view, mapLayer, zoom = 1, focus = '';
const help = $('help').textContent;
const isMap = () => key === 'japan' || key === 'custom';
const locksByMap = {japan:new Map(),custom:new Map()};
const mapLocks = () => locksByMap[key];
const routed = strategy => strategy==='dense' || strategy==='joint';
const canLock = () => isMap() && routed(mode.value);
const modes = {map:'joint',example:'repair'};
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
  stop();
  const before=zoom;
  zoom = Math.max(1,Math.min(6,value));
  if (isMap()) return moveMap(view.x,view.y);
  const src=scenes[key];
  setDiagramOffset(Number(pan.value)*zoom/before,diagramY*zoom/before,src);
  render();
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
// Expanding the canvas changes its CSS scale only. Keep the logical camera,
// history and pins intact. Mobile always keeps all controls in reading order.
let collapsed=false;
function positionPanels() {
  const hide=collapsed && !mobile.matches;
  $('inspector').hidden=hide;
  $('panel').setAttribute('aria-expanded',String(!hide));
  $('panel').title=hide?'展开侧栏':'收起侧栏';
  $('panel').setAttribute('aria-label',$('panel').title);
  if (mobile.matches) plot.after($('protection'));
  else $('settings').after($('protection'));
}
positionPanels();
$('panel').onclick=()=>{
  cancelDrag();
  collapsed=!collapsed;
  positionPanels();
};
mobile.onchange = () => {
  positionPanels();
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
  // Keep airport symbols above connectors, even when a leader crosses
  // the edge of a terminal near its source point.
  const airports = svg('g',{class:'airports'},null,mapLayer);
  for (const {point,code,name} of base.airports) {
    const g = svg('g',{class:'airport',transform:'translate('+point+')'},null,airports);
    svg('title',{},[name,code].filter(Boolean).join(' · '),g);
    svg('circle',{r:6.5,fill:'#79589a',stroke:'white','stroke-width':1},null,g);
    svg('path',{d:'M0 -4V4 M-3 1L0 -1L3 1 M-1.5 4L0 3L1.5 4',transform:'rotate(35)',
      fill:'none',stroke:'white','stroke-width':1.25,'stroke-linecap':'round'},null,g);
  }
  const c = cities.get(focus);
  const degree = (n,pos,neg) => Math.abs(n).toFixed(3)+'°'+(n<0?neg:pos);
  $('loc').textContent = c ? degree(c.coordinates[1],'N','S')+'  '+degree(c.coordinates[0],'E','W')
    : earth.cities.length+(key === 'custom' ? ' 个点位' : ' 个城市点');
}
function attributes(node,attrs) {
  for (const [name,value] of Object.entries(attrs)) node.setAttribute(name,value);
}
function svg(tag, attrs, text, parent = plot) {
  const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
  attributes(node,attrs);
  if (text != null) node.textContent = text;
  parent.appendChild(node);
  return node;
}
function hiddenReason(h) {
  return isMap() && h.reason==='obstacle' ? '地物保护区' : reasons[h.reason];
}
function reservation(id,site) {
  return site ? {id,anchor:site.anchor,gap:site.gap} : {id};
}
function toggleLock(id) {
  if (!canLock() || !cities.has(id)) return;
  stop();
  const locks=mapLocks();
  if (!locks.delete(id)) locks.set(id,reservation(id,plan.placed.find(s=>s.id===id)));
  render(true);
}
$('lockFocus').onclick=()=>toggleLock(focus);
$('clearLocks').onclick=()=>{
  stop();
  mapLocks().clear();
  render(true);
};
function showLocks(placed,hidden) {
  const locks=mapLocks();
  const enabled=canLock();
  $('lockbar').hidden=!isMap() || (!enabled && !locks.size);
  $('locked').replaceChildren();
  $('lockFocus').hidden=!enabled || !focus;
  $('clearLocks').hidden=!enabled || !locks?.size;
  if ($('lockbar').hidden) return;
  $('lockHint').textContent=!enabled ? '锁定暂停 · 密集布局或联合换位可恢复' :
    locks.size ? '已锁定 '+locks.size : focus ? '点标签可锁定' : '点击标签锁定位置，再点一次解锁';
  if (!enabled) return;
  $('lockFocus').textContent=locks.has(focus)?'解锁当前':'锁定当前';
  for (const [id,lock] of locks) {
    const site=placed.get(id);
    // A pin on a hidden point becomes exact on its first successful frame.
    if (!lock.anchor && site) locks.set(id,reservation(id,site));
    const label=cities.get(id).name;
    const state=site?'':hidden.has(id)?'受阻':'视口外';
    const button=document.createElement('button');
    button.className=site?'':hidden.has(id)?'blocked':'away';
    button.textContent=label+(state?' · '+state:'')+' ×';
    button.title=site?label+' · '+site.anchor+' / '+site.gap+' px':label+' · '+state;
    button.setAttribute('aria-label','解锁 '+label);
    button.onclick=()=>toggleLock(id);
    $('locked').append(button);
  }
  plan.locks=[...locks.values()];
}
// Reuse text nodes and keep a single entrance clock per visible ID. Moving
// the label or rebuilding the backdrop must not restart its fade.
const reducedMotion=matchMedia('(prefers-reduced-motion: reduce)');
let captions=new Map();
function draw(scene, dx, base, affected, gains) {
  if (!steps) captions.clear();
  const nextCaptions=new Map(), measure=[];
  const now=performance.now();
  const fade=steps && remember.checked && !remember.disabled && !reducedMotion.matches;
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
  else {
    svg('rect',{width,height,fill:'url(#dots)'});
    mapLayer=svg('g',{class:'diagram-layer'});
  }
  if (key === 'harbor') {
    const coast = svg('g',{transform:'translate('+(dx+(1-zoom)*width/2)+' '+(diagramY+(1-zoom)*height/2)+') scale('+zoom+')'},null,mapLayer);
    svg('path',{d:'M300 -10L356 32 388 20 429 55 459 57 447 90 403 105 409 120 375 131 383 165 354 185 380 212 350 232 320 228 304 253 336 281 320 330H600V-10Z',fill:'#d8eee7',stroke:'#bcdad1'}, null, coast);
    svg('path',{d:'M-90 220L130 90 300 94 360 64M80 -20L189 130 240 300M60 320L180 148 310 128 380 180M140 10L280 120 342 220M20 150L190 236 310 230',fill:'none',stroke:'#e9efec','stroke-width':5}, null, coast);
    svg('path',{d:'M384 160Q434 170 490 81M390 170Q429 238 490 268',fill:'none',stroke:'#98c6ba','stroke-dasharray':'4 4'}, null, coast);
  }
  for (const r of base ? [] : obstacles) {
    svg('rect',{x:r.x,y:r.y,width:r.w,height:r.h,rx:2,fill:'url(#stripes)',stroke:'#99ada6'});
  }
  const layer = mapLayer;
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
  showLocks(placed,hidden);
  const target = base && cities.get(focus);
  $('focusName').hidden = !target;
  if (target) {
    const state = placed.has(focus) ? '已标注' : '未标注 · '+hidden.get(focus);
    $('focusName').textContent = target.name+' · '+state;
    if (!placed.has(focus)) $('loc').textContent = state+'　'+$('loc').textContent;
  }
  const connectors = svg('g',{class:'connectors','pointer-events':'none'},null,layer);
  if (base) layer.insertBefore(connectors,layer.querySelector('.airports'));
  for (const p of points) {
    const label = placed.get(p.id);
    const selected = isMap() && focus === p.id;
    const extra = gains.has(p.id);
    const pinned = canLock() && mapLocks().has(p.id);
    if (label) {
      const {x,y,w,h} = label.rect;
      const endX = label.leader?.x2 ?? Math.max(x,Math.min(x+w,p.x));
      const endY = label.leader?.y2 ?? Math.max(y,Math.min(y+h,p.y));
      const long=label.gap>6;
      const d='M'+p.x+' '+p.y+'L'+endX+' '+endY;
      const link=svg('g',{},null,connectors);
      if (long) svg('path',{d,stroke:'white','stroke-width':3,opacity:.8},null,link);
      svg('path',{d,class:long?'leader':'stub',stroke:pinned?'#3755a3':long?'#177562':'#398b77',
        'stroke-width':long?1.4:1},null,link);
      const conflict = affected?.has(p.id);
      let item=captions.get(p.id);
      if (!item) {
        const group=svg('g',{},null,layer);
        const title=svg('title',{},'',group);
        const rect=svg('rect',{width:w-1,height:h-1,rx:4},null,group);
        const text=svg('text',{'font-size':isMap()?14:key==='harbor'?11:10,'font-weight':550,
          'text-anchor':'middle','dominant-baseline':'central'},p.text,group);
        if (canLock()) group.dataset.label=p.id;
        item={group,title,rect,text,start:fade?now:null};
        measure.push([text,w-5]);
      } else {
        layer.append(item.group);
      }
      nextCaptions.set(p.id,item);
      const {group,title,rect,text}=item;
      const cls=(canLock()?'lockable':'caption')+(pinned?' pinned':'');
      group.setAttribute('class',cls);
      title.textContent=(canLock()?(pinned?'解锁 ':'锁定 '):'')+p.text+' · '+label.anchor+' / '+(label.gap??6)+' px';
      attributes(rect,{x:x+.5,y:y+.5,
        class:conflict?'over-feature':'label',fill:pinned?'#374e94':selected?'#16765f':conflict?'#fff2dd':extra?'#d6f7e8':'white',
        stroke:conflict?'#c26821':pinned?'#283f84':selected?'#104a3d':extra?'#23836a':'#c4d6cf','stroke-width':conflict?1.5:.75});
      attributes(text,{x:x+w/2,y:y+h/2,fill:pinned||selected?'white':'#1b3931'});
      // Never retain an old, now-invalid box. Only new arrivals fade in.
      if (item.start!==null && (!fade || pinned || selected || now-item.start>=180)) item.start=null;
      if (item.start!==null) {
        const delay=(item.start-now)+'ms';
        for (const node of [group,link]) {
          node.classList.add('entering');
          node.style.animationDelay=delay;
        }
      }
    }
    if (selected) svg('circle',{cx:p.x,cy:p.y,r:7,fill:'none',stroke:'#16765f','stroke-width':2},null,layer);
    const marker = svg('circle',{cx:p.x,cy:p.y,r:3.4,fill:!label?'white':pinned?'#374e94':'#16765f',
      stroke:pinned&&!label?'#c26821':label?'white':'#192926','stroke-width':1.4},null,layer);
    const city = isMap() && cities.get(p.id);
    const name = city ? p.text+(city.en?' · '+city.en:'')+' · '+city.coordinates.join(', ') : p.text;
    svg('title',{},name+' · '+(label?.anchor || hidden.get(p.id)),marker);
    if (city) {
      marker.classList.add('pin');
      marker.dataset.city = p.id;
    }
  }
  captions=nextCaptions;
  // Batch layout reads before applying text fitting.
  const wide=measure.filter(([text,max])=>text.getComputedTextLength()>max);
  for (const [text,max] of wide) attributes(text,{textLength:max,lengthAdjust:'spacingAndGlyphs'});
}
function run(input, strategy, previous) {
  const history=previous ? JSON.stringify(previous) : '';
  const locks=routed(strategy) && isMap() ? [...mapLocks().values()] : [];
  const solveLocked = strategy==='joint' ? place_joint_locked : place_locked;
  const result = JSON.parse(previous ? track(input,strategy,history,JSON.stringify(locks)) : locks.length ? solveLocked(input,JSON.stringify(locks),history)
    : place(input,strategy,history));
  if (result.error) throw Error(result.error);
  return result;
}
function updateStats(scene,next,nextPlan,resetHistory) {
  if (resetHistory) counts=[motionStats(),motionStats()];
  counts[0].add(scene,next);
  counts[1].add(scene,nextPlan);
  const [plain,current]=counts.map(item=>item.totals);
  steps=current.frames-1;
  $('frames').textContent=current.frames+' 帧';
  const active=remember.checked && !remember.disabled;
  $('currentStats').cells[0].textContent=active?'跟随':'当前';
  for (const [row,t] of [[$('staticStats'),plain],[$('currentStats'),current]]) {
    row.cells[1].textContent=steps?t.jumps:'—';
    row.cells[2].textContent=steps>1?t.flashes:'—';
    row.cells[3].textContent=steps?t.toggles:'—';
    row.cells[4].textContent=t.common?(t.pixels/t.common).toFixed(2)+' px':'—';
  }
  const ratio=t=>t.turns+'/'+t.common;
  $('status').textContent=steps ? '方向变化 · 当前 '+ratio(current)+'，独立布局 '+ratio(plain)
    : '拖动、缩放或回放，比较同一轨迹上的标签变化。';
}
function diagramLimits(src) {
  return [Math.round((zoom-1)*src.width/2)+80,Math.round((zoom-1)*src.height/2)+60];
}
function setDiagramOffset(x,y,src) {
  const [mx,my]=diagramLimits(src);
  pan.min=-mx;
  pan.max=mx;
  pan.value=Math.round(x);
  diagramY=Math.max(-my,Math.min(my,Math.round(y)));
}
function showOffset(value) {
  pan.value = value;
  $('offset').textContent = pan.value + ' px';
}
// Show the current frame and the result of switching strategies in this
// viewport. Switching resets direction history but preserves reservations.
function compareRoutes(input) {
  const enabled=routed(mode.value);
  $('comparison').hidden=$('density').hidden=!enabled;
  const gains=new Set();
  if (!enabled) {
    $('baseline').textContent='同一视口固定右侧可显示 '+run(input,'right').visible+' 个';
    return gains;
  }
  $('baseline').textContent='点击切换 · 可见数 / 平均引线长度';
  for (const button of $('comparison').children) {
    const strategy=button.dataset.layout;
    const active=mode.value===strategy;
    const report=active ? plan : run(input,strategy);
    const length=report.placed.reduce((sum,{leader:l})=>sum+Math.hypot(l.x2-l.x1,l.y2-l.y1),0);
    const mean=report.visible ? (length/report.visible).toFixed(1)+' px' : '—';
    button.setAttribute('aria-pressed',active);
    button.querySelector('span').textContent=report.visible+' / '+mean;
    if (strategy==='dense' && !active) {
      const ids=new Set(report.placed.map(s=>s.id));
      for (const s of plan.placed) if (!ids.has(s.id)) gains.add(s.id);
    }
  }
  const count=plan.placed.filter(s=>s.gap>6).length;
  $('density').classList.toggle('gains',gains.size>0);
  $('density').textContent=(gains.size?'比密集布局新增 '+gains.size+' 个 · ':'')+'外移 '+count+' 个';
  return gains;
}
function render(resetHistory = false) {
  $('level').textContent=Math.round(zoom*100)+'%';
  $('less').disabled=zoom<=1;
  $('more').disabled=zoom>=6;
  if (isMap()) {
    // The slider and readout describe the same world translation as dragging.
    pan.min = Math.round(view.width/2 - earth.se[0]*view.scale);
    pan.max = Math.round(-view.width/2 - earth.nw[0]*view.scale);
    pan.value = view.tx - view.width/2;
  } else {
    setDiagramOffset(Number(pan.value),diagramY,scenes[key]);
    $('loc').textContent=scenes[key].points.length+' 个点位';
  }
  const dx = Number(pan.value), src = scenes[key];
  const scene = isMap() ? mapScene(earth,view) : diagramScene(src,dx,zoom,diagramY);
  const base = isMap() ? baseLayers(atlas,earth,view) : null;
  const boxes = base ? protectedBoxes(base,view,protect_features,protection!=='water') : [];
  if (base && protection!=='off') scene.obstacles = boxes;
  const {points} = scene, input = JSON.stringify(scene);
  if (isMap() && focus && !points.some(p=>p.id===focus)) {
    focus = '';
    $('jump').value = '';
  }
  const next = run(input,mode.value);
  const nextPlan = !resetHistory && remember.checked && !remember.disabled ? run(input,mode.value,plan) : next;
  updateStats(scene,next,nextPlan,resetHistory);
  plan = nextPlan;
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
  draw(scene,dx,base,affected,compareRoutes(input));
  showOffset(dx);
  $('size').textContent = scene.width + ' × ' + scene.height + ' px';
  $('visible').textContent = plan.visible;
  $('total').textContent = '/ ' + plan.total;
  const percent=100*plan.visible/Math.max(plan.total,1);
  $('fill').setAttribute('stroke-dasharray',percent+' 100');
  $('coverage').textContent=plan.total?Math.round(percent)+'%':'—';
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
      if (canLock()) {
        const reserve=document.createElement('button');
        reserve.className='reserve';
        reserve.textContent=mapLocks().has(h.id)?'解锁':'锁定';
        reserve.setAttribute('aria-label',reserve.textContent+'隐藏标签 '+name);
        reserve.onclick=()=>toggleLock(h.id);
        item.append(reserve);
      }
    } else {
      item.textContent = name;
    }
    reason.textContent = hiddenReason(h);
    item.append(reason);
    $('list').append(item);
  }
  if (!plan.hidden.length) $('list').textContent = points.length ? '所有标签均已显示' : '视口内无点位，可重置视图';
}
function stop() {
  clearInterval(timer);
  timer = null;
  $('play').classList.remove('playing');
  $('play').textContent = '回放 33 帧';
}
function reset() {
  cancelDrag();
  stop();
  zoom = 1;
  diagramY=0;
  focus = '';
  $('jump').value = '';
  setView();
  $('jump').hidden = $('protection').hidden = !isMap();
  $('less').setAttribute('aria-label',isMap()?'缩小地图':'缩小画布');
  $('more').setAttribute('aria-label',isMap()?'放大地图':'放大画布');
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
  mode.value=modes[isMap()?'map':'example'];
  remember.disabled = mode.value === 'right';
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
for (const button of $('comparison').children) {
  button.onclick=()=>{
    if (mode.value===button.dataset.layout) return;
    mode.value=button.dataset.layout;
    mode.onchange();
  };
}
mode.onchange = () => {
  modes[isMap()?'map':'example']=mode.value;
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
  $('play').classList.add('playing');
  $('play').textContent = '停止回放';
  // Reveal a clipped plot once, keeping Stop within reach on short screens.
  const top=plot.getBoundingClientRect().top;
  const bottom=$('play').getBoundingClientRect().bottom;
  if (top<0 || bottom>innerHeight) {
    window.scrollBy({top:Math.max(top-8,bottom-innerHeight+8),behavior:'instant'});
  }
  timer = setInterval(() => {
    const step=replayStep(steps+1,$('trajectory').value);
    zoom=step.zoom;
    pan.value=step.dx;
    if (isMap()) setView(-step.dx/(mobile.matches?400/760:1),0);
    render();
    if (steps === 32) stop();
  },140);
};
$('trajectory').onchange=reset;
plot.onkeydown = e => {
  if (drag) return;
  const shift = {ArrowLeft:[-40,0],ArrowRight:[40,0],ArrowUp:[0,-40],ArrowDown:[0,40]}[e.key];
  if (!shift) return;
  e.preventDefault();
  if (isMap()) return moveMap(view.x+shift[0]/view.scale,view.y+shift[1]/view.scale);
  stop();
  setDiagramOffset(Number(pan.value)-shift[0],diagramY-shift[1],scenes[key]);
  render();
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
  if (drag.diagram) {
    const [mx,my]=diagramLimits(scenes[key]);
    const x=drag.offset+dx*drag.ratio,y=diagramY+dy*drag.ratio;
    drag.next={tx:Math.max(-mx,Math.min(mx,x)),ty:Math.max(-my,Math.min(my,y))};
    drag.x+=(x-drag.next.tx)/drag.ratio;
    drag.y+=(y-drag.next.ty)/drag.ratio;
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
  const dx=drag.diagram?next.tx-drag.offset:(start.x-next.x)*start.scale;
  const dy=drag.diagram?next.ty-diagramY:(start.y-next.y)*start.scale;
  layer.setAttribute('transform','translate('+dx+' '+dy+')');
  plot.classList.add('dragging');
  showOffset(drag.diagram?Math.round(next.tx):next.tx-next.width/2);
}
plot.onpointerdown = e => {
  if (drag || !e.isPrimary || e.button !== 0) return;
  stop();
  plot.setPointerCapture(e.pointerId);
  drag = {
    id:e.pointerId, x:e.clientX, y:e.clientY, offset:Number(pan.value),
    ratio:plot.viewBox.baseVal.width/plot.getBoundingClientRect().width,
    layer:mapLayer, diagram:!isMap(), city:e.target.dataset.city,
    label:e.target.closest('[data-label]')?.dataset.label,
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
  const {diagram,moved,city,label,start,next} = drag;
  cancelDrag();
  if (diagram) {
    if (moved) {
      setDiagramOffset(next.tx,next.ty,scenes[key]);
      render();
    }
    return;
  }
  if (!moved && label) return toggleLock(label);
  if (!moved && city) return locate(city);
  if (next.tx !== start.tx || next.ty !== start.ty) moveMap(next.x,next.y);
};
plot.onlostpointercapture = plot.onpointercancel = e => {
  if (drag?.id === e.pointerId && (e.type === 'pointercancel' || e.target === plot)) cancelDrag();
};
window.addEventListener('blur',cancelDrag);
$('download').onclick = () => {
  const report={...plan,motion:{strategy:mode.value,tracking:remember.checked&&!remember.disabled,
    independent:counts[0].totals,current:counts[1].totals}};
  const url = URL.createObjectURL(new Blob([JSON.stringify(report,null,2)],{type:'application/json'}));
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
$('closeImport').onclick = $('cancel').onclick = () => dialog.close();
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
    locksByMap.custom.clear();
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
