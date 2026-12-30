///|
/// Audit a layout without running the solver. Report coverage, anchor,
/// static geometry and pairwise errors. A conflict must have no free anchor.
/// This checks feasibility and maximality, not global optimality or tie breaks.
pub fn Scene::verify(
  self : Scene,
  plan : Layout,
  strategy~ : Strategy = Repair,
  locks~ : Array[LabelLock] = [],
) -> Array[String] raise InvalidScene {
  let shifted : Map[String, Anchor] = Map([])
  for p in plan.placed {
    if p.anchor is Slide(_, _) && p.anchor.supported() {
      shifted[p.id] = p.anchor
    }
  }
  let groups = self.collect_candidates(
    strategy is Right,
    true,
    dense=strategy.uses_leaders(),
    locks~,
    shifted~,
  )
  verify_candidates(groups, plan, strategy, locks)
}

///|
/// Audit indexes and seen IDs are always independent for each result.
fn verify_candidates(
  groups : Array[Candidates],
  plan : Layout,
  strategy : Strategy,
  locks : Array[LabelLock],
) -> Array[String] raise InvalidScene {
  let pins : Map[String, Placement?] = if locks.is_empty() {
    Map([])
  } else if strategy.uses_leaders() {
    reserve(groups, locks, Routes::new(groups.length()))
  } else {
    raise InvalidScene("locks require dense or joint placement")
  }
  let routes = if strategy.uses_leaders() {
    Some(Routes::new(plan.placed.length()))
  } else {
    None
  }
  let input : Map[String, Candidates] = Map([])
  let seen : Map[String, Bool] = Map([])
  let errors = []
  for g in groups {
    input[g.point.id] = g
  }
  let accepted = RectIndex::new(plan.placed.length(), true)
  let overlaps : Array[Int32] = []
  for i, p in plan.placed {
    guard input.get(p.id) is Some(g) else {
      errors.push("unknown id: \{p.id}")
      continue
    }
    if seen.contains(p.id) {
      errors.push("duplicate id: \{p.id}")
    }
    seen[p.id] = true
    if pins.get(p.id) is Some(expected) && expected != Some(p) {
      errors.push("violated lock: \{p.id}")
    }
    guard g.choices.contains(p) else {
      errors.push("invalid anchor or blocked box: \{p.id}")
      continue
    }
    // Grid traversal order is spatial. Diagnostics follow the original plan.
    ignore(
      accepted.any_hit(p.rect, j => {
        overlaps.push(j)
        false
      }),
    )
    overlaps.sort()
    for j in overlaps {
      errors.push("overlap: \{p.id} and \{plan.placed[j].id}")
    }
    overlaps.clear()
    if routes is Some(index) {
      if index.blocked(g.point, p) && !accepted.intersects(p.rect) {
        errors.push("leader conflict: \{p.id}")
      }
      index.put(i, g.point, p)
    }
    accepted.insert(i, p.rect)
  }
  for h in plan.hidden {
    guard input.get(h.id) is Some(g) else {
      errors.push("unknown id: \{h.id}")
      continue
    }
    if seen.contains(h.id) {
      errors.push("duplicate id: \{h.id}")
    }
    seen[h.id] = true
    if pins.get(h.id) is Some(expected) {
      if expected is Some(_) || h.reason != Locked {
        errors.push("violated lock: \{h.id}")
      }
      continue
    }
    if h.reason != g.reason() {
      errors.push("wrong reason: \{h.id}")
    }
    for choice in g.choices {
      let free = match routes {
        Some(index) => !index.blocked(g.point, choice)
        None => !accepted.intersects(choice.rect)
      }
      if free {
        errors.push("free anchor for hidden label: \{h.id}")
        break
      }
    }
  }
  for group in groups {
    let p = group.point
    if !seen.contains(p.id) {
      errors.push("missing id: \{p.id}")
    }
  }
  errors
}

///|
/// Generate and audit before handing a result to a renderer or exporter.
pub fn Scene::checked_layout(
  self : Scene,
  strategy~ : Strategy = Repair,
) -> Layout raise InvalidScene {
  let plan = self.layout(strategy~)
  self.audit_result(plan, strategy)
}

///|
fn Scene::audit_result(
  self : Scene,
  plan : Layout,
  strategy : Strategy,
) -> Layout raise InvalidScene {
  let errors = self.verify(plan, strategy~)
  if !errors.is_empty() {
    raise InvalidScene(errors.join("; "))
  }
  plan
}
