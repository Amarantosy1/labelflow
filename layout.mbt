///|
/// Right uses one anchor per point; Greedy tries all eight. Repair also moves
/// one blocker at a time without dropping previously placed points.
/// Dense adds routed, variable-distance placements after repair.
/// Joint retains those IDs and searches for coordinated local moves.
#derive(Eq, Debug)
pub(all) enum Strategy {
  Right
  Greedy
  Repair
  Dense
  Joint
}

///|
pub fn Strategy::uses_leaders(self : Strategy) -> Bool {
  self is Dense || self is Joint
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
  Locked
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
fn priority_order(groups : Array[Candidates]) -> Array[Int32] {
  let order = Array::makei(groups.length(), i => i)
  order.sort_by((i, j) => {
    let by_priority = groups[j].point.priority.compare(groups[i].point.priority)
    if by_priority != 0 {
      by_priority
    } else {
      i.compare(j)
    }
  })
  order
}

///|
fn solve(
  groups : Array[Candidates],
  repair : Bool,
  indexed~ : Bool = true,
  previous? : Map[String, Anchor],
) -> Array[Placement?] {
  let order = priority_order(groups)
  let result : Array[Placement?] = Array::make(groups.length(), None)
  let occupied = RectIndex::new(groups.length(), indexed)
  for i in order {
    for site in groups[i].choices {
      if !occupied.intersects(site.rect) {
        occupied.insert(i, site.rect)
        result[i] = Some(site)
        break
      }
    }
  }
  if repair {
    for i in order {
      if result[i] is None {
        try_move(i, groups, result, occupied)
      }
    }
  }
  if previous is Some(history) {
    restore_anchors(groups, order, result, occupied, history)
  }
  if repair || previous is Some(_) {
    // A later move can unlock a position for an earlier point.
    for i in order {
      if result[i] is None {
        for site in groups[i].choices {
          if !occupied.intersects(site.rect) {
            occupied.insert(i, site.rect)
            result[i] = Some(site)
            break
          }
        }
      }
    }
  }
  result
}

///|
/// Higher integer priority places first. Ties retain input order.
pub fn Scene::layout(
  self : Scene,
  strategy~ : Strategy = Repair,
) -> Layout raise InvalidScene {
  if strategy.uses_leaders() {
    return solve_dense(self.dense_candidates(), joint=strategy is Joint)
  }
  let groups = self.candidates(right_only=strategy is Right)
  let result = solve(groups, strategy is Repair)
  to_layout(groups, result)
}

///|
fn to_layout(groups : Array[Candidates], result : Array[Placement?]) -> Layout {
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
