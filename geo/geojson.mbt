///|
/// A named GeoJSON Point in longitude/latitude order. Altitude is ignored.
#derive(Eq, Debug, ToJson)
pub(all) struct Location {
  id : String
  name : String
  coordinates : (Double, Double)
  priority : Int32
}

///|
#derive(Debug)
pub suberror InvalidGeoJSON {
  InvalidGeoJSON(String)
}

///|
fn single_line(value : String) -> Bool {
  if value.trim().is_empty() {
    return false
  }
  for ch in value {
    if ch < ' ' ||
      ch == '\u{fffe}' ||
      ch == '\u{ffff}' ||
      ch == '\u{2028}' ||
      ch == '\u{2029}' {
      return false
    }
  }
  true
}

///|
fn read_id(
  value : Json?,
  path : String,
  index : Int32,
) -> String raise InvalidGeoJSON {
  match value {
    None => "point-\{index+1}"
    Some(String(s)) if single_line(s) => s
    Some(Number(n, ..)) if n.abs() <= 9007199254740991.0 && n.round() == n =>
      n.to_int64().to_string()
    _ =>
      raise InvalidGeoJSON(
        "\{path}: expected a nonblank string or safe integer id",
      )
  }
}

///|
fn read_location(
  feature : Json,
  index : Int32,
  label : String,
) -> Location raise InvalidGeoJSON {
  let path = "features[\{index}]"
  guard feature is Object(f) && f.get("type") is Some(String("Feature")) else {
    raise InvalidGeoJSON("\{path}: expected Feature")
  }
  guard f.get("geometry") is Some(Object(g)) &&
    g.get("type") is Some(String("Point")) else {
    raise InvalidGeoJSON("\{path}.geometry: expected Point")
  }
  let (lon, lat) = match g.get("coordinates") {
    Some(Array([Number(x, ..), Number(y, ..)])) => (x, y)
    Some(Array([Number(x, ..), Number(y, ..), Number(z, ..)])) if z.is_finite() =>
      (x, y)
    _ =>
      raise InvalidGeoJSON(
        "\{path}.geometry.coordinates: expected [longitude, latitude] with optional altitude",
      )
  }
  ignore(project(lon, lat)) catch {
    InvalidCoordinate(message) =>
      raise InvalidGeoJSON("\{path}.geometry.coordinates: \{message}")
  }
  guard f.get("properties") is Some(Object(props)) &&
    props.get(label) is Some(String(name)) &&
    single_line(name) else {
    raise InvalidGeoJSON(
      "\{path}.properties.\{label}: expected a nonblank single-line string",
    )
  }
  let raw_id = match f.get("id") {
    None => props.get("id")
    other => other
  }
  let id = read_id(raw_id, path, index)
  let priority : Int32 = match props.get("priority") {
    None => 0
    Some(v) =>
      @json.from_json(v) catch {
        _ =>
          raise InvalidGeoJSON(
            "\{path}.properties.priority: expected a 32-bit integer",
          )
      }
  }
  { id, name, coordinates: (lon, lat), priority, }
}

///|
/// Parse a Point Feature or a nonempty Point FeatureCollection. Feature IDs
/// take precedence over properties.id. Missing IDs use the one-based row.
/// No features are silently dropped. The first invalid row fails the import.
pub fn parse_geojson(
  input : StringView,
  label~ : String = "name",
  max_points~ : Int32 = 100000,
) -> Array[Location] raise InvalidGeoJSON {
  let value = @json.parse(input, reject_duplicate_keys=true) catch {
    err => raise InvalidGeoJSON("invalid JSON: \{err}")
  }
  guard value is Object(root) else {
    raise InvalidGeoJSON("expected a GeoJSON object")
  }
  if root.contains("crs") {
    raise InvalidGeoJSON(
      "crs: supply WGS84 longitude/latitude without a custom CRS",
    )
  }
  let rows = match root.get("type") {
    Some(String("Feature")) => [value]
    Some(String("FeatureCollection")) => {
      guard root.get("features") is Some(Array(items)) else {
        raise InvalidGeoJSON("features: expected an array")
      }
      items
    }
    _ => raise InvalidGeoJSON("expected Feature or FeatureCollection")
  }
  guard !rows.is_empty() && rows.length() <= max_points else {
    raise InvalidGeoJSON("features: expected 1..\{max_points} points")
  }
  let seen : Map[String, Bool] = Map([])
  let points = []
  for i, row in rows {
    let point = read_location(row, i, label)
    if seen.contains(point.id) {
      raise InvalidGeoJSON("features[\{i}]: duplicate id \{point.id}")
    }
    seen[point.id] = true
    points.push(point)
  }
  points
}
