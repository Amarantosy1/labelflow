///|
/// Audit a layout without running the solver. Report coverage, anchor,
/// static geometry and pairwise errors. A conflict must have no free anchor.
/// This checks feasibility and maximality, not global optimality or tie breaks.
pub fn Scene::verify(
  self : Scene,
  plan : Layout,
  strategy~ : Strategy = Repair,
) -> Array[String] raise InvalidScene {
  let groups = self.candidates(right_only=strategy is Right)
  let input : Map[String, Candidates] = Map([])
  let seen : Map[String, Bool] = Map([])
  let errors = []
  for g in groups {
    input[g.point.id] = g
  }
  let accepted : Array[Placement] = []
  for p in plan.placed {
    guard input.get(p.id) is Some(g) else {
      errors.push("unknown id: \{p.id}")
      continue
    }
    if seen.contains(p.id) {
      errors.push("duplicate id: \{p.id}")
    }
    seen[p.id] = true
    guard g.choices.contains(p) else {
      errors.push("invalid anchor or blocked box: \{p.id}")
      continue
    }
    for other in accepted {
      if p.rect.overlaps(other.rect) {
        errors.push("overlap: \{p.id} and \{other.id}")
      }
    }
    accepted.push(p)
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
    if h.reason != g.reason() {
      errors.push("wrong reason: \{h.id}")
    }
    for choice in g.choices {
      if !accepted.any(p => p.rect.overlaps(choice.rect)) {
        errors.push("free anchor for hidden label: \{h.id}")
        break
      }
    }
  }
  for p in self.points {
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
  let errors = self.verify(plan, strategy~)
  if !errors.is_empty() {
    raise InvalidScene(errors.join("; "))
  }
  plan
}
