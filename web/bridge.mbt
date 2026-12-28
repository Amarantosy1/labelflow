///|
/// String boundary for the standalone demo. Scene validation, strategy
/// selection and geometry checks stay in the same library as the native CLI.
#export_name("place")
pub fn place(input : String, mode : String, previous : String) -> String {
  try {
    let scene = @flow.Scene::parse(input[:])
    let strategy : @flow.Strategy = match mode {
      "right" => Right
      "greedy" => Greedy
      "repair" => Repair
      _ => return "{\"error\":\"unknown strategy\"}"
    }
    let plan = if previous.is_empty() {
      scene.checked_layout(strategy~)
    } else {
      scene.relayout(@flow.parse_anchors(previous[:]), strategy~)
    }
    plan.report().stringify()
  } catch {
    @flow.InvalidScene(message) => {
      let err : @json.Json = { "error": message }
      err.stringify()
    }
  }
}
