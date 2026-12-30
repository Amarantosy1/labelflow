///|
/// Snapshot the visible directions. Neither coordinates nor hidden IDs carry over.
pub fn Layout::anchors(self : Layout) -> Map[String, Anchor] {
  let history : Map[String, Anchor] = Map([])
  for site in self.placed {
    history[site.id] = site.anchor
  }
  history
}

///|
/// Start with a complete fresh solution. A previous anchor is a preference,
/// never permission to evict a currently visible label or reuse stale geometry.
fn restore_anchors(
  groups : Array[Candidates],
  order : Array[Int32],
  result : Array[Placement?],
  occupied : RectIndex,
  history : Map[String, Anchor],
) -> Unit {
  for i in order {
    guard result[i] is Some(site) &&
      history.get(site.id) is Some(wanted) &&
      wanted.edge() != site.anchor else {
      continue
    }
    for alt in groups[i].choices {
      if alt.anchor == wanted.edge() &&
        occupied.conflicts(alt.rect, skip=i) is Clear {
        occupied.relocate(i, alt.rect)
        result[i] = Some(alt)
        break
      }
    }
  }
}

///|
/// Recompute and audit a frame using stable IDs from the preceding layout.
/// All labels visible under a fresh run of this strategy remain visible.
/// Preferences are tried once in priority order. The input map is read only.
pub fn Scene::relayout(
  self : Scene,
  previous : Map[String, Anchor],
  strategy~ : Strategy = Repair,
) -> Layout raise InvalidScene {
  if strategy.uses_leaders() {
    return self.audit_result(
      solve_dense(self.dense_candidates(), previous~, strategy~),
      strategy,
    )
  }
  let groups = self.candidates(right_only=strategy is Right)
  let result = solve(groups, strategy is Repair, previous~)
  let plan = to_layout(groups, result)
  self.audit_result(plan, strategy)
}
