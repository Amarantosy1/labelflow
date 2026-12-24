///|
test "comparison renders both panels even with an empty tiny viewport" {
  let doc = @svg.compare({ width: 8, height: 1, points: [], obstacles: [], })
  assert_true(doc.contains("Fixed right"))
  assert_true(doc.contains("Eight anchors + repair"))
  assert_true(doc.contains("0 / 0"))
}
