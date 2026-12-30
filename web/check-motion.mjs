import {execFileSync} from 'node:child_process';
import {writeFileSync,mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {verifyLeaders} from './check-geometry.mjs';
import {diagramScene,motionStats,replayStep} from './motion.mjs';
import {prepareMap,mapScene,camera,prepareImported} from './map.mjs';
import {baseLayers,prepareAtlas,protectedBoxes,affectedLabels} from './atlas.mjs';

const read=path=>readFileSync(path,'utf8');
const engine=readFileSync('_build/js/release/build/web/web.js');
const {place,track,track_pair,place_joint_locked,project_geo,protect_features,import_geojson}=await import('data:text/javascript;base64,'+engine.toString('base64'));
const atlas=prepareAtlas(JSON.parse(read('examples/geo/atlas.json')));
const japan=prepareMap(JSON.parse(read('examples/geo/japan.json')),project_geo);
const stations=prepareImported(JSON.parse(import_geojson(read('examples/stations.geojson'),'name')));

// Pure translation, a same-anchor jump, one isolated loss, then a viewport exit.
const probe=motionStats();
for (const [x,gap] of [[10,6],[50,6],[50,18],[50,null],[50,18],[null,null],[50,18]]) {
  const points=x===null?[]:[{id:'a',x,y:30}];
  const placed=gap?[{id:'a',anchor:'E',rect:{x:x+gap,y:24,w:24,h:12}}]:[];
  probe.add({points},{placed,visible:placed.length});
}
assert.deepEqual(probe.totals,{frames:7,common:2,turns:0,slides:0,jumps:1,pixels:12,flashes:1,toggles:2,visible:5});
const side=motionStats();
for (const [anchor,x] of [['N',10],['N+4',14],['N-8',2],['NE',36]]) {
  side.add({points:[{id:'p',x:20,y:30}]},
    {visible:1,placed:[{id:'p',anchor,rect:{x,y:12,w:20,h:12}}]});
}
assert.equal(side.totals.slides,2);
assert.equal(side.totals.turns,1);
assert.equal(side.totals.jumps,2);
assert.deepEqual(replayStep(16,'pan'),{dx:-80,zoom:1});
assert.deepEqual(replayStep(32,'zoom'),{dx:0,zoom:1});

function frame(src,map,w,h,step) {
  if (!map) return diagramScene(src,step.dx,step.zoom,Math.round(step.dy??0));
  const v=camera(map,w,h,step.zoom,-step.dx/(w/760),step.dy??0);
  const scene=mapScene(map,v);
  scene.obstacles=protectedBoxes(baseLayers(atlas,map,v),v,protect_features,true);
  return scene;
}
function audit(scene,plan,plain) {
  assert.equal(plan.total,scene.points.length);
  assert.equal(affectedLabels(plan,scene.obstacles).size,0);
  const ids=new Set(plan.placed.map(s=>s.id));
  assert.ok(plain.placed.every(s=>ids.has(s.id)));
}
// Per-path ceilings from 49b0c15. A gain in one scene must not mask a
// regression elsewhere. Entries are jumps, flashes and cumulative visibility.
const previous={
  japan:[[8,0,1673],[82,3,1495],[142,4,1981]],
  mobile:[[31,6,1031],[202,41,1059],[262,61,1570]],
  stations:[[0,0,626],[3,4,610],[10,8,846]],
  harbor:[[5,0,726],[23,0,707],[29,0,939]],
  scatter:[[10,1,418],[9,4,450],[28,6,589]],
  board:[[4,0,174],[4,0,175],[8,0,223]],
};
function quality(name,index,t) {
  const [jumps,flashes,visible]=previous[name][index];
  const label=name+' '+['pan','zoom','diagonal'][index];
  assert.ok(t.jumps<=jumps && t.flashes<=flashes && t.visible>=visible,
    label+' regressed: '+JSON.stringify(t));
  if (name==='mobile' && index) {
    assert.ok(t.jumps<=jumps*0.65 && t.flashes<=flashes*0.5,label+' lost zoom stability');
  }
}
const samples=[];
const benchmark=process.argv.includes('--bench');
const totals=[0,0,0].map(()=>({jumps:0,flashes:0,toggles:0,turns:0,slides:0,pixels:0,common:0,visible:0}));
console.log('scene trajectory solver | common turns jumps drift_px toggles flashes visible_frames');
for (const [name,map,w,h] of [['japan',japan,760,480],['mobile',japan,400,390],
     ['stations',stations,760,480],['harbor'],['scatter'],['board']]) {
  const src=map?null:JSON.parse(read('examples/'+name+'.json'));
  const mode=map?'joint':'repair';
  for (const [pathIndex,kind] of ['pan','zoom'].entries()) {
    const stats=[motionStats(),motionStats(),motionStats()];
    let prior='',last='';
    for (let i=0;i<=32;i++) {
      const scene=frame(src,map,w,h,replayStep(i,kind));
      const input=JSON.stringify(scene);
      const plain=JSON.parse(place(input,mode,''));
      const remembered=JSON.parse(place(input,mode,prior));
      const stable=i===0 ? plain : JSON.parse(track(input,mode,last,'[]'));
      if (i) {
        assert.deepEqual(JSON.parse(track_pair(input,mode,last,'[]')),{independent:plain,current:stable});
        if (benchmark && map) samples.push([input,mode,last]);
      }
      verifyLeaders(scene,stable,mode==='joint');
      last=JSON.stringify(stable);
      prior=JSON.stringify(remembered);
      for (const [j,report] of [plain,remembered,stable].entries()) {
        audit(scene,report,plain);
        stats[j].add(scene,report);
      }
    }
    const [,anchor,tracked]=stats.map(s=>s.totals);
    quality(name,pathIndex,tracked);
    for (const metric of ['jumps','pixels','toggles']) {
      assert.ok(tracked[metric]<=anchor[metric],name+' '+kind+' regressed on '+metric);
    }
    for (const [i,{totals:t}] of stats.entries()) {
      for (const key in totals[i]) totals[i][key]+=t[key];
      console.log(name,kind,['fresh','anchor','track'][i],t.common,t.turns,t.jumps,t.pixels.toFixed(1),t.toggles,t.flashes,t.visible);
    }
  }
  // A second zoom range with simultaneous motion on both axes. Keep it
  // separate so the published 12-path benchmark remains comparable.
  const mixed=motionStats();
  let last='';
  for (let i=0;i<=48;i++) {
    const dx=Math.round(32*Math.sin(i*Math.PI/24));
    const step={dx,dy:dx/2,zoom:1+Math.min(i,48-i)/30};
    const scene=frame(src,map,w,h,step);
    const input=JSON.stringify(scene);
    const plain=JSON.parse(place(input,mode,''));
    const plan=i ? JSON.parse(track_pair(input,mode,last,'[]')).current : plain;
    audit(scene,plan,plain);
    verifyLeaders(scene,plan,mode==='joint');
    mixed.add(scene,plan);
    last=JSON.stringify(plan);
  }
  quality(name,2,mixed.totals);
  console.log(name,'diagonal',JSON.stringify(mixed.totals));
}
assert.ok(totals[2].jumps<totals[1].jumps*0.75);
assert.ok(totals[2].flashes<totals[1].flashes);
// Guard the measured improvement over eight-direction tracking.
assert.ok(totals[2].flashes<=25 && totals[2].jumps<=210 && totals[2].toggles<=210);
assert.ok(totals[2].visible>=9350);
console.table(totals);

// Replay a tracked report through both interfaces, including hard locks.
const dir=mkdtempSync(join(tmpdir(),'labelflow-track-'));
try {
  const prior=join(dir,'prior.json');
  const cli='_build/native/release/build/cmd/labelflow/labelflow.exe';
  for (const [name,mode] of [['harbor','repair'],['japan','joint'],['scatter','greedy'],['board','dense']]) {
    const src=JSON.parse(read('examples/'+name+'.json'));
    const before=place(JSON.stringify(src),mode,'');
    const input=JSON.stringify(diagramScene(src,-5,1.05));
    const locks=mode==='joint'?[{id:src.points[0].id,anchor:'E',gap:36}]:[];
    const flags=['-','--strategy',mode];
    if (locks.length) {
      const path=join(dir,'locks.json');
      writeFileSync(path,JSON.stringify(locks));
      flags.push('--locks',path);
    }
    writeFileSync(prior,before);
    flags.push('--track',prior);
    const native=JSON.parse(execFileSync(cli,flags,{input}));
    const pins=JSON.stringify(locks);
    assert.deepEqual(JSON.parse(track(input,mode,before,pins)),native);
    const independent=JSON.parse(locks.length ? place_joint_locked(input,pins,'') : place(input,mode,''));
    assert.deepEqual(JSON.parse(track_pair(input,mode,before,pins)),{independent,current:native});
    assert.ok(JSON.parse(track_pair(input,mode,'{}',pins)).error);
    assert.ok(execFileSync(cli,[...flags,'--svg'],{input}).includes('LabelFlow · '+native.visible+' of '));
  }
} finally {
  rmSync(dir,{recursive:true,force:true});
}

// Compare the two bridge paths on identical serialized inputs. No timing gate in CI.
if (benchmark) {
  function measure(paired) {
    const start=performance.now();
    for (const [input,mode,last] of samples) {
      if (paired) JSON.parse(track_pair(input,mode,last,'[]'));
      else {
        JSON.parse(place(input,mode,''));
        JSON.parse(track(input,mode,last,'[]'));
      }
    }
    return performance.now()-start;
  }
  const runs=[[],[]];
  measure(false);
  measure(true);
  for (let round=0;round<5;round++) {
    for (const route of round%2 ? [1,0] : [0,1]) runs[route].push(measure(route===1));
  }
  const [separate,paired]=runs.map(times=>times.sort((a,b)=>a-b)[2]);
  console.log(process.version,process.platform,process.arch,samples.length,'map frames, median of 5 (ms)',
    {separate,paired,savedPercent:100*(1-paired/separate)});
}
