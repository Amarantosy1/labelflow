///|
/// Static feasibility for a single point. Counts are mutually exclusive:
/// clipping takes precedence over obstacles, then protected points.
#derive(Debug)
pub struct Candidates {
  point : Point
  choices : Array[Placement]
  clipped : Int32
  blocked : Int32
  covered : Int32
}

///|
fn Point::marker(self : Point) -> Rect {
  { x: self.x - 5, y: self.y - 5, w: 10, h: 10, }
}

///|
/// Compute legal positions independently of the solver. When right_only is
/// true the same filtering rules apply to the fixed-side control.
pub fn Scene::candidates(
  self : Scene,
  right_only~ : Bool = false,
) -> Array[Candidates] raise InvalidScene {
  self.collect_candidates(right_only, true)
}

///|
fn Scene::collect_candidates(
  self : Scene,
  right_only : Bool,
  indexed : Bool,
) -> Array[Candidates] raise InvalidScene {
  self.validate()
  let viewport : Rect = { x: 0, y: 0, w: self.width, h: self.height, }
  let markers = RectIndex::new(self.points.length(), indexed)
  for i, p in self.points {
    markers.insert(i, p.marker())
  }
  let obstacles = RectIndex::new(self.obstacles.length(), indexed)
  for i, r in self.obstacles {
    obstacles.insert(i, r)
  }
  let anchors : Array[Anchor] = if right_only {
    [E]
  } else {
    [E, W, N, S, NE, NW, SE, SW]
  }
  self.points.map(point => {
    let choices = []
    let mut clipped = 0
    let mut blocked = 0
    let mut covered = 0
    for a in anchors {
      let site = point.at(a)
      if !viewport.contains(site.rect) {
        clipped += 1
      } else if obstacles.intersects(site.rect) {
        blocked += 1
      } else if markers.intersects(site.rect) {
        covered += 1
      } else {
        choices.push(site)
      }
    }
    { point, choices, clipped, blocked, covered, }
  })
}
