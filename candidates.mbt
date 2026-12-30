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
/// Near anchors followed by increasing offsets. Extended leaders must
/// stay clear of every other marker, even one whose label cannot fit.
pub fn Scene::dense_candidates(
  self : Scene,
) -> Array[Candidates] raise InvalidScene {
  self.collect_candidates(false, true, dense=true)
}

///|
fn Scene::collect_candidates(
  self : Scene,
  right_only : Bool,
  indexed : Bool,
  dense~ : Bool = false,
  locks~ : Array[LabelLock] = [],
  shifted~ : Map[String, Anchor] = Map([]),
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
  // Only explicitly requested slides extend an independent layout.
  let requested : Map[String, Anchor] = Map([])
  for lock in locks {
    if lock.position is Some((a, _)) && a is Slide(_, _) {
      requested[lock.id] = a
    }
  }
  let gaps = if dense { dense_gaps } else { [6] }
  self.points.mapi((i, point) => {
    let choices = []
    let mut clipped = 0
    let mut blocked = 0
    let mut covered = 0
    let directions = if right_only {
      anchors
    } else if requested.get(point.id) is Some(a) {
      anchors + [a]
    } else if shifted.get(point.id) is Some(a) {
      anchors + [a]
    } else {
      anchors
    }
    for gap in gaps {
      for a in directions {
        let site = point.offset(a, gap)
        if !viewport.contains(site.rect) {
          clipped += 1
        } else if obstacles.intersects(site.rect) {
          blocked += 1
        } else if markers.intersects(site.rect) ||
          (
            gap > 6 &&
            ({
              let line = point.leader(site)
              markers.any_hit(line.bounds(), j => {
                i != j && line.hits(self.points[j].marker())
              })
            })
          ) {
          covered += 1
        } else {
          choices.push(site)
        }
      }
    }
    { point, choices, clipped, blocked, covered, }
  })
}
