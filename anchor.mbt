///|
/// Side of the point at which the text is attached.
#derive(Eq, Debug)
pub(all) enum Side {
  North
  South
  East
  West
}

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
  Slide(Side, Int32)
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
    Slide(_, d) =>
      self.edge().name() + (if d > 0 { "+" } else { "" }) + d.to_string()
  }
}

///|
/// A positive slide moves text right on N/S and down on E/W. Clamp to
/// the half edge to keep the connector perpendicular even on small boxes.
fn Anchor::edge(self : Anchor) -> Anchor {
  match self {
    Slide(North, _) => N
    Slide(South, _) => S
    Slide(East, _) => E
    Slide(West, _) => W
    _ => self
  }
}

///|
let slides : Array[Anchor] = {
  let sites : Array[Anchor] = []
  for d in [4, 8, 16] {
    sites.append([
      Slide(North, d),
      Slide(North, -d),
      Slide(South, d),
      Slide(South, -d),
    ])
    if d <= 8 {
      sites.append([
        Slide(East, -d),
        Slide(East, d),
        Slide(West, -d),
        Slide(West, d),
      ])
    }
  }
  sites
}

///|
fn Anchor::supported(self : Anchor) -> Bool {
  !(self is Slide(_, _)) || slides.contains(self)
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
  let edge = anchor.edge()
  let shift = match anchor {
    Slide(_, d) => d
    _ => 0
  }
  let x = match edge {
    E | NE | SE => self.x + gap
    W | NW | SW => self.x - gap - self.w
    _ => self.x - self.w / 2 + shift.clamp(min=-(self.w / 2), max=self.w / 2)
  }
  let y = match edge {
    S | SE | SW => self.y + gap
    N | NE | NW => self.y - gap - self.h
    _ => self.y - self.h / 2 + shift.clamp(min=-(self.h / 2), max=self.h / 2)
  }
  { id: self.id, anchor, rect: { x, y, w: self.w, h: self.h, }, }
}
