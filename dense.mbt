///|
/// Separate indexes for text and connectors. Only a connector longer
/// than the standard six-pixel attachment adds routing constraints.
priv struct Routes {
  boxes : RectIndex
  lines : RectIndex
  paths : Array[Leader?]
}

///|
fn Routes::new(n : Int32) -> Routes {
  {
    boxes: RectIndex::new(n, true),
    lines: RectIndex::new(n, true),
    paths: Array::make(n, None),
  }
}

///|
fn Routes::put(
  self : Routes,
  i : Int32,
  point : Point,
  site : Placement,
) -> Unit {
  let line = point.leader(site)
  if self.paths[i] is Some(_) {
    self.boxes.relocate(i, site.rect)
    self.lines.relocate(i, line.bounds())
  } else {
    self.boxes.insert(i, site.rect)
    self.lines.insert(i, line.bounds())
  }
  self.paths[i] = Some(line)
}

///|
fn Routes::blocked(
  self : Routes,
  point : Point,
  site : Placement,
  skip~ : Int32 = -1,
) -> Bool {
  self.any_conflict(point, site, j => j != skip)
}

///|
/// A slot can be hit through both its box and path. The visitor may stop early.
fn Routes::any_conflict(
  self : Routes,
  point : Point,
  site : Placement,
  accept : (Int32) -> Bool,
) -> Bool {
  if self.boxes.any_hit(site.rect, accept) {
    return true
  }
  let line = point.leader(site)
  let long = line.gap() > 6
  if long &&
    self.boxes.any_hit(line.bounds(), j => {
      line.hits(self.boxes.boxes[j].unwrap()) && accept(j)
    }) {
    return true
  }
  if self.lines.any_hit(site.rect, j => {
      let other = self.paths[j].unwrap()
      other.gap() > 6 && other.hits(site.rect) && accept(j)
    }) {
    return true
  }
  self.lines.any_hit(line.bounds(), j => {
    let other = self.paths[j].unwrap()
    (long || other.gap() > 6) && line.crosses(other) && accept(j)
  })
}

///|
/// Preserve the compact repair solution before adding any remote labels.
/// Tracking may retain a longer legal leader. Direction-only history
/// retains the original gap ceiling. Neither may evict a fresh label.
fn solve_dense(
  groups : Array[Candidates],
  previous? : Map[String, Anchor],
  locks~ : Array[LabelLock] = [],
  strategy~ : Strategy = Dense,
) -> Layout raise InvalidScene {
  solve_routes(groups, strategy, locks, previous~, tracking=None, paired=false).1
}

///|
/// Only materialize the independent layout when both results are requested.
fn solve_routes(
  groups : Array[Candidates],
  strategy : Strategy,
  locks : Array[LabelLock],
  previous~ : Map[String, Anchor]?,
  tracking~ : (Map[String, (Anchor, Int32)], Array[Candidates])?,
  paired~ : Bool,
) -> (Layout, Layout) raise InvalidScene {
  let routes = Routes::new(groups.length())
  let pinned = reserve(groups, locks, routes)
  let compact = groups.map(g => {
    ..g,
    choices: if pinned.contains(g.point.id) {
      []
    } else {
      g.choices.filter(s => {
        g.point.leader(s).gap() == 6 &&
        (pinned.is_empty() || !routes.blocked(g.point, s))
      })
    },
  })
  let result = solve(compact, !(strategy is Greedy))
  for i, site in result {
    if pinned.get(groups[i].point.id) is Some(chosen) {
      result[i] = chosen
    } else if site is Some(p) {
      routes.put(i, groups[i].point, p)
    }
  }
  let order = priority_order(groups).filter(i => {
    !pinned.contains(groups[i].point.id)
  })
  fn fill(sites : Array[Candidates]) {
    for i in order {
      if result[i] is Some(_) {
        continue
      }
      let g = sites[i]
      for s in g.choices {
        if !routes.blocked(g.point, s) {
          routes.put(i, g.point, s)
          result[i] = Some(s)
          break
        }
      }
    }
  }
  fill(groups)
  if strategy is Joint {
    improve_routes(groups, order, result, routes, pinned)
    fill(groups)
  }
  fn finish() -> Layout {
    let plan = to_layout(groups, result)
    for i, h in plan.hidden {
      if pinned.contains(h.id) {
        plan.hidden[i] = { ..h, reason: Locked, }
      }
    }
    plan
  }
  // Capture a detached layout before tracking mutates the route indexes.
  let baseline = if paired { Some(finish()) } else { None }
  if tracking is Some((history, expanded)) && !history.is_empty() {
    // Limit slides to IDs present in either solution. Never introduce a
    // new label solely because a transient slide became available.
    for i, g in groups {
      if result[i] is None && !history.contains(g.point.id) {
        expanded[i] = g
      }
    }
    let targets = groups.map(g => {
      match history.get(g.point.id) {
        Some((a, gap)) => Some(g.point.offset(a, gap))
        None => None
      }
    })
    // Restore exact offsets before coordinating the remaining conflicts.
    for i in order {
      guard targets[i] is Some(target) &&
        result[i] is Some(site) &&
        target != site &&
        expanded[i].choices.contains(target) else {
        continue
      }
      if !routes.blocked(groups[i].point, target, skip=i) {
        result[i] = Some(target)
        routes.put(i, groups[i].point, target)
      }
    }
    improve_routes(
      expanded,
      order,
      result,
      routes,
      pinned,
      targets~,
      compact=!strategy.uses_leaders(),
    )
    fill(expanded)
  }
  if previous is Some(history) {
    for i in order {
      let g = groups[i]
      guard result[i] is Some(site) &&
        history.get(site.id) is Some(wanted) &&
        wanted.edge() != site.anchor else {
        continue
      }
      let gap = g.point.leader(site).gap()
      for s in g.choices {
        if g.point.leader(s).gap() > gap {
          break
        }
        if s.anchor == wanted.edge() && !routes.blocked(g.point, s, skip=i) {
          routes.put(i, g.point, s)
          result[i] = Some(s)
          break
        }
      }
    }
    fill(groups)
  }
  let plan = finish()
  (baseline.unwrap_or(plan), plan)
}
