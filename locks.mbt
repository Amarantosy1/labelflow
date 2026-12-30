///|
/// Reserve an exact anchor and axis gap, or the first legal site for a
/// previously hidden point. Locks follow stable IDs, not viewport pixels.
#derive(Eq, Debug)
pub(all) struct LabelLock {
  id : String
  position : (Anchor, Int32)?
}

///|
fn check_lock(
  lock : LabelLock,
  seen : Map[String, Bool],
) -> Unit raise InvalidScene {
  guard valid_name(lock.id) && !seen.contains(lock.id) else {
    raise InvalidScene("invalid or duplicate lock id: \{lock.id}")
  }
  if lock.position is Some((a, gap)) &&
    (!a.supported() || !dense_gaps.contains(gap)) {
    raise InvalidScene("unsupported lock position: \{a.name()}/\{gap}")
  }
  seen[lock.id] = true
}

///|
/// Read an ordered list of {"id":...} or {"id":...,"anchor":...,"gap":...}.
/// Full exported reports may also supply the array in their locks field.
pub fn parse_locks(input : StringView) -> Array[LabelLock] raise InvalidScene {
  let value = @json.parse(input, reject_duplicate_keys=true) catch {
    err => raise InvalidScene("invalid locks JSON: \{err}")
  }
  let rows = match value {
    Array(items) => items
    Object(obj) if obj.get("locks") is Some(Array(items)) => items
    _ => raise InvalidScene("expected an array of locks")
  }
  let seen : Map[String, Bool] = Map([])
  let result = []
  for i, row in rows {
    guard row is Object(fields) && fields.get("id") is Some(String(id)) else {
      raise InvalidScene("locks[\{i}]: missing id")
    }
    let position = match (fields.get("anchor"), fields.get("gap")) {
      (None, None) => None
      (Some(String(s)), Some(v)) => {
        let gap : Int32 = @json.from_json(v) catch {
          _ => raise InvalidScene("locks[\{i}]: expected integer gap")
        }
        Some((read_anchor(s, "locks[\{i}]"), gap))
      }
      _ => raise InvalidScene("locks[\{i}]: expected both anchor and gap")
    }
    let lock : LabelLock = { id, position, }
    check_lock(lock, seen)
    result.push(lock)
  }
  result
}

///|
/// Earlier locks win. Absent IDs can reappear on another frame. A blocked
/// lock stays hidden, never overriding geometry or slipping to another site.
fn reserve(
  groups : Array[Candidates],
  locks : Array[LabelLock],
  routes : Routes,
) -> Map[String, Placement?] raise InvalidScene {
  let chosen : Map[String, Placement?] = Map([])
  if locks.is_empty() {
    return chosen
  }
  let ids : Map[String, Int32] = Map([])
  let seen : Map[String, Bool] = Map([])
  for i, g in groups {
    ids[g.point.id] = i
  }
  for lock in locks {
    check_lock(lock, seen)
    guard ids.get(lock.id) is Some(i) else { continue }
    let g = groups[i]
    chosen[lock.id] = None
    for site in g.choices {
      if lock.position is Some((anchor, gap)) &&
        (site.anchor != anchor || g.point.leader(site).gap() != gap) {
        continue
      }
      if !routes.blocked(g.point, site) {
        routes.put(i, g.point, site)
        chosen[lock.id] = Some(site)
        break
      }
    }
  }
  chosen
}

///|
/// Solve a dense frame with hard reservations before ordinary priorities.
/// Pass the same locks to verify when auditing an exported layout.
pub fn Scene::locked_layout(
  self : Scene,
  locks : Array[LabelLock],
  previous? : Map[String, Anchor],
  strategy~ : Strategy = Dense,
) -> Layout raise InvalidScene {
  guard strategy.uses_leaders() else {
    raise InvalidScene("locks require dense or joint placement")
  }
  let plan = solve_dense(
    self.collect_candidates(false, true, dense=true, locks~),
    locks~,
    previous?,
    strategy~,
  )
  let errors = self.verify(plan, strategy~, locks~)
  if !errors.is_empty() {
    raise InvalidScene(errors.join("; "))
  }
  plan
}
