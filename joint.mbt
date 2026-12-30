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
  targets? : Array[Placement?],
  compact~ : Bool = false,
) -> Unit {
  fn cost(i : Int32, site : Placement, line : Leader) -> Int32 {
    guard targets is Some(wanted) else { return line.cost() }
    let length = line.cost() / 1000
    guard wanted[i] is Some(target) else { return length }
    // Same-size boxes: the difference in top-left corners is also the
    // difference in centers. Cap extreme sizes before squaring or summing.
    let dx = (target.rect.x - site.rect.x).abs().clamp(min=0, max=2000)
    let dy = (target.rect.y - site.rect.y).abs().clamp(min=0, max=2000)
    let jump = if dx * dx + dy * dy >= 144 { 800 } else { 0 }
    let turn = if site.anchor.edge() != target.anchor.edge() { 60 } else { 0 }
    12 * (dx + dy) + jump + turn + length
  }
  let mut retry = false
  fn attempt(root : Int32, refine : Bool, budget : Int32) {
    let pending = [root]
    let trial : Array[Proposal] = []
    let mut best : Array[Proposal] = []
    let mut best_delta = if refine { 0 } else { 1000000 }
    let mut remaining = budget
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
        Some(line) => cost(i, result[i].unwrap(), line)
      }
      for site in g.choices {
        if remaining == 0 {
          break
        }
        remaining -= 1
        let line = g.point.leader(site)
        if compact &&
          depth > 0 &&
          targets is Some(hints) &&
          hints[i] is Some(target) &&
          result[i] == Some(target) &&
          target.anchor.edge() != site.anchor.edge() {
          continue
        }
        let score = cost(i, site, line)
        if refine && depth == 0 && score >= old {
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
          search(depth + 1, delta + score - old)
          ignore(trial.pop())
        }
        while pending.length() > size {
          ignore(pending.pop())
        }
      }
    }
    search(0, 0)
    if remaining == 0 || !best.is_empty() {
      retry = true
    }
    for proposal in best {
      routes.put(proposal.slot, groups[proposal.slot].point, proposal.site)
      result[proposal.slot] = Some(proposal.site)
    }
  }
  if targets is Some(wanted) {
    // Search close sites first so the work bound does not favor east.
    for i in order {
      if wanted[i] is Some(_) && result[i] != wanted[i] {
        let g = groups[i]
        // A dense group can have 196 choices. Compute the connector and
        // motion penalty once per choice rather than once per comparison.
        let ranked = g.choices.map(s => (cost(i, s, g.point.leader(s)), s))
        ranked.sort_by((a, b) => a.0.compare(b.0))
        for k, entry in ranked {
          g.choices[k] = entry.1
        }
      }
    }
    // A neighbouring refinement may have freed space for an earlier label.
    // Only retry unresolved targets, once. Never move pinned IDs.
    for pass in 0..<2 {
      let budget = if pass == 0 { 256 } else { 512 }
      for i in order {
        if wanted[i] is Some(_) && result[i] is None {
          attempt(i, false, budget)
        }
      }
      for i in order {
        if wanted[i] is Some(_) &&
          result[i] is Some(_) &&
          wanted[i] != result[i] {
          attempt(i, true, budget)
        }
      }
      if !retry {
        break
      }
    }
    return
  }
  for i in order {
    if result[i] is None && !groups[i].choices.is_empty() {
      attempt(i, false, 256)
    }
  }
  for i in order {
    if routes.paths[i] is Some(line) && line.gap() > 6 {
      attempt(i, true, 256)
    }
  }
}
