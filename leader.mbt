///|
/// Distances along the active axes, in logical pixels.
let dense_gaps : Array[Int32] = [6, 12, 18, 26, 36, 48, 64]

///|
/// A straight segment from a point to the closest edge or corner of its box.
#derive(Eq, Debug, ToJson)
pub struct Leader {
  x1 : Int32
  y1 : Int32
  x2 : Int32
  y2 : Int32
}

///|
pub fn Point::leader(self : Point, site : Placement) -> Leader {
  let r = site.rect
  {
    x1: self.x,
    y1: self.y,
    x2: self.x.clamp(min=r.x, max=r.x + r.w),
    y2: self.y.clamp(min=r.y, max=r.y + r.h),
  }
}

///|
/// Axis offset, including for diagonal placements.
pub fn Leader::gap(self : Leader) -> Int32 {
  let dx = (self.x1 - self.x2).abs()
  let dy = (self.y1 - self.y2).abs()
  if dx > dy {
    dx
  } else {
    dy
  }
}

///|
/// Include boundary contacts when querying the half-open spatial index.
fn Leader::bounds(self : Leader) -> Rect {
  let x = if self.x1 < self.x2 { self.x1 } else { self.x2 }
  let y = if self.y1 < self.y2 { self.y1 } else { self.y2 }
  {
    x: x - 1,
    y: y - 1,
    w: (self.x1 - self.x2).abs() + 2,
    h: (self.y1 - self.y2).abs() + 2,
  }
}

///|
fn Leader::side(self : Leader, x : Int32, y : Int32) -> Double {
  (self.x2 - self.x1).to_double() * (y - self.y1).to_double() -
  (self.y2 - self.y1).to_double() * (x - self.x1).to_double()
}

///|
/// Separating axes are X, Y and the segment normal. The two extreme
/// corners on the normal must lie on opposite sides or touch the line.
fn Leader::hits(self : Leader, r : Rect) -> Bool {
  if !self.bounds().overlaps(r) {
    return false
  }
  let right = r.x + r.w
  let bottom = r.y + r.h
  if (self.x2 > self.x1) == (self.y2 > self.y1) {
    self.side(r.x, bottom) * self.side(right, r.y) <= 0
  } else {
    self.side(r.x, r.y) * self.side(right, bottom) <= 0
  }
}

///|
/// Endpoint contacts and collinear overlaps count too.
fn Leader::crosses(self : Leader, b : Leader) -> Bool {
  self.bounds().overlaps(b.bounds()) &&
  self.side(b.x1, b.y1) * self.side(b.x2, b.y2) <= 0 &&
  b.side(self.x1, self.y1) * b.side(self.x2, self.y2) <= 0
}
