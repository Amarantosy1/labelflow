const $ = id => document.getElementById(id);
const plot = $('plot'), pan = $('pan'), mode = $('mode'), remember = $('remember');
const reasons = {outside:'越界', obstacle:'禁放区', marker:'遮挡点位', mixed:'多重限制', conflict:'标签冲突'};
let key = 'harbor', plan, fresh, timer, drag;
let counts, steps;
function svg(tag, attrs, text, parent = plot) {
  const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
  for (const [name, value] of Object.entries(attrs)) node.setAttribute(name, value);
  if (text != null) node.textContent = text;
  parent.appendChild(node);
  return node;
}
function draw(scene, dx) {
  const {width, height, points, obstacles} = scene;
  plot.setAttribute('viewBox', [0, 0, width, height].join(' '));
  plot.replaceChildren();
  const grid = svg('pattern', {id:'dots', width:12, height:12, patternUnits:'userSpaceOnUse'});
  svg('circle', {cx:3, cy:3, r:.65, fill:'#d5e1dc'}, null, grid);
  const stripe = svg('pattern', {id:'stripes', width:5, height:5, patternUnits:'userSpaceOnUse'});
  svg('rect', {width:5, height:5, fill:'#eaf0ee'}, null, stripe);
  svg('path', {d:'M0 5L5 0', stroke:'#bccbc6','stroke-width':.7}, null, stripe);
  svg('rect',{width,height,fill:'#f9fcfa'});
  if (key === 'harbor') {
    const coast = svg('g',{transform:'translate(' + dx + ' 0)'});
    svg('path',{d:'M300 -10L356 32 388 20 429 55 459 57 447 90 403 105 409 120 375 131 383 165 354 185 380 212 350 232 320 228 304 253 336 281 320 330H600V-10Z',fill:'#d8eee7',stroke:'#bcdad1'}, null, coast);
    svg('path',{d:'M-90 220L130 90 300 94 360 64M80 -20L189 130 240 300M60 320L180 148 310 128 380 180M140 10L280 120 342 220M20 150L190 236 310 230',fill:'none',stroke:'#e9efec','stroke-width':5}, null, coast);
    svg('path',{d:'M384 160Q434 170 490 81M390 170Q429 238 490 268',fill:'none',stroke:'#98c6ba','stroke-dasharray':'4 4'}, null, coast);
  }
  svg('rect',{width,height,fill:'url(#dots)'});
  for (const r of obstacles) {
    svg('rect',{x:r.x,y:r.y,width:r.w,height:r.h,rx:2,fill:'url(#stripes)',stroke:'#99ada6'});
  }
  const placed = new Map(plan.placed.map(p => [p.id,p]));
  const hidden = new Map(plan.hidden.map(p => [p.id,reasons[p.reason]]));
  for (const p of points) {
    const label = placed.get(p.id);
    if (label) {
      const {x,y,w,h} = label.rect;
      const endX = Math.max(x,Math.min(x+w,p.x)), endY = Math.max(y,Math.min(y+h,p.y));
      svg('path',{d:'M'+p.x+' '+p.y+'L'+endX+' '+endY,stroke:'#398b77','stroke-width':1});
      svg('rect',{x:x+.5,y:y+.5,width:w-1,height:h-1,rx:4,fill:'white',stroke:'#c4d6cf','stroke-width':.75});
      const labelNode = svg('text',{x:x+w/2,y:y+h/2,'font-size':key==='harbor'?11:10,'font-weight':550,
        'text-anchor':'middle','dominant-baseline':'central',fill:'#1b3931'},p.text);
      if (labelNode.getComputedTextLength() > w - 5) {
        labelNode.setAttribute('textLength',w-5);
        labelNode.setAttribute('lengthAdjust','spacingAndGlyphs');
      }
    }
    const marker = svg('circle',{cx:p.x,cy:p.y,r:3.4,fill:label?'#16765f':'white',
      stroke:label?'white':'#192926','stroke-width':1.4});
    svg('title',{},p.text+' · '+(label?.anchor || hidden.get(p.id)),marker);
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
function render(resetHistory = false) {
  const dx = Number(pan.value), src = scenes[key];
  const points = src.points.map(p => ({...p,x:p.x+dx})).filter(p => p.x>=0 && p.x<src.width);
  const scene = {...src,points}, input = JSON.stringify(scene);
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
  draw(scene,dx);
  $('offset').textContent = dx + ' px';
  $('size').textContent = src.width + ' × ' + src.height + ' px';
  $('visible').textContent = plan.visible;
  $('total').textContent = '/ ' + plan.total;
  $('fill').style.width = (100*plan.visible/Math.max(plan.total,1)) + '%';
  $('baseline').textContent = '同一视口固定右侧可显示 ' + run(input,'right').visible + ' 个';
  $('hiddenCount').textContent = plan.hidden.length + ' 个';
  $('list').replaceChildren();
  for (const h of plan.hidden) {
    const item = document.createElement('li'), reason = document.createElement('span');
    item.textContent = points.find(p => p.id === h.id).text;
    reason.textContent = reasons[h.reason];
    item.append(reason);
    $('list').append(item);
  }
  if (!plan.hidden.length) $('list').textContent = '所有标签均已显示';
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
  stop();
  pan.value = 0;
  render(true);
}
for (const button of document.querySelectorAll('[data-scene]')) button.onclick = () => {
  key = button.dataset.scene;
  for (const tab of document.querySelectorAll('[data-scene]')) tab.setAttribute('aria-pressed',tab===button);
  reset();
};
mode.onchange = () => {
  remember.disabled = mode.value === 'right';
  stop();
  render(true);
};
remember.onchange = () => { stop(); render(true); };
pan.oninput = () => { stop(); render(); };
$('reset').onclick = reset;
$('play').onclick = () => {
  if (timer) return stop();
  reset();
  $('play').textContent = '停止回放';
  timer = setInterval(() => {
    pan.value = -5*Math.min(steps+1,31-steps);
    render();
    if (steps === 32) stop();
  },140);
};
plot.onpointerdown = e => {
  if (!e.isPrimary || e.button !== 0) return;
  stop();
  drag = {x:e.clientX,dx:Number(pan.value)};
  plot.setPointerCapture(e.pointerId);
};
plot.onpointermove = e => {
  if (!drag || !e.isPrimary) return;
  const old = pan.value;
  pan.value = Math.round(drag.dx+(e.clientX-drag.x)*scenes[key].width/plot.clientWidth);
  if (pan.value !== old) render();
};
plot.onlostpointercapture = () => { drag = null; };
$('download').onclick = () => {
  const url = URL.createObjectURL(new Blob([JSON.stringify(plan,null,2)],{type:'application/json'}));
  const link = document.createElement('a');
  link.href = url;
  link.download = key+'-'+mode.value+'.json';
  link.click();
  setTimeout(() => URL.revokeObjectURL(url),1000);
};
reset();
