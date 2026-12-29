import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import assert from 'node:assert/strict';
import { prepareAtlas, baseLayers, protectedBoxes, affectedLabels } from './atlas.mjs';
import { camera, mapScene, prepareMap, prepareImported } from './map.mjs';

const js = readFileSync('_build/js/release/build/web/web.js');
const { project_geo, place, import_geojson, protect_features, place_locked, place_joint_locked } = await import('data:text/javascript;base64,' + js.toString('base64'));
const data = JSON.parse(readFileSync('examples/geo/japan.json'));
const map = prepareMap(data,project_geo);
assert.match(JSON.parse(project_geo('[[0,95]]')).error,/invalid/);
assert.equal(map.cities.length,69);
const atlas = prepareAtlas(JSON.parse(readFileSync('examples/geo/atlas.json')));
const overview = baseLayers(atlas,map,camera(map,760,480,1,0,0));
assert.ok(overview.land.length && overview.lakes.length && overview.rails.length && overview.rivers.length);
const haneda = overview.airports.find(a=>a.code==='HND');
assert.ok(Math.abs(haneda.point[0]-(380+54*(139.784046-135.45))) < 0.1);
const moved = baseLayers(atlas,map,camera(map,760,480,1,13,-20));
const airport = moved.airports.find(a=>a.code==='HND');
assert.deepEqual(airport.point,[haneda.point[0]-13,haneda.point[1]+20]);
const initial = mapScene(map,camera(map,760,480,1,0,0));
assert.deepEqual(initial,JSON.parse(readFileSync('examples/japan.json')));
const tokyo = map.cities.find(c=>c.name==='东京');
for (const [w,h] of [[760,480],[400,390]]) {
  const view = camera(map,w,h,4,tokyo.x,tokyo.y);
  const points = mapScene(map,view).points;
  const p = points.find(c=>c.id===tokyo.id);
  assert.deepEqual([p.x,p.y],[w/2,h/2]);
  assert.ok(points.length < initial.points.length);
  for (const sign of [-1,1]) {
    const edge = camera(map,w,h,1,1e6*sign,1e6*sign);
    assert.ok(edge.x-w/(2*edge.scale) >= map.nw[0]-1e-7);
    assert.ok(edge.y+h/(2*edge.scale) <= map.se[1]+1e-7);
  }
}
let history = '';
for (const z of [1,1.5,2,3,4,3,2,1]) {
  const scene = mapScene(map,camera(map,760,480,z,0,0));
  const input = JSON.stringify(scene);
  const fresh = JSON.parse(place(input,'repair',''));
  history = place(input,'repair',history);
  const plan = JSON.parse(history);
  assert.equal(plan.total,scene.points.length);
  assert.ok(fresh.placed.every(p=>plan.placed.some(q=>q.id===p.id)));
}
console.log('Map: independent projection, clipped camera, Tokyo focus and zoom sequence passed');

// A fractional pan must translate every shared point by the same integer
// delta. Otherwise touching labels oscillate between legal and overlapping.
for (const [w,h] of [[760,480],[400,390]]) {
  for (const zoom of [1,1.5,4]) {
    const start = camera(map,w,h,zoom,0,0);
    const original = new Map(mapScene(map,start).points.map(p=>[p.id,p]));
    for (let step=1; step<=24; step++) {
      const next = camera(map,w,h,zoom,step*0.31,-step*0.72);
      const offsets = new Set();
      for (const p of mapScene(map,next).points) {
        const first = original.get(p.id);
        if (first) offsets.add([p.x-first.x,p.y-first.y].join(','));
      }
      assert.equal(offsets.size,1,'rigid pan at '+zoom+'x, sample '+step);
    }
  }
}
console.log('Rigid map translations passed at desktop and mobile scales');

const path = 'examples/stations.geojson';
const sample = readFileSync(path, 'utf8');
const imported = JSON.parse(import_geojson(sample,'name'));
const local = prepareImported(imported);
const desktop = mapScene(local,camera(local,760,480,1,0,0));
assert.deepEqual(desktop,imported.scene);
assert.equal(mapScene(local,camera(local,400,390,1,0,0)).points.length,20);
for (const mode of ['right','greedy','repair','dense','joint']) {
  const native = execFileSync('_build/native/release/build/cmd/labelflow/labelflow.exe',
    [path,'--geojson','--strategy',mode]);
  assert.deepEqual(JSON.parse(place(JSON.stringify(desktop),mode,'')),JSON.parse(native));
}
const row = JSON.parse(sample).features[0];
row.properties = {station:'<地铁> & "A"'};
assert.equal(JSON.parse(import_geojson(JSON.stringify(row),'station')).locations[0].name,row.properties.station);
assert.match(JSON.parse(import_geojson(sample,'station')).error,/features\[0\].properties.station/);
const tooMany = {type:'FeatureCollection',features:Array(1001).fill(row)};
assert.match(JSON.parse(import_geojson(JSON.stringify(tooMany),'station')).error,/1000/);
console.log('GeoJSON: all five Native reports match desktop, field and size checks passed');

