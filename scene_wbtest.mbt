///|
fn sample_point(id : String, x : Int32, y : Int32) -> Point {
  { id, text: id, x, y, w: 24, h: 12, priority: 0, }
}

///|
fn sample_scene(points : Array[Point]) -> Scene {
  { width: 120, height: 80, points, obstacles: [], }
}

///|
test "empty scene and coincident points are valid" {
  sample_scene([]).validate()
  sample_scene([sample_point("x", 0, 0), sample_point("y", 0, 0)]).validate()
}

///|
test "reject ambiguous, malformed and out-of-bounds input" {
  let p = sample_point("x", 10, 20)
  let s = sample_scene([p])
  for
    invalid in [
      sample_scene([p, p]),
      sample_scene([{ ..p, text: " ", }]),
      sample_scene([{ ..p, id: "", }]),
      sample_scene([{ ..p, x: 120, }]),
      sample_scene([{ ..p, y: -1, }]),
      sample_scene([{ ..p, w: 0, }]),
      { ..s, height: 10000001, },
      { ..s, obstacles: [{ x: 2147483647, y: 0, w: 1, h: 1, }], },
    ] {
    assert_true((Some(invalid.validate()) catch { _ => None }) is None)
  }
}
