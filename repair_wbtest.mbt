///|
test "repair shifts a higher priority label but never evicts it" {
  let a = { ..sample_point("a", 0, 15), priority: 20, }
  let b = sample_point("b", 0, 0)
  let s = sample_scene([b, a])
  assert_true(s.layout(strategy=Greedy).placed == [a.at(E)])
  assert_true(s.layout().placed == [b.at(SE), a.at(SE)])
}

///|
test "repair cannot evict or overlap another label on failure" {
  let point = sample_point("x", 0, 0)
  let s = sample_scene([point, { ..point, id: "y", }])
  assert_true(s.layout() == s.layout(strategy=Greedy))
  let r = point.at(SE)
  let occupied = RectIndex::new(2, true)
  occupied.insert(0, r.rect)
  occupied.insert(1, r.rect)
  assert_true(occupied.conflicts(r.rect) is Multiple)
}

///|
test "a move frees old cells and a multi-cell blocker counts only once" {
  let occupied = RectIndex::new(64, true)
  let first : Rect = { x: 52, y: 58, w: 112, h: 40, }
  let second = { ..first, x: 170, }
  let wide = { ..first, x: 1000, w: 600, }
  occupied.insert(8, first)
  assert_true(occupied.conflicts(first) is Single(8))
  assert_true(occupied.conflicts(first, skip=8) is Clear)
  occupied.relocate(8, second)
  assert_true(occupied.conflicts(first) is Clear)
  assert_true(occupied.conflicts(second) is Single(8))
  occupied.insert(4, first)
  assert_true(occupied.conflicts({ ..first, w: 230, }) is Multiple)
  occupied.relocate(8, wide)
  assert_true(occupied.conflicts(second) is Clear)
  assert_true(occupied.conflicts(wide) is Single(8))
  occupied.relocate(8, second)
  assert_true(occupied.conflicts(wide) is Clear)
  assert_true(occupied.large.is_empty())
  assert_true(occupied.conflicts(second) is Single(8))
}

///|
test "indexed repair and greedy preserve exact scan placements in dense scenes" {
  let mut moved = 0
  for seed in 0..<12 {
    let scene = grid_scene(seed)
    for right in [true, false] {
      let groups = scene.candidates(right_only=right)
      let greedy = solve(groups, false)
      assert_true(greedy == solve(groups, false, indexed=false))
      if !right {
        let repair = solve(groups, true)
        assert_true(repair == solve(groups, true, indexed=false))
        for i, p in greedy {
          if p is Some(_) && repair[i] != p {
            moved += 1
          }
        }
      }
    }
  }
  assert_true(moved > 0)
}
