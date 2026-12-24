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
