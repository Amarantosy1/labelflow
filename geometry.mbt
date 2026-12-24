///|
/// An axis-aligned pixel box with a top-left origin. Extents are half-open.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Rect {
  x : Int32
  y : Int32
  w : Int32
  h : Int32
}

///|
/// Touching edges are legal. Both boxes must have positive dimensions.
pub fn Rect::overlaps(self : Rect, b : Rect) -> Bool {
  self.x < b.x + b.w &&
  b.x < self.x + self.w &&
  self.y < b.y + b.h &&
  b.y < self.y + self.h
}

///|
pub fn Rect::contains(self : Rect, b : Rect) -> Bool {
  self.x <= b.x &&
  self.y <= b.y &&
  b.x + b.w <= self.x + self.w &&
  b.y + b.h <= self.y + self.h
}
