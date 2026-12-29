// Run inside the browser smoke-test iframe. Synthetic events cannot acquire
// native pointer capture. Substitute that boundary and drive frame ticks here.
function checkPan() {
  const plot = document.getElementById('plot');
  const pan = document.getElementById('pan');
  const status = () => document.getElementById('status').textContent;
  const home = () => document.getElementById('home').click();
  const layer = () => plot.querySelector('.map-layer');
  const first = layer(), previous = status(), pin = plot.querySelector('.pin');
  const normalRAF = window.requestAnimationFrame, normalCancel = window.cancelAnimationFrame;
  const assert = (condition, message) => { if (!condition) throw Error(message); };
  const event = (type, x, y, target=plot, pointerId=3) => target.dispatchEvent(
    new PointerEvent(type,{bubbles:true,isPrimary:true,pointerId,clientX:x,clientY:y,button:0})
  );
  let captured, pending;
  plot.setPointerCapture = id => { captured = id; };
  plot.hasPointerCapture = id => captured === id;
  plot.releasePointerCapture = () => { captured = null; };
  window.requestAnimationFrame = cb => {
    assert(!pending,'pointer moves must coalesce into one preview');
    pending = cb;
    return 1;
  };
  window.cancelAnimationFrame = id => { if (id === 1) pending = null; };
  const tick = () => { const fn = pending; pending = null; fn(); };
  try {
    const label = plot.querySelector('.lockable text');
    const locked = document.getElementById('locked');
    event('pointerdown',120,110,label);
    event('pointermove',132,114);
    tick();
    event('pointercancel',132,114);
    assert(!locked.children.length,'a cancelled label drag never pins');
    const persistent = Array.from(plot.querySelectorAll('.lockable text'));
    const start = pin.getBoundingClientRect();
    event('pointerdown',130,130,pin);
    event('pointermove',129,130);
    assert(!pending && captured === 3,'tap threshold and pointer capture');
    for (let i=1; i<=10; i++) event('pointermove',130-3*i,130+i);
    event('pointerup',100,140,plot,9);
    tick();
    const dest = pin.getBoundingClientRect();
    assert(Math.abs(dest.x-start.x+30)<0.1 && Math.abs(dest.y-start.y-10)<0.1,
           'marker must follow the pointer in CSS pixels');
    assert(layer()===first && status()===previous && pan.value!=='0','preview without relayout');
    event('pointercancel',100,140);
    assert(!first.hasAttribute('transform') && pan.value==='0' && !captured,'cancel rollback');

    event('pointerdown',130,130,pin);
    event('pointermove',112,119);
    tick();
    event('pointermove',98,116);
    event('pointerup',95,115);
    const settled = pan.value;
    assert(!pending && layer()!==first && status()!==previous,'release commits and cancels preview');
    assert(document.getElementById('level').textContent==='100%','drag must not activate a pin');
    const reused=persistent.filter(t=>t.isConnected);
    assert(reused.length && !reused.some(t=>t.closest('.entering')),'continuous labels reuse their nodes without a fade');
    const finalStatus = status();
    home();
    event('pointerdown',130,130);
    event('pointerup',95,115);
    assert(pan.value===settled && status()===finalStatus,'same result regardless of event count');

    home();
    event('pointerdown',100,100);
    event('pointermove',2000,100);
    tick();
    const edge = Number(pan.value);
    event('pointermove',1990,100);
    tick();
    assert(Number(pan.value)<edge,'no dead zone after overshooting the edge');
    event('lostpointercapture',1990,100);
    assert(pan.value==='0' && !pending,'lost capture rollback');
    event('pointerdown',140,140,plot.querySelector('.pin'));
    event('pointerup',140,140);
    assert(document.getElementById('level').textContent==='400%','pin tap still locates');
    home();
    const text = () => plot.querySelector('.lockable text');
    event('pointerdown',130,130,text());
    event('pointerup',130,130);
    assert(locked.children.length===1 && plot.querySelector('.pinned'),'tap locks visible label');
    event('pointerdown',130,130,plot.querySelector('.pinned rect'));
    event('pointerup',110,110);
    assert(locked.children.length===1,'dragging a label must not unlock it');
    home();
    event('pointerdown',130,130,plot.querySelector('.pinned rect'));
    event('pointerup',130,130);
    assert(!locked.children.length && !plot.querySelector('.pinned'),'second tap unlocks');
  } finally {
    window.requestAnimationFrame = normalRAF;
    window.cancelAnimationFrame = normalCancel;
    delete plot.setPointerCapture;
    delete plot.hasPointerCapture;
    delete plot.releasePointerCapture;
    home();
  }
}

function checkDiagram() {
  const plot=document.getElementById('plot');
  const layer=()=>plot.querySelector('.diagram-layer');
  const frames=()=>document.getElementById('frames').textContent;
  const capture=plot.setPointerCapture, release=plot.hasPointerCapture;
  const event=(type,x,y)=>plot.dispatchEvent(new PointerEvent(type,
    {bubbles:true,isPrimary:true,pointerId:12,clientX:x,clientY:y,button:0}));
  const first=layer();
  plot.setPointerCapture=()=>{};
  plot.hasPointerCapture=()=>false;
  try {
    event('pointerdown',80,130);
    event('pointermove',100,160);
    event('pointercancel',100,160);
    if (first!==layer() || frames()!=='1 帧') throw Error('diagram drag rollback');
    event('pointerdown',80,130);
    event('pointerup',104,145);
    if (first===layer() || frames()!=='2 帧') throw Error('diagram drag commit');
  } finally {
    plot.setPointerCapture=capture;
    plot.hasPointerCapture=release;
    document.getElementById('home').click();
  }
}
