///|
fn station(id : String, x : Double, y : Double) -> @geo.Location {
  { id, name: "站A", coordinates: (x, y), priority: 5, }
}

///|
test "coincident points, including the two aliases of the date line, center safely" {
  let a = station("a", 180, 50)
  let b = station("b", -180, 50)
  for input in [[a], [a, b]] {
    let fit = @geo.fit_points(input)
    for p in fit.scene.points {
      assert_true(p.x == 380 && p.y == 240)
      assert_true(p.w == 34 && p.priority == 5)
    }
  }
  assert_true((Some(@geo.fit_points([])) catch { _ => None }) is None)
  assert_true((Some(@geo.fit_points([a], width=0)) catch { _ => None }) is None)
  assert_true((Some(@geo.fit_points([a, a])) catch { _ => None }) is None)
}

///|
test "date line neighbors stay close and preserve north and east" {
  let fit = @geo.fit_points(
    [station("a", 179, 0), station("b", -179, 2), station("c", 179.0001, 0)],
    width=501,
    height=501,
  )
  let p = fit.scene.points
  assert_true(p[0].x < p[1].x && p[0].y > p[1].y)
  assert_true((p[1].x - p[0].x - (p[0].y - p[1].y)).abs() <= 1)
  assert_true(p[0].x == p[2].x && fit.positions[0].0 < fit.positions[2].0)
}

///|
test "a second Mercator layer can reconstruct the same unwrapped pixels" {
  let rows = [station("a", 179, 22), station("b", -178, 24)]
  let fit = @geo.fit_points(rows)
  for i, p in rows {
    let (x, y) = @geo.project(p.coordinates.0, p.coordinates.1)
    let dx = x - fit.center.0
    let pixel = fit.positions[i]
    assert_true(
      (pixel.0 - 380 - (dx - dx.round()) * fit.world_size).abs() < 0.00001,
    )
    assert_true(
      (pixel.1 - 240 - (y - fit.center.1) * fit.world_size).abs() < 0.00001,
    )
  }
  let one = @geo.fit_points([rows[0]])
  assert_true(one.center == @geo.project(179, 22) && one.world_size == 19440)
}
