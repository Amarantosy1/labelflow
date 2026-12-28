///|
test "protected icons are clipped, empty boxes outside never reach the solver" {
  let features : @geo.Features = {
    symbols: [(-1, 3), (20, 20), (50, -60)],
    lines: [],
    areas: [],
  }
  let obstacles = features.obstacles(20, 20, symbol_radius=4)
  assert_eq(obstacles.length(), 2)
  assert_true(obstacles[0].x == 0 && obstacles[0].w == 3 && obstacles[0].h == 7)
  assert_true(
    obstacles[1].x == 16 && obstacles[1].y == 16 && obstacles[1].w == 4,
  )
}

///|
test "a diagonal protects its stroke while leaving the corners available" {
  for
    line in [[(-10.0, -10.0), (120.0, 120.0)], [(120.0, 120.0), (-10.0, -10.0)]] {
    let features : @geo.Features = { symbols: [], lines: [line], areas: [], }
    let rects = features.obstacles(80, 80)
    for i in 0..<80 {
      assert_true(
        rects.any(r => r.x <= i && r.x + r.w > i && r.y <= i && r.y + r.h > i),
      )
    }
    assert_true(
      rects.all(r => r.x >= 0 && r.y >= 0 && r.x + r.w <= 80 && r.y + r.h <= 80),
    )
    assert_true(!rects.any(r => r.x < 15 && r.y + r.h > 60))
  }
}

///|
test "lake fill preserves holes, closes open rings and handles invisible shores" {
  let lake : @geo.Features = {
    symbols: [],
    lines: [],
    areas: [
      [
        [(-10, -10), (120, -10), (120, 120), (-10, 120)],
        [(25, 25), (75, 25), (75, 75), (25, 75)],
      ],
    ],
  }
  let boxes = lake.obstacles(100, 100)
  for y in 0..<100 {
    assert_true(boxes.any(r => r.x == 0 && r.y <= y && r.y + r.h > y))
  }
  assert_true(
    !boxes.any(r => r.x < 60 && r.x + r.w > 40 && r.y < 60 && r.y + r.h > 40),
  )
  assert_true(
    boxes.any(r => r.x <= 25 && r.x + r.w > 25 && r.y <= 50 && r.y + r.h > 50),
  )
}

///|
test "invalid geometry and padding fail before producing layout input" {
  let valid : @geo.Features = { symbols: [], lines: [], areas: [], }
  for
    bad in [
      { ..valid, lines: [[(0, 0)]], },
      { ..valid, symbols: [(0.0 / 0.0, 0)], },
      { ..valid, areas: [[[(0, 0), (1, 0)]]], },
    ] {
    assert_true((Some(bad.obstacles(10, 10)) catch { _ => None }) is None)
  }
  assert_true(
    (Some(valid.obstacles(10, 10, line_padding=0)) catch { _ => None }) is None,
  )
}
