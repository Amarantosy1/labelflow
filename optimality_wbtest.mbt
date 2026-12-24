///|
/// Test-only branch and bound. Explore every legal site and the skip branch.
/// This objective is label count, with equal priority throughout.
fn optimum(groups : Array[Candidates]) -> Int32 {
  let stack : Array[Rect] = []
  let mut best = 0
  fn visit(i : Int32) -> Unit {
    if stack.length() + groups.length() - i <= best {
      return
    }
    if i == groups.length() {
      best = stack.length()
      return
    }
    for site in groups[i].choices {
      if stack.all(r => !site.rect.overlaps(r)) {
        stack.push(site.rect)
        visit(i + 1)
        ignore(stack.pop())
      }
    }
    visit(i + 1)
  }
  visit(0)
  best
}

///|
test "compare three policies against the exact count on 120 small scenes" {
  let totals = [0, 0, 0, 0]
  let mut solved = 0
  for seed in 1..<=120 {
    let points = Array::makei(6, i => {
      let x = 7 + (seed * (i + 3) * 7 + i * i * 5) % 78
      let y = 4 + (seed * (i + 2) * 17 + i * i * 7) % 53
      {
        ..sample_point("p\{i}", x, y),
        w: 15 + (seed + i * 5) % 22,
        h: 10 + (seed * 3 + i) % 10,
      }
    })
    let scene : Scene = { width: 92, height: 64, points, obstacles: [], }
    let limit = optimum(scene.candidates())
    totals[3] += limit
    for j, strategy in [Right, Greedy, Repair] {
      let count = scene.checked_layout(strategy~).placed.length()
      assert_true(count <= limit)
      totals[j] += count
      if strategy is Repair && count == limit {
        solved += 1
      }
    }
  }
  assert_true(totals == [197, 446, 473, 492])
  assert_eq(solved, 101)
}
