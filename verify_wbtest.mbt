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

///|
test "audit keeps input error order across cells, ignores invalid boxes and checks gaps" {
  let points = Array::makei(64, i => {
    let x = if i == 0 { 230 } else if i == 1 { 130 } else { 10 }
    let y = if i < 3 { 20 } else { i * 32 }
    { ..sample_point("p\{i}", x, y), w: if i == 2 { 260 } else { 32 }, h: 16, }
  })
  let scene : Scene = { width: 512, height: 2048, points, obstacles: [], }
  let placed = points.map(p => p.at(SE))
  placed.insert(1, { ..placed[0], id: "unknown", })
  ignore(placed.pop())
  let plan : Layout = { placed, hidden: [{ id: "p63", reason: Conflict, }], }
  assert_true(
    scene.verify(plan) ==
    [
      "unknown id: unknown", "overlap: p2 and p0", "overlap: p2 and p1", "free anchor for hidden label: p63",
    ],
  )
}

///|
test "audit large layouts against a separate scan of all chosen boxes" {
  for seed in 0..<5 {
    let scene = grid_scene(seed)
    for strategy in [Right, Greedy, Repair] {
      let plan = scene.checked_layout(strategy~)
      let groups = scene.collect_candidates(strategy is Right, false)
      let boxes : Array[Rect] = []
      for p in plan.placed {
        assert_true(boxes.all(r => !r.overlaps(p.rect)))
        boxes.push(p.rect)
      }
      for h in plan.hidden {
        let i = groups.search_by(g => g.point.id == h.id).unwrap()
        assert_true(
          groups[i].choices.all(c => boxes.any(r => r.overlaps(c.rect))),
        )
      }
    }
  }
}
