///|
pub fn Reason::name(self : Reason) -> String {
  match self {
    Outside => "outside"
    Obstacle => "obstacle"
    Marker => "marker"
    Mixed => "mixed"
    Conflict => "conflict"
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
