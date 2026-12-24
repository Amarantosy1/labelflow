///|
/// Right uses one anchor per point; Greedy tries all eight.
#derive(Eq, Debug)
pub(all) enum Strategy {
  Right
  Greedy
}

///|
/// Mixed means multiple static constraints removed all anchors.
#derive(Eq, Debug)
pub(all) enum Reason {
  Outside
  Obstacle
  Marker
  Mixed
  Conflict
}

///|
#derive(Eq, Debug)
pub(all) struct Hidden {
  id : String
  reason : Reason
}

///|
/// Each input id occurs exactly once. Both lists preserve source order.
#derive(Eq, Debug)
pub(all) struct Layout {
  placed : Array[Placement]
  hidden : Array[Hidden]
}

///|
fn Candidates::reason(self : Candidates) -> Reason {
  if !self.choices.is_empty() {
    Conflict
  } else if self.blocked == 0 && self.covered == 0 {
    Outside
  } else if self.clipped == 0 && self.covered == 0 {
    Obstacle
  } else if self.clipped == 0 && self.blocked == 0 {
    Marker
  } else {
    Mixed
  }
}

///|
fn solve(groups : Array[Candidates]) -> Array[Placement?] {
  let order = Array::makei(groups.length(), i => i)
  order.sort_by((i, j) => {
    let by_priority = groups[j].point.priority.compare(groups[i].point.priority)
    if by_priority != 0 {
      by_priority
    } else {
      i.compare(j)
    }
  })
  let result : Array[Placement?] = Array::make(groups.length(), None)
  let occupied : Array[Rect] = []
  for i in order {
    for site in groups[i].choices {
      if !occupied.any(r => r.overlaps(site.rect)) {
        occupied.push(site.rect)
        result[i] = Some(site)
        break
      }
    }
  }
  result
}

///|
/// Higher integer priority places first. Ties retain input order.
pub fn Scene::layout(
  self : Scene,
  strategy~ : Strategy = Greedy,
) -> Layout raise InvalidScene {
  let groups = self.candidates(right_only=strategy is Right)
  let result = solve(groups)
  let placed = []
  let hidden = []
  for i, g in groups {
    match result[i] {
      Some(site) => placed.push(site)
      None => hidden.push({ id: g.point.id, reason: g.reason(), })
    }
  }
  { placed, hidden, }
}
