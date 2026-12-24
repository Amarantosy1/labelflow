///|
test "read a scene with non-ASCII names and round-trip" {
  let s = @labelflow.Scene::parse(
    (
      #|{"width":30,"height":40,"obstacles":[],"points":[
      #|{"id":"p1","text":"月亮","x":5,"y":4,"w":14,"h":10,"priority":-1}]}
    ),
  )
  assert_eq(s.points[0].text, "月亮")
  let data = @json.to_json(s).stringify()
  assert_true(@labelflow.Scene::parse(data[:]) == s)
}

///|
test "bad JSON, duplicate keys, missing fields and non-pixel sizes" {
  for
    data in [
      "{",
      (
        #|{"width":1,"width":2,"height":2,"points":[],"obstacles":[]}
      ),
      (
        #|{"width":1.5,"height":2,"points":[],"obstacles":[]}
      ),
      (
        #|{"width":1,"height":2,"points":[{}],"obstacles":[]}
      ),
      (
        #|{"width":1,"height":2,"points":[]}
      ),
    ] {
    assert_true(
      (Some(@labelflow.Scene::parse(data[:])) catch { _ => None }) is None,
    )
  }
}
