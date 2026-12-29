// Only the backdrop shares the camera scale. Screen exclusions, marker radii
// and label dimensions stay in logical pixels, including on engineering views.
function drawDiagram(kind, scene, dx, dy, scale) {
  const {width,height,obstacles}=scene;
  const board=kind==='board';
  const grid=svg('pattern',{id:'grid',width:20,height:20,patternUnits:'userSpaceOnUse'});
  if (kind==='scatter') {
    svg('path',{d:'M0 20V0H20',stroke:'#dae4f3',fill:'none'},null,grid);
  } else {
    for (const x of [0,10]) for (const y of [0,10]) {
      svg('circle',{cx:x+5,cy:y+5,r:.55,fill:board?'#b8d7d4':'#d2dbeb'},null,grid);
    }
  }
  svg('rect',{width,height,fill:board?'#e9f6f4':'#f8faff'});
  const layer=svg('g',{class:'diagram-layer'});
  const transform='translate('+(dx+(1-scale)*width/2)+' '+(dy+(1-scale)*height/2)+') scale('+scale+')';
  const art=svg('g',{class:'art-'+kind,transform,'pointer-events':'none'},null,layer);
  svg('rect',{x:-width,y:-height,width:3*width,height:3*height,fill:'url(#grid)'},null,art);
  if (kind==='harbor') {
    svg('path',{d:'M300 -180V-10L356 32 388 20 429 55 459 57 447 90 403 105 409 120 375 131 383 165 354 185 380 212 350 232 320 228 304 253 336 281 320 330V500H750V-180Z',fill:'var(--sea)',stroke:'#9bbddf'},null,art);
    const roads='M-90 220L130 90 300 94 360 64M80 -20L189 130 240 300M60 320L180 148 310 128 380 180M140 10L280 120 342 220M20 150L190 236 310 230';
    for (const [stroke,w] of [['#dfe6ef',5],['white',3]]) {
      svg('path',{d:roads,fill:'none',stroke,'stroke-width':w},null,art);
    }
    svg('path',{d:'M384 160Q434 170 490 81M390 170Q429 238 490 268',fill:'none',stroke:'#7da8d4','stroke-dasharray':'4 4'},null,art);
  } else if (board) {
    // Illustrative traces only. The hatched footprints below are the two
    // fixed exclusion rectangles from the input, not connected components.
    svg('path',{d:'M24 28H64L98 62H138L151 75H164M98 88H136L152 104H173M202 58V26H264L280 42H311M275 99H305L330 124V172H272L236 136M116 178H166L195 149V123M24 28V92L51 119H80L116 155V178',fill:'none',stroke:'#84bcb7','stroke-width':1.4},null,art);
    svg('path',{d:'M13 35V95L46 128H77L108 159V197M208 59V34H260L277 51H311M276 109H302L321 128V163H276L246 133M89 188H59L39 168',fill:'none',stroke:'#a8cfcb'},null,art);
    for (const [cx,cy] of [[13,35],[108,197],[311,42],[311,51],[89,188],[208,59]]) {
      svg('circle',{cx,cy,r:1.75,stroke:'#77aca8',fill:'white'},null,art);
    }
  }
  if (obstacles.length) {
    const hatch=svg('pattern',{id:'stripes',width:5,height:5,patternUnits:'userSpaceOnUse'});
    svg('rect',{width:5,height:5,fill:'#edf0f5'},null,hatch);
    svg('path',{d:'M0 5L5 0',stroke:'#c1cad9','stroke-width':.8},null,hatch);
    for (const r of obstacles) {
      svg('rect',{class:'exclusion',x:r.x,y:r.y,width:r.w,height:r.h,rx:2,fill:'url(#stripes)',stroke:'#8d9fb6','pointer-events':'none'});
    }
  }
  return layer;
}
