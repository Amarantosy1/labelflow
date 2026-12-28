///|
test "restore by ID after pan, resize, insertion, deletion and reordering" {
  let p = sample_point("p", 110, 40)
  let old = sample_scene([p, sample_point("gone", 10, 8)]).layout()
  let history = old.anchors()
  let moved = { ..p, x: 60, w: 31, }
  let scene = sample_scene([sample_point("new", 0, 0), moved])
  assert_true(scene.layout().placed[1] == moved.at(E))
  let next = scene.relayout(history)
  assert_true(next.placed[1] == moved.at(W))
  assert_true(history == old.anchors())
  assert_true(
    scene.relayout(history, strategy=Right) == scene.layout(strategy=Right),
  )
  assert_true(scene.relayout(Map([])) == scene.layout())
  assert_true(sample_scene([]).relayout(history).placed.is_empty())
}

///|
test "stale preferences cannot cover new obstacles, markers or labels" {
  let p = sample_point("p", 60, 40)
  let history : Map[String, Anchor] = { "p": W }
  let base = sample_scene([p])
  let blocked = { ..base, obstacles: [p.at(W).rect], }
  let marker = sample_scene([p, sample_point("m", 40, 40)])
  let pair = sample_scene([p, sample_point("q", 60, 40)])
  let edge = sample_scene([{ ..p, x: 0, }])
  for scene in [blocked, marker, pair, edge] {
    assert_true(scene.relayout(history) == scene.layout())
  }
}

///|
test "restoring a preference refills vacancies after moving a blocker" {
  let p = sample_point("p", 0, 15)
  let q = sample_point("q", 0, 0)
  let scene = sample_scene([p, q])
  assert_eq(scene.layout(strategy=Greedy).placed.length(), 1)
  let next = scene.relayout({ "p": SE }, strategy=Greedy)
  assert_true(next.placed == [p.at(SE), q.at(SE)])
}

///|
test "indexed reflow keeps fresh visibility and never loses a matching direction" {
  for strategy in [Right, Greedy, Repair] {
    let mut history = grid_scene(0).layout(strategy~).anchors()
    for frame in 1..<=6 {
      let base = grid_scene(0)
      let points = base.points.map(p => {
        ..p,
        x: (p.x + 7 * frame) % base.width,
        y: (p.y + frame) % base.height,
      })
      let scene = { ..base, points, }
      let fresh = scene.layout(strategy~)
      let plan = scene.relayout(history, strategy~)
      assert_true(scene.relayout(history, strategy~) == plan)
      let now = plan.anchors()
      for site in fresh.placed {
        assert_true(now.contains(site.id))
        if history.get(site.id) == Some(site.anchor) {
          assert_true(now.get(site.id) == Some(site.anchor))
        }
      }
      history = now
    }
  }
}
