///|
/// Return point-relative motion hints. Never reuse absolute viewport positions.
pub fn Scene::motion_hints(
  self : Scene,
  plan : Layout,
) -> Map[String, (Anchor, Int32)] raise InvalidScene {
  let by_id : Map[String, Point] = Map([])
  for p in self.points {
    by_id[p.id] = p
  }
  let hints : Map[String, (Anchor, Int32)] = Map([])
  for s in plan.placed {
    guard by_id.get(s.id) is Some(p) && !hints.contains(s.id) else {
      raise InvalidScene("invalid motion hint id: \{s.id}")
    }
    let gap = p.leader(s).gap()
    guard dense_gaps.contains(gap) && p.offset(s.anchor, gap) == s else {
      raise InvalidScene("placement does not match point: \{s.id}")
    }
    hints[s.id] = (s.anchor, gap)
  }
  hints
}

///|
/// Read the visible anchor and axis gap, treating compact reports as gap 6.
pub fn parse_motion(
  input : StringView,
) -> Map[String, (Anchor, Int32)] raise InvalidScene {
  let value = @json.parse(input, reject_duplicate_keys=true) catch {
    err => raise InvalidScene("invalid previous JSON: \{err}")
  }
  guard value is Object(fields) && fields.get("placed") is Some(Array(items)) else {
    raise InvalidScene("invalid previous report")
  }
  let hints : Map[String, (Anchor, Int32)] = Map([])
  for i, item in items {
    guard item is Object(row) &&
      row.get("id") is Some(String(id)) &&
      valid_name(id) &&
      !hints.contains(id) &&
      row.get("anchor") is Some(String(a)) else {
      raise InvalidScene("invalid previous placed[\{i}]")
    }
    let gap : Int32 = match row.get("gap") {
      None => 6
      Some(v) =>
        @json.from_json(v) catch {
          _ => raise InvalidScene("invalid previous gap for \{id}")
        }
    }
    guard dense_gaps.contains(gap) else {
      raise InvalidScene("unsupported previous gap for \{id}")
    }
    hints[id] = (read_anchor(a, "previous placed[\{i}]"), gap)
  }
  hints
}

///|
/// Stabilize against the last frame without sacrificing fresh visible IDs.
/// Reservations remain hard constraints, motion hints are soft preferences.
pub fn Scene::track(
  self : Scene,
  previous : Map[String, (Anchor, Int32)],
  strategy~ : Strategy = Repair,
  locks~ : Array[LabelLock] = [],
) -> Layout raise InvalidScene {
  if !strategy.uses_leaders() && !locks.is_empty() {
    raise InvalidScene("locks require dense or joint placement")
  }
  for id, hint in previous {
    guard valid_name(id) && dense_gaps.contains(hint.1) else {
      raise InvalidScene("invalid previous placement: \{id}")
    }
  }
  if strategy is Right {
    return self.checked_layout(strategy~)
  }
  let groups = self.collect_candidates(
    false,
    true,
    dense=strategy.uses_leaders(),
  )
  let plan = solve_dense(groups, locks~, tracking=previous, strategy~)
  let errors = self.verify(plan, strategy~, locks~)
  if !errors.is_empty() {
    raise InvalidScene(errors.join("; "))
  }
  plan
}
