///|
test "anchor coordinates agree with the odd-sized pixel box convention" {
  let p = { ..sample_point("a", 30, 40), w: 11, h: 7, }
  let expected : Array[(Anchor, Int32, Int32, String)] = [
    (E, 36, 37, "E"),
    (W, 13, 37, "W"),
    (N, 25, 27, "N"),
    (S, 25, 46, "S"),
    (NE, 36, 27, "NE"),
    (NW, 13, 27, "NW"),
    (SE, 36, 46, "SE"),
    (SW, 13, 46, "SW"),
  ]
  for (a, x, y, name) in expected {
    let box = p.at(a)
    assert_eq(box.anchor.name(), name)
    assert_eq(box.id, "a")
    assert_true(box.rect == { x, y, w: 11, h: 7, })
  }
}
