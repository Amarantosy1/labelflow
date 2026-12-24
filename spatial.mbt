///|
/// A sparse 64px grid over validated scene geometry. IDs are stable slots.
/// Only markers may start below zero, by at most 5px, in cell zero.
priv struct RectIndex {
  boxes : Array[Rect?]
  bins : Map[(Int32, Int32), Array[Int32]]
  large : Array[Int32]
  grid : Bool
}

///|
fn RectIndex::new(count : Int32, indexed : Bool) -> RectIndex {
  {
    boxes: Array::make(count, None),
    bins: Map([]),
    large: [],
    grid: indexed && count >= 64,
  }
}

///|
/// A half-open end exactly on a cell boundary stays in the preceding cell.
/// Large spans are scanned to bound both storage and work on empty cells.
fn Rect::cells(self : Rect) -> (Int32, Int32, Int32, Int32)? {
  let x0 = self.x / 64
  let y0 = self.y / 64
  let x1 = (self.x + self.w - 1) / 64
  let y1 = (self.y + self.h - 1) / 64
  if x1 - x0 >= 8 || y1 - y0 >= 8 {
    None
  } else {
    Some((x0, y0, x1, y1))
  }
}

///|
/// Insert into an unused slot.
fn RectIndex::insert(self : RectIndex, id : Int32, r : Rect) -> Unit {
  self.boxes[id] = Some(r)
  if self.grid {
    guard r.cells() is Some((x0, y0, x1, y1)) else {
      self.large.push(id)
      return
    }
    for y in y0..<=y1 {
      for x in x0..<=x1 {
        self.bins.get_or_init((x, y), () => []).push(id)
      }
    }
  }
}

///|
/// Visit each exact intersection once. A true callback stops the query.
fn RectIndex::any_hit(
  self : RectIndex,
  query : Rect,
  accept : (Int32) -> Bool,
) -> Bool {
  guard self.grid && query.cells() is Some((x0, y0, x1, y1)) else {
    for id, box in self.boxes {
      if box is Some(r) && query.overlaps(r) && accept(id) {
        return true
      }
    }
    return false
  }
  for id in self.large {
    if query.overlaps(self.boxes[id].unwrap()) && accept(id) {
      return true
    }
  }
  for y in y0..<=y1 {
    for x in x0..<=x1 {
      guard self.bins.get((x, y)) is Some(ids) else { continue }
      for id in ids {
        let r = self.boxes[id].unwrap()
        // Only the top-left cell common to both spans owns this pair.
        if (x == x0 || r.x >= x * 64) &&
          (y == y0 || r.y >= y * 64) &&
          query.overlaps(r) &&
          accept(id) {
          return true
        }
      }
    }
  }
  false
}

///|
fn RectIndex::intersects(self : RectIndex, query : Rect) -> Bool {
  self.any_hit(query, _ => true)
}

///|
/// Reuse the original ID after a successful repair, removing every old
/// reference even when the new and old boxes share some cells.
fn RectIndex::relocate(self : RectIndex, id : Int32, r : Rect) -> Unit {
  if self.grid {
    match self.boxes[id].unwrap().cells() {
      None => ignore(self.large.remove(self.large.search(id).unwrap()))
      Some((x0, y0, x1, y1)) =>
        for y in y0..<=y1 {
          for x in x0..<=x1 {
            let key = (x, y)
            let ids = self.bins.get(key).unwrap()
            ignore(ids.remove(ids.search(id).unwrap()))
            if ids.is_empty() {
              self.bins.remove(key)
            }
          }
        }
    }
  }
  self.insert(id, r)
}