function atLocations(coords) {
  const features=coords.map((coordinates,i)=>({type:'Feature',geometry:{type:'Point',coordinates},properties:{name:String(i)}}));
  return prepareImported(JSON.parse(import_geojson(JSON.stringify({type:'FeatureCollection',features}),'name')));
}
const airportMap=atLocations([[139.784046,35.549061]]);
const here=baseLayers(atlas,airportMap,camera(airportMap,760,480,1,0,0));
assert.deepEqual(here.airports.find(a=>a.code==='HND').point,[380,240]);
const dateline=atLocations([[179,0],[-179,0]]);
const seam=prepareAtlas({unit:360,land:[],lakes:[],rails:[],rivers:[],airports:[[2,359,180,'a'],[2,1,180,'b']]});
const crossing=baseLayers(seam,dateline,camera(dateline,760,480,1,0,0));
assert.equal(crossing.airports.length,2);
crossing.airports.forEach((a,i)=>assert.ok(Math.abs(a.point[0]-380-dateline.cities[i].x)<0.1));
console.log('Atlas: real layers, rigid translations, single-point focus and date-line wrap passed');

// Use a separate segment/rectangle test against the actual vector paths,
// independent of the MoonBit rectangle approximation and the UI counters.
function hits(a,b,r) {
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

const overlaps=(a,b)=>a.x<b.x+b.w && b.x<a.x+a.w && a.y<b.y+b.h && b.y<a.y+a.h;

// A certificate for this viewport only. Ignore all other text.
// If this relaxed pair still cannot coexist,
// no algorithm using the same sites and hard constraints can place all 52.
function verifyDesktopBound(scene,boxes) {
  const markers=scene.points.map(p=>({x:p.x-5,y:p.y-5,w:10,h:10,id:p.id}));
  function candidates(name) {
    const p=scene.points.find(p=>p.text===name);
    const result=[];
    for (const gap of [6,12,18,26,36,48,64]) {
      for (const dx of [-1,0,1]) for (const dy of [-1,0,1]) {
        if (!dx && !dy) continue;
        const a=[p.x,p.y], b=[p.x+dx*gap,p.y+dy*gap];
        const r={x:b[0]-Math.floor((1-dx)*p.w/2),y:b[1]-Math.floor((1-dy)*p.h/2),w:p.w,h:p.h};
        if (r.x<0 || r.y<0 || r.x+r.w>scene.width || r.y+r.h>scene.height) continue;
        if (boxes.some(box=>overlaps(r,box))) continue;
        if (markers.some(m=>overlaps(r,m) || (gap>6 && p.id!==m.id && hits(a,b,m)))) continue;
        result.push({r,a,b,gap});
      }
    }
    return result;
  }
  const sakata=candidates('酒田'), tsuruoka=candidates('鹤冈');
  assert.deepEqual([scene.points.length,sakata.length,tsuruoka.length],[52,6,12]);
  const tally={boxes:0,leaderBox:0,crossing:0};
  for (const s of sakata) for (const t of tsuruoka) {
    if (overlaps(s.r,t.r)) tally.boxes++;
    else if ((s.gap>6 && hits(s.a,s.b,t.r)) || (t.gap>6 && hits(t.a,t.b,s.r))) tally.leaderBox++;
    else {
      // A line crossing is possible at a half-pixel, even with integer endpoints.
      const path=new Set(lattice(s.a,s.b,s.gap));
      assert.ok((s.gap>6 || t.gap>6) && lattice(t.a,t.b,t.gap).some(k=>path.has(k)));
      tally.crossing++;
    }
  }
  assert.deepEqual(tally,{boxes:34,leaderBox:25,crossing:13});
  console.log('Desktop bound: all 6 x 12 Sakata/Tsuruoka pairs conflict, at most 51 labels');
}

function verifyGeography(base,plan) {
  const paths=[...base.rails,...base.rivers,...base.lakes.flat()];
  for (const {rect:r} of plan.placed) {
    for (const {point:[x,y]} of base.airports) {
      assert.ok(x+7<=r.x || x-7>=r.x+r.w || y+7<=r.y || y-7>=r.y+r.h);
    }
    for (const pts of paths) {
      for (let i=1;i<pts.length;i++) assert.ok(!hits(pts[i-1],pts[i],r));
    }
    for (const polygon of base.lakes) {
      let inside=false;
      for (const ring of polygon) {
        for (let i=1;i<ring.length;i++) {
          const [x,y]=ring[i-1], [u,v]=ring[i];
          if ((y>r.y)!==(v>r.y) && r.x<x+(r.y-y)*(u-x)/(v-y)) inside=!inside;
        }
      }
      assert.ok(!inside);
    }
  }
}

function lattice([x,y],[u,v],gap) {
  const dx=(u-x)/gap, dy=(v-y)/gap;
  assert.ok(Number.isInteger(dx) && Number.isInteger(dy));
  return Array.from({length:2*gap+1},(_,i)=>[2*x+i*dx,2*y+i*dy].join(','));
}

function verifyLeaders(scene,plan) {
  // Integer endpoints and slopes 0, ±1 or vertical imply all intersections
  // lie on the half-pixel lattice. Include stubs, but allow stub/stub pairs.
  const occupied = new Map();
  for (const {id,leader,gap,rect} of plan.placed) {
    const {x1,y1,x2,y2}=leader;
    assert.ok(rect.x>=0 && rect.y>=0 && rect.x+rect.w<=scene.width && rect.y+rect.h<=scene.height);
    assert.ok(!plan.placed.some(p=>p.id!==id && overlaps(rect,p.rect)));
    assert.ok(!scene.points.some(p=>overlaps(rect,{x:p.x-5,y:p.y-5,w:10,h:10})));
    const point=scene.points.find(p=>p.id===id);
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

for (const [project,w,h] of [[map,760,480],[map,400,390],[local,760,480]]) {
  const histories=new Map();
  for (const [z,x,y] of [[1,0,0],[1,17,-27],[1.5,0,25],[4,tokyo.x,tokyo.y],[1,0,0]]) {
    const view=camera(project,w,h,z,x,y);
    const scene=mapScene(project,view);
    const layers=baseLayers(atlas,project,view);
    const boxes=protectedBoxes(layers,view,protect_features,true);
    const input=JSON.stringify({...scene,obstacles:boxes});
    if (!histories.size && project===map && w===760) {
      verifyDesktopBound(scene,boxes);
      const off=JSON.parse(place(JSON.stringify(scene),'joint',''));
      assert.equal(off.visible,52);
      assert.equal(affectedLabels(off,boxes).size,27);
      const water=protectedBoxes(layers,view,protect_features,false);
      assert.equal(affectedLabels(off,water).size,9);
      const jointWater=JSON.parse(place(JSON.stringify({...scene,obstacles:water}),'joint',''));
      assert.equal(jointWater.visible,52);
      assert.equal(affectedLabels(jointWater,water).size,0);
      for (const mode of ['repair','dense']) {
        const original=JSON.parse(place(JSON.stringify(scene),mode,''));
        assert.equal(original.visible,48);
        assert.equal(affectedLabels(original,boxes).size,25);
        assert.equal(affectedLabels(original,water).size,8);
      }
      assert.equal(JSON.parse(place(JSON.stringify({...scene,obstacles:water}),'repair','')).visible,45);
      assert.equal(JSON.parse(place(input,'repair','')).visible,40);
      const waterPlan=JSON.parse(place(JSON.stringify({...scene,obstacles:water}),'dense',''));
      assert.equal(waterPlan.visible,48);
      assert.equal(affectedLabels(waterPlan,water).size,0);
    }
    for (const mode of ['right','greedy','repair','dense','joint']) {
      const previous=histories.get(mode) || '';
      const report=JSON.parse(place(input,mode,previous));
      histories.set(mode,JSON.stringify(report));
      assert.equal(report.total,scene.points.length);
      assert.equal(affectedLabels(report,boxes).size,0);
      verifyGeography(layers,report);
      if (mode==='dense' || mode==='joint') {
        verifyLeaders(scene,report);
        if (project===map && w===760 && (!previous || z===4)) {
          assert.equal(report.visible,z===4?10:mode==='joint'?51:45);
          assert.ok(report.placed.some(p=>p.id===tokyo.id && p.gap>6));
        }
        if (mode==='joint') {
          const ids=new Set(report.placed.map(p=>p.id));
          const dense=JSON.parse(place(input,'dense',''));
          assert.ok(dense.placed.every(p=>ids.has(p.id)));
        }
      }
    }
  }
}
console.log('Protected maps: 75 reports checked against source segments, lake fill and airport symbols');

const locksFile='examples/stations-locks.json';
const lockText=readFileSync(locksFile,'utf8');
const nativeCLI='_build/native/release/build/cmd/labelflow/labelflow.exe';
for (const [mode,solve] of [['dense',place_locked],['joint',place_joint_locked]]) {
  const locked=JSON.parse(solve(JSON.stringify(desktop),lockText,''));
  const lockArgs=[path,'--geojson','--strategy',mode,'--locks',locksFile];
  assert.deepEqual(locked,JSON.parse(execFileSync(nativeCLI,lockArgs)));
  verifyLeaders(desktop,locked);
  assert.deepEqual(locked.locks,JSON.parse(lockText));
  const plaza=locked.placed.find(p=>p.id==='S08');
  assert.equal(plaza.anchor,'N');
  assert.equal(plaza.gap,36);
  assert.ok(locked.placed.some(p=>p.id==='S09'));
  const {x1,y1,x2,y2}=plaza.leader;
  assert.ok(execFileSync(nativeCLI,[...lockArgs,'--svg'],{encoding:'utf8'}).includes('M'+x1+' '+y1+'L'+x2+' '+y2));
  assert.match(JSON.parse(solve(JSON.stringify(desktop),'[{"id":"X","gap":9}]','')).error,/anchor/);
}
console.log('Locks: CLI, SVG and JS agree on exact, prioritized and invalid locks');
