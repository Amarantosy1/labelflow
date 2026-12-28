///|
test "read all eight directions from a previous report" {
  let names : Array[@labelflow.Anchor] = [E, W, N, S, NE, NW, SE, SW]
  let sites = names.map(a => {
    let p : @labelflow.Point = {
      id: a.name(),
      text: "A",
      x: 45,
      y: 45,
      w: 16,
      h: 12,
      priority: 1,
    }
    p.at(a)
  })
  let plan : @labelflow.Layout = { placed: sites, hidden: [], }
  let raw = plan.report().stringify()
  assert_true(@labelflow.parse_anchors(raw[:]) == plan.anchors())
}

///|
test "reject missing, duplicate and malformed history" {
  for
    data in [
      "{",
      "{}",
      (
        #|{"placed":[],"placed":[]}
      ),
      (
        #|{"placed":[{"id":"A","anchor":"left"}]}
      ),
      (
        #|{"placed":[{"id":" ","anchor":"E"}]}
      ),
      (
        #|{"placed":[{"id":"A","anchor":"W"},{"id":"A","anchor":"E"}]}
      ),
    ] {
    assert_true(
      (Some(@labelflow.parse_anchors(data[:])) catch { _ => None }) is None,
    )
  }
}
