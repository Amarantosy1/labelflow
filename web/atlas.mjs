// The basemap uses normalized Mercator units, like geo.project. Index once,
// then select features by extent before transforming any of their vertices.
export function prepareAtlas(data) {
  function entry(parts,rank=0) {
    let left=Infinity, right=-Infinity, top=Infinity, bottom=-Infinity;
    for (const path of parts) {
      for (let i=0;i<path.length;i+=2) {
        left=Math.min(left,path[i]);
        right=Math.max(right,path[i]);
        top=Math.min(top,path[i+1]);
        bottom=Math.max(bottom,path[i+1]);
      }
    }
    return {parts,rank,left,right,top,bottom};
  }
  const area = rings => entry(rings);
  const line = ([rank,points]) => entry([points],rank);
  return {
    unit:data.unit, land:data.land.map(area), lakes:data.lakes.map(area),
    rivers:data.rivers.map(line), rails:data.rails.map(line), airports:data.airports,
  };
}

// Clip very large rings outside the drag buffer. This also avoids asking SVG
// to tessellate entire continents when inspecting a tight point cluster.
function trimRing(ring,width,height) {
  for (const [axis,limit,sign] of [[0,-width,1],[0,2*width,-1],[1,-height,1],[1,2*height,-1]]) {
    if (!ring.length) break;
    const result = [];
    let a = ring[ring.length-1];
    for (const b of ring) {
      const inside = (b[axis]-limit)*sign >= 0;
      if (inside !== ((a[axis]-limit)*sign >= 0)) {
        const t = (limit-a[axis])/(b[axis]-a[axis]);
        const other = a[1-axis]+t*(b[1-axis]-a[1-axis]);
        result.push(axis ? [other,limit] : [limit,other]);
      }
      if (inside) result.push(b);
      a=b;
    }
    ring=result;
  }
  if (ring.length && ring[0] !== ring[ring.length-1]) ring.push(ring[0]);
  return ring;
}

export function baseLayers(atlas,map,view) {
  const {width,height,scale,tx,ty} = view;
  const {unit} = atlas;
  const world = map.worldSize*scale, factor = world/unit;
  const [cx,cy] = map.center.map(v=>v*unit);
  const west = cx+(-width-tx)/factor, east = cx+(2*width-tx)/factor;
  const north = cy+(-height-ty)/factor, south = cy+(2*height-ty)/factor;
  const pixel = (a,b) => [Math.round((a-cx)*factor*10)/10+tx,Math.round((b-cy)*factor*10)/10+ty];
  const area = (items,rank=Infinity,closed=true) => {
    const result=[];
    for (const item of items) {
      if (item.rank>rank || item.top>south || item.bottom<north) continue;
      // Date-line crossing views need the neighboring world's geometry too.
      const first=Math.ceil((west-item.right)/unit), last=Math.floor((east-item.left)/unit);
      for (let copy=first;copy<=last;copy++) {
        const parts=[];
        for (const path of item.parts) {
          const pts=[];
          for (let i=0;i<path.length;i+=2) pts.push(pixel(path[i]+copy*unit,path[i+1]));
          const ring = closed ? trimRing(pts,width,height) : pts;
          if (ring.length >= (closed ? 3 : 2)) parts.push(ring);
        }
        if (parts.length) result.push(closed ? parts : parts[0]);
      }
    }
    return result;
  };
  const airports=[];
  const airportRank = world>=45000 ? 9 : world>=9500 ? 5 : world>=4000 ? 2 : 0;
  for (const [rank,x,y,code,name] of atlas.airports) {
    if (rank>airportRank || y<north || y>south) continue;
    const px = x + unit*Math.round((cx+(width/2-tx)/factor-x)/unit);
    if (px>=west && px<=east) airports.push({point:pixel(px,y),code,name});
  }
  const railRank = world>=65000 ? 10 : world>=30000 ? 8 : world>=9500 ? 6 : 0;
  const riverRank = world>=9500 ? 10 : world>=4000 ? 5 : 2;
  return {
    land:area(atlas.land), lakes:area(atlas.lakes), airports,
    rivers:area(atlas.rivers,riverRank,false), rails:area(atlas.rails,railRank,false),
  };
}

// Use the exact vertices passed to SVG. Geometry in the overdraw buffer
// stays available during a drag but only viewport intersections affect layout.
export function protectedBoxes(base,view,protect,includeRail) {
  const features = {
    symbols:base.airports.map(a=>a.point),
    lines:includeRail ? base.rivers.concat(base.rails) : base.rivers,
    areas:base.lakes,
  };
  const boxes=JSON.parse(protect(JSON.stringify(features),view.width,view.height));
  if (boxes.error) throw Error(boxes.error);
  return boxes;
}

export function affectedLabels(plan,boxes) {
  return new Set(plan.placed.filter(({rect:r}) => boxes.some(b =>
    b.x<r.x+r.w && r.x<b.x+b.w && b.y<r.y+r.h && r.y<b.y+b.h
  )).map(p=>p.id));
}
