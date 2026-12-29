///|
fn limited_sites(p : Point, choices : Array[Placement]) -> Candidates {
  { point: p, choices, clipped: 0, blocked: 0, covered: 0, }
}

///|
test "a two-hop displacement is atomic and cannot move a reserved point" {
  let a = sample_point("a", 50, 40)
  let b = sample_point("b", 90, 40)
  let c = sample_point("c", 10, 40)
  // c needs a's space, a needs b's, b can move into a free slot.
  let groups = [
    limited_sites(a, [a.at(W), a.at(E)]),
    limited_sites(b, [b.at(W), b.at(E)]),
    limited_sites(c, [c.at(E)]),
  ]
  let baseline = solve_dense(groups)
  assert_true(baseline.placed == [a.at(W), b.at(W)])
  let plan = solve_dense(groups, strategy=Joint)
  assert_true(plan.placed == [a.at(E), b.at(E), c.at(E)])
  let blocked = solve_dense(groups, strategy=Joint, locks=[
    { id: "b", position: Some((W, 6)), },
  ])
  assert_true(blocked == baseline)
  groups[1] = limited_sites(b, [b.at(W)])
  assert_true(solve_dense(groups, strategy=Joint) == baseline)
}

///|
test "choose the shorter combined path and keep a fixed long leader" {
  let a = sample_point("a", 50, 40)
  let b = sample_point("b", 10, 40)
  let groups = [
    limited_sites(a, [a.at(W), a.offset(NE, 12), a.offset(E, 12)]),
    limited_sites(b, [b.at(E)]),
  ]
  let plan = solve_dense(groups, strategy=Joint)
  assert_true(plan.placed == [a.offset(E, 12), b.at(E)])
  let reserved = solve_dense(groups, strategy=Joint, locks=[
    { id: "a", position: Some((NE, 12)), },
  ])
  assert_true(reserved.placed == [a.offset(NE, 12), b.at(E)])
}

///|
test "shortening revisits long leaders even when all labels are visible" {
  let a = sample_point("a", 50, 40)
  let b = sample_point("b", 10, 40)
  let groups = [
    limited_sites(a, [a.at(W), a.offset(E, 12)]),
    limited_sites(b, [b.at(E), b.offset(N, 18)]),
  ]
  assert_true(solve_dense(groups).placed == [a.at(W), b.offset(N, 18)])
  assert_true(
    solve_dense(groups, strategy=Joint).placed == [a.offset(E, 12), b.at(E)],
  )
}

///|
test "joint frames preserve dense IDs, audit history, and respect locks" {
  for k in 0..<12 {
    let points = Array::makei(72, i => {
      sample_point("p\{i}", (i * 31 + k * i) % 260, (i * i * 17 + 3 * k) % 177)
    })
    let scene : Scene = { width: 280, height: 180, points, obstacles: [], }
    let dense = scene.checked_layout(strategy=Dense)
    let plan = scene.checked_layout(strategy=Joint)
    assert_true(scene.layout(strategy=Joint) == plan)
    assert_true(dense.placed.all(p => plan.placed.any(q => q.id == p.id)))
    let frame = scene.relayout(dense.anchors(), strategy=Joint)
    assert_true(plan.placed.all(p => frame.placed.any(q => q.id == p.id)))
    let locks : Array[LabelLock] = [
      { id: "p1", position: None, },
      { id: "p2", position: Some((E, 6)), },
    ]
    let base = scene.locked_layout(locks)
    let locked = scene.locked_layout(locks, strategy=Joint)
    assert_true(base.placed.all(p => locked.placed.any(q => q.id == p.id)))
    for id in ["p1", "p2"] {
      assert_true(
        base.placed.filter(p => p.id == id) ==
        locked.placed.filter(p => p.id == id),
      )
    }
  }
}
