///|
test "escape user text and draw reserved zones" {
  let s = @flow.Scene::parse(
    (
      #|{"width":160,"height":80,"obstacles":[{"x":0,"y":0,"w":8,"h":6}],"points":[
      #|{"id":"p","text":"<script>&\"标记","x":18,"y":30,"w":96,"h":18,"priority":0}]}
    ),
  )
  let image = @svg.render(s)
  assert_true(image.contains("&lt;script&gt;&amp;&quot;标记"))
  assert_false(image.contains("<script>"))
  assert_true(image.contains("Reserved"))
  assert_true(image.contains("1 of 1"))
}

///|
test "frame rendering keeps direction but updates geometry" {
  let s : @flow.Scene = {
    width: 120,
    height: 90,
    obstacles: [],
    points: [{ id: "p", text: "P", x: 98, y: 36, w: 24, h: 14, priority: 0, }],
  }
  let plan = s.layout()
  let moved = { ..s, points: [{ ..s.points[0], x: 60, }], }
  let frame = @svg.render_frame(moved, plan.anchors())
  assert_true(frame.contains("x=\"42\""))
  assert_false(frame == @svg.render(moved))
}
