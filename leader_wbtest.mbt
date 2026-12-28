///|
test "dense offsets share the legacy first ring and lead to the nearest corner" {
  let p = sample_point("center", 150, 150)
  let scene : Scene = { width: 300, height: 300, points: [p], obstacles: [], }
  let sites = scene.dense_candidates()[0].choices
  assert_eq(sites.length(), 56)
  for i, site in sites {
    if i < 8 {
      assert_true(site == p.at(site.anchor))
    }
    let line = p.leader(site)
    assert_eq(line.gap(), dense_gaps[i / 8])
    assert_true(line.hits(site.rect))
    assert_true(line.hits(p.marker()))
  }
  let d = p.leader(p.offset(SE, 48))
  assert_true(d.hits({ x: 170, y: 166, w: 4, h: 4, }))
  assert_false(d.hits({ x: 171, y: 166, w: 4, h: 4, }))
  assert_false(d.hits({ x: 200, y: 200, w: 4, h: 4, }))
}

///|
test "a remote box cannot lead through another point or land on an obstacle" {
  let p = sample_point("a", 100, 100)
  let q = sample_point("b", 121, 100)
  let scene : Scene = {
    width: 300,
    height: 300,
    points: [p, q],
    obstacles: [p.offset(W, 48).rect],
  }
  let g = scene.dense_candidates()[0]
  assert_false(g.choices.contains(p.offset(E, 48)))
  assert_false(g.choices.contains(p.offset(W, 48)))
  assert_true(g.choices.contains(p.offset(S, 48)))
  assert_eq(g.choices.length() + g.covered + g.clipped + g.blocked, 56)
}
