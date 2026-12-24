///|
test "public reporting contract uses lower-case reasons and plain compass directions" {
  let scene = @labelflow.Scene::parse(
    (
      #|{"width":100,"height":50,"obstacles":[],"points":[
      #|{"id":"A","text":"A","x":10,"y":15,"w":20,"h":10,"priority":0},
      #|{"id":"B","text":"B","x":97,"y":15,"w":20,"h":10,"priority":0}]}
    ),
  )
  let plan = scene.layout(strategy=Right)
  assert_true(scene.verify(plan, strategy=Right).is_empty())
  let expected : Json = {
    "total": 2,
    "visible": 1,
    "placed": [
      {
        "id": "A",
        "anchor": "E",
        "rect": { "x": 16, "y": 10, "w": 20, "h": 10 },
      },
    ],
    "hidden": [{ "id": "B", "reason": "outside" }],
  }
  assert_true(plan.report() == expected)
}
