// World coordinates come from the MoonBit projection. Camera coordinates are
// relative to the initial map center, in unscaled pixels at desktop size.
export function prepareMap(data, project) {
  const [west, south, east, north] = data.bounds;
  const pairs = [[135.45,35.45], [west,north], [east,south]];
  function index(pair) { return pairs.push(pair) - 1; }
  const cities = data.cities.map(c => ({...c, slot:index(c.coordinates)}));
  const projected = JSON.parse(project(JSON.stringify(pairs)));
  if (projected.error) throw Error(projected.error);
  const [cx,cy] = projected[0];
  const coords = projected.map(([x,y]) => [(x-cx)*19440,(y-cy)*19440]);
  return {
    cities: cities.map(c => ({...c,x:coords[c.slot][0],y:coords[c.slot][1]})),
    center:[cx,cy], worldSize:19440, nw:coords[1], se:coords[2],
  };
}

// Keep fractional coordinates for subsequent zooms. A surrounding margin
// allows edge points to move into the center on both viewport sizes.
export function prepareImported({scene, positions, locations, center, worldSize}) {
  const {width, height, points} = scene;
  return {
    cities: locations.map((c,i) => ({
      ...c, x:positions[i][0]-width/2, y:positions[i][1]-height/2, w:points[i].w,
    })),
    center, worldSize, nw:[-width,-height*2], se:[width,height*2],
  };
}

export function camera(map, width, height, zoom, x, y) {
  const scale = Math.max(zoom * width / 760,
    width / (map.se[0]-map.nw[0]), height / (map.se[1]-map.nw[1]));
  const limit = (v, axis, size) => Math.min(map.se[axis]-size/(2*scale),
    Math.max(map.nw[axis]+size/(2*scale),v));
  x = limit(x,0,width);
  y = limit(y,1,height);
  // Quantize the camera, not each city relative to a moving origin.
  const tx = width/2 - Math.round(x*scale), ty = height/2 - Math.round(y*scale);
  return {width,height,scale,x,y,tx,ty};
}

export function mapScene(map, view) {
  const {width,height,scale,tx,ty} = view;
  const points = [];
  for (const c of map.cities) {
    const x = Math.round(c.x*scale) + tx;
    const y = Math.round(c.y*scale) + ty;
    if (x<0 || y<0 || x>=width || y>=height) continue;
    points.push({id:c.id,text:c.name,x,y,w:c.w ?? c.name.length*14+12,h:22,priority:c.priority ?? 10-c.rank});
  }
  return {width,height,obstacles:[],points};
}
