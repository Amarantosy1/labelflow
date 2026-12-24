///|
fn hits(index : RectIndex, r : Rect) -> Array[Int32] {
  let ids = []
  ignore(
    index.any_hit(r, id => {
      ids.push(id)
      false
    }),
  )
  ids.sort()
  ids
}

///|
test "grid reports each hit once across cells and oversized queries" {
  let index = RectIndex::new(100, true)
  let boxes : Array[Rect] = [
    { x: -5, y: -5, w: 10, h: 10, },
    { x: 0, y: 0, w: 64, h: 64, },
    { x: 64, y: 64, w: 126, h: 127, },
    { x: 1, y: 1, w: 1000000, h: 1000000, },
    { x: 63, y: 63, w: 129, h: 128, },
  ]
  for i, r in boxes {
    index.insert(i, r)
  }
  assert_true(hits(index, boxes[0]) == [0, 1, 3])
  assert_true(hits(index, boxes[2]) == [2, 3, 4])
  assert_true(hits(index, boxes[3]) == [0, 1, 2, 3, 4])
  assert_true(hits(index, { x: 190, y: 191, w: 2, h: 1, }) == [3])
  assert_true(hits(index, { x: 63, y: 63, w: 1, h: 1, }) == [1, 3, 4])
}

///|
fn grid_scene(seed : Int32) -> Scene {
  let points = Array::makei(256, i => {
    let x = (i * 121 + seed * i * i) % 1536
    let y = (i * 43 + seed * (i + 11)) % 1024
    {
      ..sample_point("p\{i}", x, y),
      w: if i % 31 == 0 {
        600
      } else {
        15 + i % 110
      },
      h: 10 + i % 32,
      priority: (i + seed) % 7,
    }
  })
  let obstacles : Array[Rect] = Array::makei(80, i => {
    x: (i * 137 + seed) % 900,
    y: (i * 61 + seed) % 990,
    w: if i % 21 == 0 {
      610
    } else {
      51
    },
    h: 17,
  })
  { width: 1536, height: 1024, points, obstacles, }
}

///|
test "indexed markers and obstacles match all scan candidates and rejection counts" {
  for seed in 0..<8 {
    let scene = grid_scene(seed)
    for right in [true, false] {
      let scan = scene.collect_candidates(right, false)
      for i, g in scene.candidates(right_only=right) {
        assert_true(g.choices == scan[i].choices)
        assert_eq(g.clipped, scan[i].clipped)
        assert_eq(g.blocked, scan[i].blocked)
        assert_eq(g.covered, scan[i].covered)
      }
    }
  }
}
