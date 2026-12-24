///|
test "touching edges are disjoint, one pixel inside is a collision" {
  let a : @labelflow.Rect = { x: 1, y: 2, w: 10, h: 5, }
  assert_false(a.overlaps({ ..a, x: 11, }))
  assert_false(a.overlaps({ ..a, y: 7, }))
  assert_true(a.overlaps({ ..a, x: 10, }))
  assert_true(a.contains(a))
  assert_false(a.contains({ ..a, y: 1, }))
}
