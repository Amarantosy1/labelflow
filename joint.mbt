///|
/// Integer millipixels make tie-breaking reproducible across backends.
/// Directions are axial or diagonal, so no square root is needed.
fn Leader::cost(self : Leader) -> Int32 {
  self.gap() *
  (if self.x1 == self.x2 || self.y1 == self.y2 { 1000 } else { 1414 })
}

///|
priv struct Proposal {
  slot : Int32
  site : Placement
  line : Leader
}

///|
/// Two pending placements are not yet in the spatial indexes.
fn Proposal::touches(self : Proposal, other : Proposal) -> Bool {
  let a = self.line.gap() > 6
  let b = other.line.gap() > 6
  self.site.rect.overlaps(other.site.rect) ||
  (a && self.line.hits(other.site.rect)) ||
  (b && other.line.hits(self.site.rect)) ||
  ((a || b) && self.line.crosses(other.line))
}

///|
/// Each attempt can change the target and up to two existing labels.
/// Pending IDs include displaced labels still waiting for a new position.
/// No writes to the live index until a complete solution wins.
fn improve_routes(
  groups : Array[Candidates],
  order : Array[Int32],
  result : Array[Placement?],
  routes : Routes,
  pinned : Map[String, Placement?],
) -> Unit {
  fn attempt(root : Int32, shorten : Bool) {
    let pending = [root]
    let trial : Array[Proposal] = []
    let mut best : Array[Proposal] = []
    let mut best_delta = if shorten { 0 } else { 1000000 }
    let mut remaining = 256
    fn search(depth : Int32, delta : Int32) -> Unit {
      if depth == pending.length() {
        if delta < best_delta ||
          (delta == best_delta && trial.length() < best.length()) {
          best_delta = delta
          best = trial.copy()
        }
        return
      }
      let i = pending[depth]
      let g = groups[i]
      let old = match routes.paths[i] {
        None => 0
        Some(line) => line.cost()
      }
      for site in g.choices {
        if remaining == 0 {
          break
        }
        remaining -= 1
        let line = g.point.leader(site)
        if shorten && depth == 0 && line.cost() >= old {
          continue
        }
        let proposal = { slot: i, site, line, }
        if trial.any(other => proposal.touches(other)) {
          continue
        }
        let size = pending.length()
        let blocked = routes.any_conflict(g.point, site, j => {
          if pending.contains(j) {
            false
          } else if pending.length() == 3 || pinned.contains(groups[j].point.id) {
            true
          } else {
            pending.push(j)
            false
          }
        })
        if !blocked {
          trial.push(proposal)
          search(depth + 1, delta + line.cost() - old)
          ignore(trial.pop())
        }
        while pending.length() > size {
          ignore(pending.pop())
        }
      }
    }
    search(0, 0)
    for proposal in best {
      routes.put(proposal.slot, groups[proposal.slot].point, proposal.site)
      result[proposal.slot] = Some(proposal.site)
    }
  }
  for i in order {
    if result[i] is None && !groups[i].choices.is_empty() {
      attempt(i, false)
    }
  }
  for i in order {
    if routes.paths[i] is Some(line) && line.gap() > 6 {
      attempt(i, true)
    }
  }
}
