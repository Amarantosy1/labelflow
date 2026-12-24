///|
test "clip at the corner without shifting the label" {
  let s = sample_scene([sample_point("corner", 0, 0)])
  let list = s.candidates()[0]
  assert_eq(list.clipped, 7)
  assert_eq(list.choices.length(), 1)
  assert_true(list.choices[0].anchor is SE)
  assert_true(s.candidates(right_only=true)[0].choices.is_empty())
}

///|
test "all points are protected even when their labels never fit" {
  let p = sample_point("focus", 50, 40)
  let q = { ..sample_point("oversize", 60, 40), w: 400, }
  let s = { ..sample_scene([p, q]), obstacles: [p.at(W).rect], }
  let list = s.candidates()[0]
  assert_eq(list.covered, 1)
  assert_eq(list.blocked, 1)
  assert_eq(list.choices.length(), 6)
  assert_eq(s.candidates()[1].clipped, 8)
  assert_eq(s.candidates(right_only=true)[0].covered, 1)
}
