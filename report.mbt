///|
pub fn Reason::name(self : Reason) -> String {
  match self {
    Outside => "outside"
    Obstacle => "obstacle"
    Marker => "marker"
    Mixed => "mixed"
    Conflict => "conflict"
    Locked => "locked"
  }
}

///|
/// Stable, backend-neutral data for rendering or use in a CI report.
pub fn Layout::report(self : Layout) -> Json {
  let placed : Array[Json] = self.placed.map(p => {
    let row : Json = {
      "id": p.id,
      "anchor": p.anchor.name(),
      "rect": @json.to_json(p.rect),
    }
    row
  })
  let hidden : Array[Json] = self.hidden.map(h => {
    let row : Json = { "id": h.id, "reason": h.reason.name() }
    row
  })
  {
    "total": placed.length() + hidden.length(),
    "visible": placed.length(),
    "placed": Json::array(placed),
    "hidden": Json::array(hidden),
  }
}

///|
/// Extend a report with attachment distances and exact connector endpoints.
/// The caller supplies a layout for this scene, so no pixel origin is inferred.
pub fn Scene::leader_report(
  self : Scene,
  plan : Layout,
  locks~ : Array[LabelLock] = [],
) -> Json raise InvalidScene {
  let points : Map[String, Point] = Map([])
  for p in self.points {
    points[p.id] = p
  }
  let report = plan.report()
  guard report is Object(fields) && fields.get("placed") is Some(Array(rows)) else {
    raise InvalidScene("invalid layout report")
  }
  fields["locks"] = Json::array(
    locks.map(lock => {
      match lock.position {
        None => { "id": lock.id }
        Some((a, gap)) => { "id": lock.id, "anchor": a.name(), "gap": gap }
      }
    }),
  )
  for i, site in plan.placed {
    guard points.get(site.id) is Some(p) && rows[i] is Object(row) else {
      raise InvalidScene("missing point: \{site.id}")
    }
    let leader = p.leader(site)
    row["gap"] = @json.to_json(leader.gap())
    row["leader"] = @json.to_json(leader)
  }
  report
}
