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
  assert_true(conflicts(r.rect, [Some(r), Some(r)]) is Multiple)
}
