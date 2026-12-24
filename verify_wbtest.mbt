///|
test "reject forged boxes, unexplained omissions, duplicate and unknown ids" {
  let a = sample_point("a", 45, 35)
  let b = sample_point("b", 45, 35)
  let s = sample_scene([a, b])
  let left = a.at(W)
  let invalid : Layout = {
    placed: [left, b.at(W), left, { ..left, id: "?", }],
    hidden: [],
  }
  let errors = s.verify(invalid)
  assert_true(errors.contains("overlap: b and a"))
  assert_true(errors.contains("duplicate id: a"))
  assert_true(errors.contains("unknown id: ?"))
  let errors = s.verify({
    placed: [{ ..left, rect: { ..left.rect, x: 0, }, }],
    hidden: [{ id: "b", reason: Outside, }],
  })
  assert_true(errors.contains("invalid anchor or blocked box: a"))
  assert_true(errors.contains("wrong reason: b"))
  assert_true(errors.contains("free anchor for hidden label: b"))
  assert_eq(s.verify({ placed: [], hidden: [], }).length(), 2)
}

///|
test "deterministic dense scenes: repair is a superset and all results pass audit" {
  for k in 0..<64 {
    let points = Array::makei(24, i => {
      let x = (k * 37 + i * i * 17 + i * k) % 120
      let y = (k * 7 + i * 11 + k * i * 3) % 80
      {
        ..sample_point("p\{i}", x, y),
        w: 12 + (i * 7 + k) % 24,
        h: 7 + (k + 3 * i) % 9,
        priority: (i + k) % 4,
      }
    })
    let s = {
      ..sample_scene(points),
      obstacles: [{ x: k, y: 15, w: 22, h: 13, }],
    }
    for strategy in [Right, Greedy, Repair] {
      let plan = s.layout(strategy~)
      assert_true(s.verify(plan, strategy~).is_empty())
      assert_true(plan == s.layout(strategy~))
    }
    let greedy = s.layout(strategy=Greedy)
    let improved = s.layout()
    for p in greedy.placed {
      assert_true(improved.placed.any(q => q.id == p.id))
    }
  }
}
