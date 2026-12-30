// Use the same logical camera steps for CI and the interactive replay.
export function replayStep(index, kind) {
  const t=Math.min(index,32-index)/16;
  return kind==='zoom' ? {dx:0,zoom:1+t/2} : {dx:-80*t,zoom:1};
}

// Labels and fixed screen exclusions keep their pixel sizes at every scale.
export function diagramScene(src,dx,zoom,dy=0) {
  const {width,height}=src;
  return {...src,points:src.points.map(p=>({...p,
    x:Math.round((p.x-width/2)*zoom+width/2)+dx,
    y:Math.round((p.y-height/2)*zoom+height/2)+dy,
  })).filter(p=>p.x>=0 && p.x<width && p.y>=0 && p.y<height)};
}

// Null means in view but unlabelled. A missing key means outside the viewport.
export function motionStats() {
  let previous=new Map(), older=new Map();
  const totals={frames:0,common:0,turns:0,slides:0,jumps:0,pixels:0,flashes:0,toggles:0,visible:0};
  function add(scene,report) {
    const points=new Map(scene.points.map(p=>[p.id,p]));
    const now=new Map(scene.points.map(p=>[p.id,null]));
    for (const {id,rect:r,anchor} of report.placed) {
      const p=points.get(id);
      // Subtract camera and point movement before measuring text drift.
      now.set(id,{x:r.x+r.w/2-p.x,y:r.y+r.h/2-p.y,anchor});
    }
    totals.visible+=report.visible;
    totals.frames++;
    for (const [id,b] of now) {
      if (!previous.has(id)) continue;
      const a=previous.get(id);
      if (!!a!==!!b) {
        totals.toggles++;
        if (older.has(id) && !!older.get(id)===!!b) totals.flashes++;
      }
      if (!a || !b) continue;
      totals.common++;
      const d=Math.hypot(a.x-b.x,a.y-b.y);
      totals.pixels+=d;
      if (d>=12) totals.jumps++;
      if (a.anchor!==b.anchor) {
        // N and N+4 share a compass direction. Both still count toward drift and jumps.
        if (a.anchor.split(/[+-]/)[0]===b.anchor.split(/[+-]/)[0]) totals.slides++;
        else totals.turns++;
      }
    }
    older=previous;
    previous=now;
  }
  return {totals,add};
}
