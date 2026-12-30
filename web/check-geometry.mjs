import assert from 'node:assert/strict';

// Use a separate segment/rectangle test against the actual vector paths,
// independent of the MoonBit rectangle approximation and the UI counters.
export function hits(a,b,r) {
  let near=0, far=1;
  for (const [i,min,max] of [[0,r.x,r.x+r.w],[1,r.y,r.y+r.h]]) {
    const d=b[i]-a[i];
    if (!d) {
      if (a[i]<min || a[i]>max) return false;
      continue;
    }
    const lo=(min-a[i])/d, hi=(max-a[i])/d;
    near=Math.max(near,Math.min(lo,hi));
    far=Math.min(far,Math.max(lo,hi));
  }
  return near<=far;
}

export const overlaps=(a,b)=>a.x<b.x+b.w && b.x<a.x+a.w && a.y<b.y+b.h && b.y<a.y+a.h;

export function lattice([x,y],[u,v],gap) {
  const dx=(u-x)/gap, dy=(v-y)/gap;
  assert.ok(Number.isInteger(dx) && Number.isInteger(dy));
  return Array.from({length:2*gap+1},(_,i)=>[2*x+i*dx,2*y+i*dy].join(','));
}

export function verifyLeaders(scene,plan,routed=true) {
  // Integer endpoints and slopes 0, ±1 or vertical imply all intersections
  // lie on the half-pixel lattice. Include stubs, but allow stub/stub pairs.
  const occupied = new Map();
  for (const {id,leader,gap,rect} of plan.placed) {
    assert.ok(rect.x>=0 && rect.y>=0 && rect.x+rect.w<=scene.width && rect.y+rect.h<=scene.height);
    assert.ok(!plan.placed.some(p=>p.id!==id && overlaps(rect,p.rect)));
    assert.ok(!scene.points.some(p=>overlaps(rect,{x:p.x-5,y:p.y-5,w:10,h:10})));
    const point=scene.points.find(p=>p.id===id);
    assert.deepEqual([rect.w,rect.h],[point.w,point.h]);
    if (!routed) { assert.equal(leader,undefined); continue; }
    assert.ok(leader,id+' missing connector');
    const {x1,y1,x2,y2}=leader;
    assert.deepEqual([x1,y1],[point.x,point.y]);
    assert.equal(gap,Math.max(Math.abs(x1-x2),Math.abs(y1-y2)));
    assert.equal(x2,Math.max(rect.x,Math.min(rect.x+rect.w,x1)));
    assert.equal(y2,Math.max(rect.y,Math.min(rect.y+rect.h,y1)));
    assert.ok([6,12,18,26,36,48,64].includes(gap));
    for (const key of lattice([x1,y1],[x2,y2],gap)) {
      const other=occupied.get(key);
      assert.ok(!other || (other.gap===6 && gap===6),id+' touches '+other?.id);
      occupied.set(key,{id,gap});
    }
    if (gap<=6) continue;
    for (const other of plan.placed) {
      if (other.id!==id) assert.ok(!hits([x1,y1],[x2,y2],other.rect));
    }
    for (const p of scene.points) {
      if (p.id!==id) assert.ok(!hits([x1,y1],[x2,y2],{x:p.x-5,y:p.y-5,w:10,h:10}));
    }
  }
}
