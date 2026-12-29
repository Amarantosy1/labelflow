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
/// History may move a visible label, but never evict one or lengthen its leader.
fn solve_dense(
  groups : Array[Candidates],
  previous? : Map[String, Anchor],
  locks~ : Array[LabelLock] = [],
  joint~ : Bool = false,
) -> Layout raise InvalidScene {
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
  let result = solve(compact, true)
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
  fn fill() {
    for i in order {
      if result[i] is Some(_) {
        continue
      }
      let g = groups[i]
      for s in g.choices {
        if !routes.blocked(g.point, s) {
          routes.put(i, g.point, s)
          result[i] = Some(s)
          break
        }
      }
    }
  }
  fill()
  if joint {
    improve_routes(groups, order, result, routes, pinned)
    fill()
  }
  if previous is Some(history) {
    for i in order {
      let g = groups[i]
      guard result[i] is Some(site) &&
        history.get(site.id) is Some(wanted) &&
        wanted != site.anchor else {
        continue
      }
      let gap = g.point.leader(site).gap()
      for s in g.choices {
        if g.point.leader(s).gap() > gap {
          break
        }
        if s.anchor == wanted && !routes.blocked(g.point, s, skip=i) {
          routes.put(i, g.point, s)
          result[i] = Some(s)
          break
        }
      }
    }
    fill()
  }
  let plan = to_layout(groups, result)
  for i, h in plan.hidden {
    if pinned.contains(h.id) {
      plan.hidden[i] = { ..h, reason: Locked, }
    }
  }
  plan
}
