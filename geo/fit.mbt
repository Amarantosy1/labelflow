///|
/// A ready-to-layout scene and the corresponding unrounded pixel positions.
/// Retain the latter for zooming into clusters without losing precision.
pub struct FittedMap {
  // Normalized Mercator center (x can exceed 1 across the date line)
  // and the size in pixels of one full world, for aligning other layers.
  center : (Double, Double)
  world_size : Double
  scene : @flow.Scene
  positions : Array[(Double, Double)]
}

///|
/// Cut the circular longitude axis in its largest empty interval.
fn west_edge(xs : Array[Double]) -> Double {
  xs.sort()
  let mut west = xs[0]
  let mut gap = 1.0 + xs[0] - xs[xs.length() - 1]
  for i in 1..<xs.length() {
    let step = xs[i] - xs[i - 1]
    if step > gap {
      gap = step
      west = xs[i]
    }
  }
  west
}

///|
/// Fit a nonempty point set with a uniform Mercator scale and 10% margins.
/// Label sizes estimate 14px text. Use the scene's point dimensions to
/// substitute exact font measurements when available.
pub fn fit_points(
  locations : Array[Location],
  width~ : Int32 = 760,
  height~ : Int32 = 480,
) -> FittedMap raise InvalidGeoJSON {
  guard !locations.is_empty() else { raise InvalidGeoJSON("no points to fit") }
  let world = locations.map(p => project(p.coordinates.0, p.coordinates.1)) catch {
    InvalidCoordinate(msg) => raise InvalidGeoJSON(msg)
  }
  let west = west_edge(world.map(pair => pair.0))
  let mut east = west
  let mut top = 1.0
  let mut bottom = 0.0
  for i, pair in world {
    let (x, y) = pair
    let x = if x < west { x + 1.0 } else { x }
    world[i] = (x, y)
    east = @cmp.maximum(east, x)
    top = @cmp.minimum(top, y)
    bottom = @cmp.maximum(bottom, y)
  }
  let w = width.to_double() - 1.0
  let h = height.to_double() - 1.0
  // A single location has no extent. Use a regional view for its backdrop.
  let scale = if east == west && top == bottom {
    19440.0
  } else {
    0.8 *
    @cmp.minimum(
      w / @cmp.maximum(east - west, 1.0e-12),
      h / @cmp.maximum(bottom - top, 1.0e-12),
    )
  }
  let positions = world.map(pair => {
    (
      (width / 2).to_double() + (pair.0 - west - (east - west) / 2.0) * scale,
      (height / 2).to_double() + (pair.1 - top - (bottom - top) / 2.0) * scale,
    )
  })
  let points : Array[@flow.Point] = []
  for i, p in locations {
    let mut label_width = 12
    for ch in p.name {
      label_width += if ch <= '~' { 8 } else { 14 }
    }
    let (x, y) = positions[i]
    points.push({
      id: p.id,
      text: p.name,
      x: x.round().to_int(),
      y: y.round().to_int(),
      w: label_width,
      h: 22,
      priority: p.priority,
    })
  }
  let scene : @flow.Scene = { width, height, points, obstacles: [], }
  scene.validate() catch {
    @flow.InvalidScene(msg) => raise InvalidGeoJSON(msg)
  }
  {
    scene,
    positions,
    center: ((west + east) / 2.0, (top + bottom) / 2.0),
    world_size: scale,
  }
}
