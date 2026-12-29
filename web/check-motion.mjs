import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {diagramScene,motionStats,replayStep} from './motion.mjs';
import {prepareMap,mapScene,camera,prepareImported} from './map.mjs';
import {baseLayers,prepareAtlas,protectedBoxes,affectedLabels} from './atlas.mjs';

const read=path=>readFileSync(path,'utf8');
const engine=readFileSync('_build/js/release/build/web/web.js');
const {place,project_geo,protect_features,import_geojson}=await import('data:text/javascript;base64,'+engine.toString('base64'));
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
assert.deepEqual(probe.totals,{frames:7,common:2,turns:0,jumps:1,pixels:12,flashes:1,toggles:2,visible:5});
assert.deepEqual(replayStep(16,'pan'),{dx:-80,zoom:1});
assert.deepEqual(replayStep(32,'zoom'),{dx:0,zoom:1});

function frame(src,map,w,h,step) {
  if (!map) return diagramScene(src,step.dx,step.zoom);
  const v=camera(map,w,h,step.zoom,-step.dx/(w/760),0);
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
console.log('scene trajectory solver | common turns jumps drift_px toggles flashes visible_frames');
for (const [name,map,w,h] of [['japan',japan,760,480],['mobile',japan,400,390],
     ['stations',stations,760,480],['harbor'],['scatter'],['board']]) {
  const src=map?null:JSON.parse(read('examples/'+name+'.json'));
  const mode=map?'joint':'repair';
  for (const kind of ['pan','zoom']) {
    const stats=[motionStats(),motionStats()];
    let prior='';
    for (let i=0;i<=32;i++) {
      const scene=frame(src,map,w,h,replayStep(i,kind));
      const input=JSON.stringify(scene);
      const plain=JSON.parse(place(input,mode,''));
      const remembered=JSON.parse(place(input,mode,prior));
      prior=JSON.stringify(remembered);
      for (const [j,report] of [plain,remembered].entries()) {
        audit(scene,report,plain);
        stats[j].add(scene,report);
      }
    }
    for (const [i,{totals:t}] of stats.entries()) {
      console.log(name,kind,['fresh','anchor'][i],t.common,t.turns,t.jumps,t.pixels.toFixed(1),t.toggles,t.flashes,t.visible);
    }
  }
}
