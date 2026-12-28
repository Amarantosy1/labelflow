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
  if self.boxes.any_hit(site.rect, j => j != skip) {
    return true
  }
  let line = point.leader(site)
  let long = line.gap() > 6
  if long &&
    self.boxes.any_hit(line.bounds(), j => {
      j != skip && line.hits(self.boxes.boxes[j].unwrap())
    }) {
    return true
  }
  if self.lines.any_hit(site.rect, j => {
      let other = self.paths[j].unwrap()
      j != skip && other.gap() > 6 && other.hits(site.rect)
    }) {
    return true
  }
  self.lines.any_hit(line.bounds(), j => {
    let other = self.paths[j].unwrap()
    j != skip && (long || other.gap() > 6) && line.crosses(other)
  })
}

///|
/// Preserve the compact repair solution before adding any remote labels.
/// History may move a visible label, but never evict one or lengthen its leader.
fn solve_dense(
  groups : Array[Candidates],
  previous? : Map[String, Anchor],
) -> Layout {
  let compact = groups.map(g => {
    ..g,
    choices: g.choices.filter(s => g.point.leader(s).gap() == 6),
  })
  let result = solve(compact, true)
  let routes = Routes::new(groups.length())
  for i, site in result {
    if site is Some(p) {
      routes.put(i, groups[i].point, p)
    }
  }
  let order = priority_order(groups)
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
  to_layout(groups, result)
}
