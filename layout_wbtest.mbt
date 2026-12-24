///|
test "priority wins even with extreme values; ties are stable" {
  let a = { ..sample_point("a", 60, 40), priority: -2147483648, }
  let b = { ..a, id: "b", priority: 2147483647, }
  let c = { ..b, id: "c", }
  let s = sample_scene([a, b, c])
  let right = s.layout(strategy=Right)
  assert_true(right.placed == [b.at(E)])
  assert_true(right.hidden.map(h => h.id) == ["a", "c"])
  assert_true(right.hidden.all(h => h.reason is Conflict))
  let plan = s.layout(strategy=Greedy)
  assert_true(plan.placed == [a.at(N), b.at(E), c.at(W)])
  assert_true(plan == s.layout())
  assert_true(s.points == [a, b, c])
}

///|
test "empty scene and hiding explanations" {
  assert_true(sample_scene([]).layout() == { placed: [], hidden: [], })
  let p = sample_point("a", 60, 40)
  let s = sample_scene([p])
  let blocked = { ..s, obstacles: [{ x: 0, y: 0, w: s.width, h: s.height, }], }
  assert_true(blocked.layout().hidden[0].reason is Obstacle)
  assert_true(
    sample_scene([{ ..p, w: 500, }]).layout().hidden[0].reason is Outside,
  )
  assert_true(
    { ..blocked, points: [{ ..p, x: 0, }], }.layout().hidden[0].reason is Mixed,
  )
  let other = sample_point("b", 70, 40)
  let result = sample_scene([p, other]).layout(strategy=Right)
  assert_true(result.hidden[0].reason is Marker)
}
