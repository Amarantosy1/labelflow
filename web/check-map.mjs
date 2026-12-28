import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import assert from 'node:assert/strict';
import { camera, mapScene, prepareMap, prepareImported } from './map.mjs';

const js = readFileSync('_build/js/release/build/web/web.js');
const { project_geo, place, import_geojson } = await import('data:text/javascript;base64,' + js.toString('base64'));
const data = JSON.parse(readFileSync('examples/geo/japan.json'));
const map = prepareMap(data,project_geo);
assert.match(JSON.parse(project_geo('[[0,95]]')).error,/invalid/);
assert.equal(map.cities.length,69);
assert.equal(map.land.split('M').length-1,data.land.flat().length);
assert.equal(map.lakes.split('M').length-1,data.lakes.flat().length);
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
for (const mode of ['right','greedy','repair']) {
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
console.log('GeoJSON: all three Native reports match desktop, field and size checks passed');
