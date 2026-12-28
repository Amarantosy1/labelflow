///|
/// Compass direction relative to the feature, in screen space.
#derive(Eq, Debug)
pub(all) enum Anchor {
  E
  W
  N
  S
  NE
  NW
  SE
  SW
}

///|
pub fn Anchor::name(self : Anchor) -> String {
  match self {
    E => "E"
    W => "W"
    N => "N"
    S => "S"
    NE => "NE"
    NW => "NW"
    SE => "SE"
    SW => "SW"
  }
}

///|
/// A box and its attachment to an input feature.
#derive(Eq, Debug)
pub(all) struct Placement {
  id : String
  anchor : Anchor
  rect : Rect
}

///|
/// Place a measured box six pixels from its point. Odd sizes round toward
/// the positive axis. No clipping or collision testing happens here.
pub fn Point::at(self : Point, anchor : Anchor) -> Placement {
  self.offset(anchor, 6)
}

///|
fn Point::offset(self : Point, anchor : Anchor, gap : Int32) -> Placement {
  let x = match anchor {
    E | NE | SE => self.x + gap
    W | NW | SW => self.x - gap - self.w
    _ => self.x - self.w / 2
  }
  let y = match anchor {
    S | SE | SW => self.y + gap
    N | NE | NW => self.y - gap - self.h
    _ => self.y - self.h / 2
  }
  { id: self.id, anchor, rect: { x, y, w: self.w, h: self.h, }, }
}
