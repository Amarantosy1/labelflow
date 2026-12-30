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

///|
test "edge slides keep the gap and report their preferred signed shift" {
  let p = { ..sample_point("p", 55, 40), w: 35, h: 17, }
  assert_eq(slides.length(), 20)
  for a in slides {
    let box = p.offset(a, 12)
    assert_true(read_anchor(a.name(), "anchor") == a)
    assert_true(p.leader(box) == p.leader(p.offset(a.edge(), 12)))
    let small = { ..p, w: 3, h: 1, }
    assert_true(small.leader(small.at(a)) == small.leader(small.at(a.edge())))
  }
  assert_eq(p.at(Slide(North, 8)).rect.x, p.at(N).rect.x + 8)
  assert_eq(p.at(Slide(West, -4)).rect.y, p.at(W).rect.y - 4)
  for bad in ["N+0", "E+16", "S-3", "NE+4", "W4"] {
    assert_true((Some(read_anchor(bad, "anchor")) catch { _ => None }) is None)
  }
}
