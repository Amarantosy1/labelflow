///|
test "preserve order, names, optional altitude and stable IDs" {
  let input =
    #|{"type":"FeatureCollection","features":[
    #|{"type":"Feature","id":7,"properties":{"name":"桥","id":"other","priority":-2},"geometry":{"type":"Point","coordinates":[179.5,20,10]}},
    #|{"type":"Feature","properties":{"name":"A","id":"dock"},"geometry":{"type":"Point","coordinates":[-179,20]}},
    #|{"type":"Feature","properties":{"name":"B"},"geometry":{"type":"Point","coordinates":[-179,20]}}]}
  let points = @geo.parse_geojson(input[:])
  assert_true(points.map(p => p.id) == ["7", "dock", "point-3"])
  assert_eq(points[0].name, "桥")
  assert_eq(points[0].priority, -2)
  assert_eq(points[1].priority, 0)
  assert_true(points[0].coordinates == (179.5, 20.0))
  assert_true(
    (Some(@geo.parse_geojson(input[:], max_points=2)) catch { _ => None })
    is None,
  )
}

///|
test "single feature with configurable label and safe integral ID" {
  let input =
    #|{"type":"Feature","id":9007199254740991,"properties":{"station":"North"},"geometry":{"type":"Point","coordinates":[0,-90]}}
  let row = @geo.parse_geojson(input[:], label="station")[0]
  assert_eq(row.name, "North")
  assert_eq(row.id, "9007199254740991")
  assert_true((Some(@geo.parse_geojson(input[:])) catch { _ => None }) is None)
}

///|
test "bad rows fail atomically with their feature index" {
  let good =
    #|{"type":"Feature","id":"7","properties":{"name":"A"},"geometry":{"type":"Point","coordinates":[0,0]}}
  let other = good.replace(old="\"7\"", new="\"b\"")
  for
    bad in [
      good.replace(old="\"7\"", new="7"),
      good.replace(old="\"7\"", new="9007199254740992"),
      good.replace(old="\"7\"", new="0.25"),
      other.replace(old="\"name\"", new="\"priority\":1.5,\"name\""),
      other.replace(old="Point", new="LineString"),
      other.replace(old="[0,0]", new="[0,91]"),
      other.replace(old="[0,0]", new="[181,0]"),
      other.replace(old="[0,0]", new="[0]"),
      other.replace(old="\"A\"", new="\" \""),
      other.replace(old="\"A\"", new="\"A\\nB\""),
    ] {
    let raw = "{\"type\":\"FeatureCollection\",\"features\":[\{good},\{bad}]}"
    let error = try {
      ignore(@geo.parse_geojson(raw[:]))
      ""
    } catch {
      @geo.InvalidGeoJSON(msg) => msg
    }
    assert_true(error.contains("features[1]"))
  }
}

///|
test "empty, malformed, custom CRS and duplicate keys are rejected" {
  for
    raw in [
      "{", "[]", "{}", "{\"type\":\"FeatureCollection\",\"features\":[]}", "{\"type\":\"Feature\",\"type\":\"Feature\"}",
      "{\"crs\":{},\"type\":\"Feature\"}",
    ] {
    assert_true((Some(@geo.parse_geojson(raw[:])) catch { _ => None }) is None)
  }
}
