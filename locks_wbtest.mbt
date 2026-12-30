///|
test "lock position beats priority, history, repair and duplicate claims" {
  let a = sample_point("a", 60, 40)
  let b = { ..a, id: "b", priority: 999, }
  let scene = sample_scene([b, a])
  let locks = parse_locks(
    (
      #|[{"id":"absent"},{"id":"a","anchor":"E","gap":6},{"id":"b","anchor":"E","gap":6}]
    ),
  )
  let plan = scene.locked_layout(locks, previous=Map([("a", W)]))
  assert_true(plan.placed == [a.at(E)])
  assert_true(plan.hidden == [{ id: "b", reason: Locked, }])
  let report = scene.leader_report(plan, locks~).stringify()
  assert_true(parse_locks(report[:]) == locks)
  assert_true(scene.verify(plan, strategy=Dense, locks~).is_empty())
  assert_false(
    scene
    .verify(scene.layout(strategy=Dense), strategy=Dense, locks~)
    .is_empty(),
  )
  let preferred = scene.locked_layout([{ id: "a", position: None, }])
  assert_true(
    preferred.placed.contains(a.at(E)) && preferred.placed.contains(b.at(W)),
  )
}

///|
test "a hard lock moves with the point, blocks safely and recovers" {
  let a = sample_point("a", 55, 40)
  let locks : Array[LabelLock] = [{ id: "a", position: Some((W, 26)), }]
  for x in [55, 73, 4, 50] {
    let p = { ..a, x, }
    let scene = sample_scene([p])
    let site = p.offset(W, 26)
    let plan = scene.locked_layout(locks)
    if x == 4 {
      assert_true(plan.hidden[0].reason is Locked)
    } else {
      assert_true(plan.placed == [site])
      let blocked = { ..scene, obstacles: [site.rect], }
      assert_true(blocked.locked_layout(locks).hidden[0].reason is Locked)
      assert_false(blocked.locked_layout([]).placed.is_empty())
    }
  }
}

///|
test "invalid locks never silently fall back to automatic positions" {
  for
    raw in [
      (
        #|[{"id":"x","gap":12}]
      ),
      (
        #|[{"id":"x","anchor":"E","gap":7}]
      ),
      (
        #|[{"id":"x","anchor":"X","gap":12}]
      ),
      (
        #|[{"id":"x"},{"id":"x"}]
      ),
      (
        #|[{"id":""}]
      ),
    ] {
    assert_true((Some(parse_locks(raw[:])) catch { _ => None }) is None)
  }
}

///|
test "an earlier long lock reserves its leader as well as its text box" {
  let a = sample_point("a", 20, 60)
  let b = sample_point("b", 50, 30)
  let scene : Scene = {
    width: 200,
    height: 160,
    obstacles: [],
    points: [a, b],
  }
  let plan = scene.locked_layout([
    { id: "a", position: Some((E, 64)), },
    { id: "b", position: Some((S, 64)), },
  ])
  assert_true(plan.placed == [a.offset(E, 64)])
  assert_true(plan.hidden == [{ id: "b", reason: Locked, }])
}

///|
test "an exact edge slide lock survives export, tracking and obstruction" {
  let p = { ..sample_point("p", 55, 40), w: 32, h: 16, }
  let scene = sample_scene([p])
  let a : Anchor = Slide(North, 8)
  let locks = parse_locks(
    (
      #|[{"id":"p","anchor":"N+8","gap":12}]
    ),
  )
  let plan = scene.locked_layout(locks, strategy=Joint)
  assert_true(plan.placed == [p.offset(a, 12)])
  let json = scene.leader_report(plan, locks~).stringify()
  assert_true(parse_locks(json[:]) == locks)
  assert_true(parse_motion(json[:]) == scene.motion_hints(plan))
  assert_true(
    scene.track_pair(Map([("p", (S, 6))]), strategy=Joint, locks~) ==
    (plan, plan),
  )
  let blocked = { ..scene, obstacles: [plan.placed[0].rect], }
  assert_true(blocked.locked_layout(locks).hidden[0].reason is Locked)
  assert_false(blocked.verify(plan, strategy=Joint).is_empty())
  assert_false(scene.verify(plan, strategy=Right).is_empty())
  let bad : Anchor = Slide(North, 7)
  assert_true(
    (Some(scene.track(Map([("p", (bad, 6))]))) catch { _ => None }) is None,
  )
  assert_true(
    (Some(scene.locked_layout([{ id: "p", position: Some((bad, 6)), }])) catch {
      _ => None
    })
    is None,
  )
}
