///|
test "a blocked central marker escapes with the shortest legal leader" {
  let p = sample_point("core", 60, 40)
  let scene = {
    ..sample_scene([p]),
    obstacles: [{ x: 49, y: 29, w: 22, h: 22, }],
  }
  assert_true(scene.layout().placed.is_empty())
  let plan = scene.checked_layout(strategy=Dense)
  assert_true(plan.placed == [p.offset(E, 12)])
  let report = scene.leader_report(plan)
  assert_true(parse_anchors(report.stringify()[:]).get("core") == Some(E))
  let reflow = scene.relayout(Map([("core", W)]), strategy=Dense)
  assert_true(reflow.placed == [p.offset(W, 12)])
  assert_false(scene.verify(reflow).is_empty())
}

///|
test "reject crossing leaders and a label on an existing leader in either order" {
  let a = sample_point("a", 20, 60)
  let b = sample_point("b", 50, 30)
  let scene : Scene = {
    width: 200,
    height: 160,
    obstacles: [],
    points: [a, b],
  }
  for other in [b.offset(S, 64), b.offset(S, 26)] {
    let east = a.offset(E, 64)
    for pair in [[east, other], [other, east]] {
      let errors = scene.verify({ placed: pair, hidden: [], }, strategy=Dense)
      assert_true(errors.any(s => s.contains("leader conflict")))
    }
  }
}

///|
test "extended choices preserve repaired ids and history preserves fresh ids" {
  for k in 0..<15 {
    let points = Array::makei(72, i => {
      sample_point("p\{i}", (i * 31 + k * i) % 260, (i * i * 17 + 3 * k) % 177)
    })
    let scene : Scene = { width: 280, height: 180, points, obstacles: [], }
    let compact = scene.checked_layout()
    let dense = scene.checked_layout(strategy=Dense)
    let history : Map[String, Anchor] = Map([])
    for p in points {
      history[p.id] = NW
    }
    let frame = scene.relayout(history, strategy=Dense)
    assert_true(compact.placed.all(p => dense.placed.contains(p)))
    assert_true(dense.placed.all(p => frame.placed.any(q => p.id == q.id)))
  }
}
