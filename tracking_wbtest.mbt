///|
test "motion follows a point across translations, gap changes and clipped sites" {
  let p = sample_point("p", 30, 40)
  let original = sample_scene([p])
  let prior : Layout = { placed: [p.offset(E, 36)], hidden: [], }
  let hints = original.motion_hints(prior)
  assert_true(
    parse_motion(original.leader_report(prior).stringify()[:]) == hints,
  )
  let q = { ..p, x: 45, y: 50, }
  let scene = sample_scene([q])
  let tracked = scene.track(hints, strategy=Joint)
  assert_true(tracked.placed == [q.offset(E, 36)])
  let crowded = sample_scene([{ ..q, x: 67, }])
  let changed = crowded.track(hints, strategy=Joint)
  assert_true(changed.placed == [crowded.points[0].offset(E, 26)])
  let pinned = scene.track(hints, strategy=Dense, locks=[
    { id: "p", position: Some((W, 12)), },
  ])
  assert_true(pinned.placed == [q.offset(W, 12)])
  let blocked = scene.track(hints, strategy=Joint, locks=[
    { id: "p", position: Some((W, 64)), },
  ])
  assert_true(blocked.hidden[0].reason is Locked)
  assert_true(scene.track(hints, strategy=Right).placed == [q.at(E)])
}

///|
test "motion history is validated, compact reports infer a six pixel gap" {
  let p = sample_point("p", 55, 40)
  let scene = sample_scene([p])
  let compact = scene.checked_layout()
  let hints = parse_motion(compact.report().stringify()[:])
  assert_true(hints.get("p") == Some((E, 6)))
  assert_true(
    (Some(scene.track(hints, locks=[{ id: "p", position: None, }])) catch {
      _ => None
    })
    is None,
  )
  assert_true(
    (Some(scene.track(Map([("p", (W, 7))]))) catch { _ => None }) is None,
  )
  for
    text in [
      (
        #|{"placed":[{"id":"p","anchor":"W","gap":7}]}
      ),
      (
        #|{"placed":[{"id":"p","anchor":"N"},{"id":"p","anchor":"S"}]}
      ),
      (
        #|{"placed":[{"id":"p","anchor":"?"}]}
      ),
      (
        #|{"placed":[{"id":"p","anchor":"E","gap":"12"}]}
      ),
      (
        #|{}
      ),
    ] {
    assert_true((Some(parse_motion(text[:])) catch { _ => None }) is None)
  }
}

///|
test "continuous paths keep all independent IDs, including grid and lock cases" {
  for strategy in [Right, Greedy, Repair, Dense, Joint] {
    let mut hints : Map[String, (Anchor, Int32)] = Map([])
    for frame in 0..<8 {
      let points = Array::makei(65, i => {
        sample_point(
          "p\{i}",
          (i * 59 + frame * 3) % 315,
          (i * i * 23 + frame) % 210,
        )
      })
      let scene : Scene = {
        width: 320,
        height: 220,
        points,
        obstacles: [{ x: 50, y: 30, w: 36, h: 40, }],
      }
      let locks : Array[LabelLock] = if strategy.uses_leaders() {
        [{ id: "p7", position: None, }, { id: "p8", position: Some((N, 12)), }]
      } else {
        []
      }
      let fresh = if locks.is_empty() {
        scene.checked_layout(strategy~)
      } else {
        scene.locked_layout(locks, strategy~)
      }
      let plan = scene.track(hints, strategy~, locks~)
      assert_true(fresh.placed.all(p => plan.placed.any(s => s.id == p.id)))
      if frame == 0 {
        assert_true(plan == fresh)
      }
      let (reference, tracked) = scene.track_pair(hints, strategy~, locks~)
      assert_true(reference == fresh)
      assert_true(tracked == plan)
      reference.placed.clear()
      reference.hidden.clear()
      assert_true(tracked == plan)
      hints = scene.motion_hints(plan)
    }
  }
}

///|
test "a later refinement opens an earlier three-label recovery" {
  // A -> B -> C -> D initially exceeds the three-slot search limit.
  // Moving D to its preferred side allows a second pass to recover A.
  let a = sample_point("a", 10, 40)
  let b = sample_point("b", 50, 40)
  let c = sample_point("c", 90, 40)
  let d = sample_point("d", 130, 40)
  let groups = [
    limited_sites(a, [a.at(E)]),
    limited_sites(b, [b.at(W), b.at(E)]),
    limited_sites(c, [c.at(W), c.at(E)]),
    limited_sites(d, [d.at(W), d.at(E)]),
  ]
  let result = [None, Some(b.at(W)), Some(c.at(W)), Some(d.at(W))]
  let routes = Routes::new(4)
  for i in 1..<4 {
    routes.put(i, groups[i].point, result[i].unwrap())
  }
  improve_routes(groups, [0, 1, 2, 3], result, routes, Map([]), targets=[
    Some(a.at(E)),
    None,
    None,
    Some(d.at(E)),
  ])
  assert_true(
    result == [Some(a.at(E)), Some(b.at(E)), Some(c.at(E)), Some(d.at(E))],
  )
}
