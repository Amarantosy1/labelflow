///|
test "world edges, origin and poles" {
  assert_true(@geo.project(0.0, 0.0) == (0.5, 0.5))
  assert_true(@geo.project(-180.0, 90.0) == (0.0, 0.0))
  assert_true(@geo.project(180.0, -90.0) == (1.0, 1.0))
  let (x, y) = @geo.project(90.0, 66.51326044311186)
  assert_eq(x, 0.75)
  assert_true((y - 0.25).abs() < 1.0e-12)
  let (_, south) = @geo.project(90.0, -66.51326044311186)
  assert_true((south + y - 1.0).abs() < 1.0e-12)
}

///|
test "reject invalid degrees before projecting" {
  for
    (x, y) in [
      (181.0, 0.0),
      (-181.0, 0.0),
      (0.0, 91.0),
      (0.0, -91.0),
      (0.0 / 0.0, 0.0),
      (0.0, 1.0 / 0.0),
    ] {
    assert_true((Some(@geo.project(x, y)) catch { _ => None }) is None)
  }
}
